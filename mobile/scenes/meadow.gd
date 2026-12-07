extends "res://scenes/toy.gd"
## The vertical slice day on the Meadow, built on the toy (same body, same
## gestures). Layout: data/meadow.json. Lines: data/dialogue/meadow.json.
##
## morning: Novecento explains (badly, on purpose) -> glue the pot, place it
## shift:   the bell, Novecento: pay is in the chest -> take the pay (coins inside you)
## home:    walk home; the Heroes do their evening round on the way.
##          hide (small and flat in the tall grass), throw a coin (they go for loot),
##          run, or have an incident: the pay falls on the ground and Brand picks it up.
## done:    reach the sign home -> day_finished(coins)

signal day_finished(coins: int)

## Which day (turno). Day 1 is data/meadow.json, day N is data/meadow_dN.json
## with dialogue/meadow_dN.json. Set before adding the node.
var day := 1
var state := "morning"
var heroes: HeroParty
var menu: HeroMenu
var npcs: Dictionary = {}   # role -> node
var had_incident := false
var hero_result := ""       # hidden, ran, incident, passed, none
var _busy := false


func _init() -> void:
	world_id = "meadow"
	usable_kinds = ["item", "pedestal", "npc", "board", "pay", "exit", "pool"]
	show_help = false


func _ready() -> void:
	world_id = "meadow" if day <= 1 else "meadow_d%d" % day
	dialogue = Dialogue.new()
	add_child(dialogue)
	super._ready()
	dialogue.setup(self)
	dialogue.view_rect = view_rect
	dialogue.speakers["slime"] = slime
	menu = HeroMenu.new()
	add_child(menu)
	heroes = HeroParty.new()
	heroes.menu = menu
	heroes.meadow = self
	add_child(heroes)
	heroes.struck.connect(_on_struck)
	heroes.lost_target.connect(func(): hero_result = "hidden")
	heroes.looted.connect(func(n): _float(Content.text("fx.gold", {"n": n}), heroes.position + Vector2(0, -420)))
	heroes.gone.connect(func(): if hero_result == "": hero_result = "passed")
	help.text = Content.text("help.start.slice")
	_respawn_fx()
	_start_morning()


func _start_morning() -> void:
	await get_tree().create_timer(Rules.num("story.first_talk_delay")).timeout
	await talk("morning")


func talk(seq: String, args: Dictionary = {}) -> void:
	slime.stop()
	await dialogue.play(world_id, seq, args)


func _build_extra(d: Dictionary) -> void:
	var x := float(d.get("x", 0))
	match str(d.kind):
		"npc":
			if d.get("slime", false):
				var s := Slime.new()
				s.position = Vector2(x, 0)
				s.still = bool(d.get("still", false))
				s.z_index = 1
				add_child(s)
				s.body.setup({}, [])
				d.node = s
				d.height = 100.0
			else:
				d.node = _sprite(str(d.art), Vector2(x, 0), 1)
			if not npcs.has(d.id):
				npcs[d.id] = d.node
				dialogue.speakers[d.id] = d.node
				dialogue.heights[d.id] = _obj_height(d) + 10.0
		"board":
			d.node = _sprite(str(d.art), Vector2(x, 0), 0)
			dialogue.speakers["board"] = d.node
			dialogue.heights["board"] = 270.0
		"pay":
			d.node = _sprite(str(d.art), Vector2(x, 0), 0)
			d.paid = false
		"exit":
			d.node = _sprite(str(d.art), Vector2(x, 0), 0)
		_:
			super._build_extra(d)


# ------------------------------------------------------------ story

func tick(dt: float) -> void:
	super.tick(dt)
	if heroes:
		heroes.tick(dt)
		Music.play("music_meadow" if heroes.state in ["idle", "leave"] else "music_heroes")
		# frame the slime and the Heroes together while they deal with it
		var near := heroes.state in ["menu", "loot", "strike", "pause"]
		cam_bias = clampf((heroes.position.x - slime.position.x) * Rules.num("camera.heroes_frame"), -400.0, 400.0) if near else 0.0
		cam_zoom_out = lerpf(cam_zoom_out, Rules.num("camera.heroes_zoom_out") if near else 1.0, minf(1.0, dt * 2.5))
		slime.scared = 1.0 if heroes.state in ["menu", "loot", "strike"] else 0.0
	if state == "home" and heroes.state == "idle" and hero_result == "" and slime.position.x > float(world.get("heroes_trigger_x", Rules.num("heroes.trigger_x"))) and not had_incident:
		heroes.start(slime.position.x + Rules.num("heroes.start_offset"))
	if state == "home" and heroes.state == "idle" and hero_result != "" and not _busy:
		var ex := _obj("exit")
		if absf(slime.position.x - float(ex.x)) < Rules.num("story.exit_reach") and slime.target.is_empty():
			_finish()


