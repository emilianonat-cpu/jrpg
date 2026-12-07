extends "res://scenes/plane_world.gd"
## A day in the Meadow on the plane engine. Day 1 stays on the line (side view).
## Day 2 (turno 2) starts like day 1, on the line. Novecento
## tells Slayme to look down, at the ground: the line opens into the Meadow
## seen from above, four directions (the way the Heroes walk). The job doubles
## (a pot and a sprout), the pay doesn't. On the way home the Heroes do their
## round in four directions too.
## Layout: data/meadow_dN.json ("opens": true = the line opens into the plane).
## Lines: data/dialogue/meadow_dN.json.

signal day_finished(coins: int)

var day := 2
var state := "morning"     # morning, shift, home, done
var heroes: PlaneHeroes
var menu: HeroMenu
var had_incident := false
var hero_result := ""
var _bell_rung := false
var _rounds: Array = []    # when the Heroes come: [{when: [states], trigger_x, route, gig_to?}]
var _round := 0
var gig_state := ""        # day 3: "", "wandering", "warned", "ambushed", "hit"
var _gig_to := Vector2.ZERO


func _init() -> void:
	layout_id = "meadow_d2"


func _ready() -> void:
	if Content.has_dict("meadow_d%d" % day):
		layout_id = "meadow_d%d" % day
	super._ready()
	Music.play("music_meadow")
	menu = HeroMenu.new()
	add_child(menu)
	heroes = PlaneHeroes.new()
	add_child(heroes)
	heroes.setup(self, menu)
	heroes.struck.connect(_on_struck)
	heroes.lost_target.connect(func(): hero_result = "hidden")
	heroes.looted.connect(func(n): floater(Content.text("fx.gold", {"n": n}), proj(heroes.g) + Vector2(0, -300)))
	heroes.gone.connect(func(): if hero_result == "": hero_result = "passed")
	landed.connect(func(t):
		if str(t.get("id", "")) == "mushroom" and heroes.spores(t.g):
			hero_result = "asleep"
			remove_thing(t))
	_rounds = layout.get("hero_rounds", [{"when": ["home"], "trigger_x": layout.get("heroes_trigger_x", 1300), "route": layout.get("heroes_route", [])}])
	slime.pulse = 1.4
	Art.play_sound("plip")
	_morning()


func _morning() -> void:
	busy = true
	await get_tree().create_timer(Rules.num("story.first_talk_delay")).timeout
	await talk("morning")
	if layout.get("opens", false):
		await talk("opening")
		# the line opens: the Meadow seen from above
		Art.play_sound("fanfare_small")
		await set_mode("four")
		await talk("after_open")
	busy = false


func talk(seq: String, args: Dictionary = {}) -> void:
	path.clear()
	goal = {}
	await dialogue.play(layout_id, seq, args)


func tick(dt: float) -> void:
	super.tick(dt)
	if heroes == null:
		return
	heroes.tick(dt)
	slime.scared = 1.0 if heroes.state in ["menu", "loot", "strike"] else 0.0
	Music.play("music_meadow" if heroes.state in ["idle", "leave"] else "music_heroes")
	var near := heroes.state in ["menu", "loot", "strike", "pause", "sleep"]
	cam_bias = ((proj(heroes.g) - slime.position) * Rules.num("plane.heroes_frame")).limit_length(450.0) if near else Vector2.ZERO
	cam_zoom_out = lerpf(cam_zoom_out, Rules.num("plane.heroes_zoom_out") if near else 1.0, minf(1.0, dt * 2.5))
	if _round < _rounds.size() and heroes.state == "idle" and not busy and slime.visible:
		var rd: Dictionary = _rounds[_round]
		if state in rd.when and gpos.x > float(rd.trigger_x) and not (state == "home" and had_incident):
			_round += 1
			hero_result = ""
			var pts: Array = []
			for p in rd.route:
				pts.append(Vector2(float(p[0]), float(p[1])))
			heroes.start(pts)
			if rd.has("gig_to") and gig_state == "":
				gig_state = "wandering"
				_gig_to = Vector2(float(rd.gig_to[0]), float(rd.gig_to[1]))
				var gig := find("npc", "colleague")
				if not gig.is_empty():
					emote_at(gig.node, "music")
	_update_gig(dt)
	if state == "shift" or state == "morning":
		if jobs_done() and not _bell_rung and not busy:
			_shift_bell()


func _shift_bell() -> void:
	_bell_rung = true
	busy = true
	await get_tree().create_timer(0.8).timeout
	Art.play_sound("bell")
	await get_tree().create_timer(1.0).timeout
	state = "shift"
	await talk("shift_over")
	busy = false


func _arrive(t: Dictionary) -> void:
	if busy or dialogue.active:
		return
	match str(t.kind):
		"item", "pedestal":
			super._arrive(t)
		"npc":
			match str(t.id):
				"mentor":
					if state == "morning":
						talk("mentor_pot_done" if jobs_done() else "mentor_again")
					elif had_incident:
						talk("mentor_after_incident")
					else:
						talk("mentor_after_pay")
				"colleague":
					if day >= 3:
						_talk_gig(t)
					else:
						talk("gig_after" if jobs_done() else "gig")
				_:
					talk("pool_mate")
		"board":
			talk("board")
		"pool":
			if t.has("gives") and state != "done":
				if slime.body.absorb(str(t.gives)):
					slime.pulse = 1.0
					Art.play_sound("gulp")
					floater(Content.text("fx.drank"), slime.position + Vector2(0, -slime.radius() * 2.4))
				else:
					floater(Content.text("fx.too_full"), slime.position + Vector2(0, -slime.radius() * 2.4))
		"pay":
			if state == "shift" and not t.get("paid", false):
				t.paid = true
				var n := Rules.integer("story.wage_coins")
				for i in n:
					slime.body.contents.append("coin")
				slime.body.changed.emit()
				slime.pulse = 1.2
				Art.play_sound("clink")
				floater(Content.text("fx.pay", {"n": n}), slime.position + Vector2(0, -slime.radius() * 2.4))
				state = "home"
		"exit":
			if state == "home" and heroes.state == "idle":
				if hero_result == "":
					hero_result = "none"
				_finish()
			elif state in ["morning", "shift"]:
				talk("not_yet")


## A blow lands. A mud shell takes it instead of you: true = no incident.
func absorb_hit() -> bool:
	for id in slime.body.contents:
		if "armor" in slime.body.items.get(id, {}).get("tags", []):
			slime.body.remove(id)
			Art.play_sound("bump")
			slime.pulse = 1.5
			floater(Content.text("fx.armor_broke"), slime.position + Vector2(0, -slime.radius() * 2.6))
			hero_result = "armored"
			return true
	return false


func _on_struck() -> void:
	had_incident = true
	hero_result = "incident"
	busy = true
	Art.play_sound("pop")
	var at := gpos
	var rnd := RandomNumberGenerator.new()
	for id in slime.body.contents.duplicate():
		drop_item(id, at + Vector2(rnd.randf_range(-160, 160), rnd.randf_range(-100, 100)), 0.4)
	slime.body.contents.clear()
	slime.body.changed.emit()
	slime.visible = false
	path.clear()
	goal = {}
	floater(Content.text("fx.exp"), proj(at) + Vector2(0, -200))
	await get_tree().create_timer(0.8).timeout
	# Brand picks up the pay
	var got := 0
	for t in things.duplicate():
		if t.kind == "item" and str(t.get("id", "")) == "coin" and t.g.distance_to(at) < 400.0:
			remove_thing(t)
			got += 1
	if got > 0:
		Art.play_sound("clink")
		floater(Content.text("fx.gold", {"n": got}), proj(heroes.g) + Vector2(0, -300))
	await get_tree().create_timer(Rules.num("story.respawn_seconds")).timeout
	Art.play_sound("bell")
	var pool := find("pool")
	gpos = pool.g + Vector2(80, 30)
	slime.visible = true
	slime.pulse = 1.4
	Art.play_sound("plip")
	busy = false


# ---------------------------------------------------------------- Gig (day 3)

## Talking to Gig before the Heroes reach him is the warning: he stays in the grass.
func _talk_gig(t: Dictionary) -> void:
	match gig_state:
		"", "wandering":
			await talk("gig")
			gig_state = "warned"
			var grass := find("grass")
			if not grass.is_empty():
				_gig_to = grass.rect.get_center()
				t.walk = true
		"warned":
			talk("gig_after")
		"hit":
			talk("gig_after_hit")
		_:
			pass


func _update_gig(dt: float) -> void:
	if gig_state != "wandering" and gig_state != "warned":
		return
	var gig := find("npc", "colleague")
	if gig.is_empty() or not gig.node.visible:
		return
	if gig_state == "warned" and not gig.get("walk", false):
		return
	var d: Vector2 = _gig_to - gig.g
	if d.length() > 4.0:
		gig.g += d.normalized() * minf(d.length(), Rules.num("story.gig_speed", 90.0) * dt)
	elif gig_state == "warned":
		gig.node.holding = true          # flat in the grass, like you taught him
		gig.walk = false
	if gig_state == "wandering" and heroes.state == "walk" and heroes.g.distance_to(gig.g) < Rules.num("plane_heroes.spot_range", 400.0) * 0.8:
		gig_state = "ambushed"
		heroes.ambush(gig.g, func(): _gig_hit(gig))


func _gig_hit(gig: Dictionary) -> void:
	Art.play_sound("pop")
	floater(Content.text("fx.exp"), proj(gig.g) + Vector2(0, -200))
	gig.node.visible = false
	await get_tree().create_timer(Rules.num("story.respawn_seconds") + 2.0).timeout
	var pool := find("pool")
	gig.g = pool.g + Vector2(60, -90)
	gig.node.visible = true
	gig.node.pulse = 1.4
	gig_state = "hit"


func _finish() -> void:
	if state == "done":
		return
	state = "done"
	day_finished.emit(slime.body.count("coin"))


# for tests
func pedestal_full() -> bool:
	return jobs_done()


## Dev/screenshot helper: bring the Heroes in now.
func debug_heroes() -> void:
	dialogue.auto_seconds = 0.05
	busy = false
	state = "home"
	gpos = Vector2(1500, 620)


## Screenshots: the Heroes asleep next to the slime.
func debug_nap() -> void:
	debug_heroes()
	await get_tree().create_timer(1.0).timeout
	set_mode("four", 0.1)
	await get_tree().create_timer(1.5).timeout
	heroes.start([Vector2(1800, 640), Vector2(1650, 640), Vector2(1650, 300)])
	await get_tree().create_timer(1.2).timeout
	heroes.spores(heroes.g)