func _arrived_extra(o: Dictionary) -> void:
	if _busy or (dialogue and dialogue.active):
		return
	match str(o.kind):
		"npc":
			match str(o.id):
				"mentor":
					if state == "morning":
						talk("mentor_pot_done" if pedestal_full() else "mentor_again")
					elif had_incident:
						talk("mentor_after_incident")
					else:
						talk("mentor_after_pay")
				"colleague":
					talk("gig_after" if pedestal_full() else "gig")
				_:
					talk("pool_mate")
		"board":
			talk("board")
		"pool":
			# some days the Pool is also a tap: you drink
			if o.has("gives") and state != "done":
				if slime.body.absorb(str(o.gives)):
					slime.pulse = 1.0
					Art.play_sound("gulp")
					_float(Content.text("fx.drank"), slime.position + Vector2(0, -slime.body.radius() * 2.4))
				else:
					_bump(Content.text("fx.too_full"))
		"pay":
			if state == "shift" and not o.paid:
				o.paid = true
				var n := Rules.integer("story.wage_coins")
				for i in n:
					slime.body.contents.append("coin")
				slime.body.changed.emit()
				slime.pulse = 1.2
				Art.play_sound("clink")
				_float(Content.text("fx.pay", {"n": n}), slime.position + Vector2(0, -slime.body.radius() * 2.4))
				state = "home"
		"exit":
			if state == "home" and (heroes.state == "idle"):
				if hero_result == "":
					hero_result = "none"
				_finish()
			elif state in ["morning", "shift"]:
				talk("not_yet")


func _on_arrived(o: Dictionary) -> void:
	super._on_arrived(o)
	if str(o.kind) == "pedestal" and pedestal_full() and state == "morning" and not _busy:
		_busy = true
		await get_tree().create_timer(0.8).timeout
		Art.play_sound("bell")
		await get_tree().create_timer(1.0).timeout
		state = "shift"
		_busy = false
		await talk("shift_over")


func _on_struck() -> void:
	had_incident = true
	hero_result = "incident"
	_busy = true
	var at := slime.position
	Art.play_sound("pop")
	# everything inside falls out: the pay is the drop
	var i := 0
	for id in slime.body.contents.duplicate():
		_drop(id, at + Vector2(0, -slime.body.radius()), Vector2(randf_range(-260, 260), randf_range(-700, -400)))
		i += 1
	slime.body.contents.clear()
	slime.body.changed.emit()
	slime.visible = false
	slime.stop()
	_float(Content.text("fx.exp"), at + Vector2(0, -200))
	await get_tree().create_timer(0.7).timeout
	# Brand picks up the pay
	var got := 0
	for o in objects.duplicate():
		if o.kind == "item" and o.id == "coin" and absf(float(o.x) - heroes.position.x) < 900.0:
			take_coin(o)
			got += 1
	if got > 0:
		Art.play_sound("clink")
		_float(Content.text("fx.gold", {"n": got}), heroes.position + Vector2(0, -420))
	await get_tree().create_timer(Rules.num("story.respawn_seconds")).timeout
	Art.play_sound("bell")
	slime.position.x = float(_obj("pool").x)
	slime.target_x = slime.position.x
	slime.visible = true
	_respawn_fx()
	_busy = false


func _respawn_fx() -> void:
	slime.pulse = 1.4
	Art.play_sound("plip")


func _finish() -> void:
	if state == "done":
		return
	state = "done"
	day_finished.emit(slime.body.count("coin"))


# ------------------------------------------------------------ asked by the Heroes

## A blow lands. A mud shell takes it instead of you: true = no incident.
func absorb_hit() -> bool:
	for id in slime.body.contents:
		if "armor" in slime.body.items.get(id, {}).get("tags", []):
			slime.body.remove(id)
			Art.play_sound("bump")
			slime.pulse = 1.5
			_float(Content.text("fx.armor_broke"), slime.position + Vector2(0, -slime.body.radius() * 2.6))
			hero_result = "armored"
			return true
	return false


func slime_hidden() -> bool:
	return slime.in_hiding


func slime_away() -> bool:
	return not slime.visible or slime.position.x > float(_obj("exit").x) - 20.0


func coins_near(x: float, r: float) -> Array:
	return objects.filter(func(o): return o.kind == "item" and o.id == "coin" and absf(float(o.x) - x) < r and o.node.position.y >= -1.0)


func take_coin(o: Dictionary) -> bool:
	if not objects.has(o):
		return false
	objects.erase(o)
	o.node.queue_free()
	return true


func view_left() -> float:
	return view_rect().position.x


func view_rect() -> Rect2:
	var vs := get_viewport_rect().size
	var z := cam.zoom.x if cam else 1.0
	var size := vs / z
	var c := cam.position if cam else Vector2.ZERO
	return Rect2(c - size * 0.5, size)


func _obj(kind: String) -> Dictionary:
	for o in objects:
		if o.kind == kind:
			return o
	return {}


## Dev/screenshot helper: bring the Heroes in now.
func debug_heroes() -> void:
	dialogue.auto_seconds = 0.05
	state = "home"
	heroes.start(slime.position.x + Rules.num("heroes.start_offset"))
