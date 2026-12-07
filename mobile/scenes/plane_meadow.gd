extends "res://scenes/plane_world.gd"
## Day 2 (turno 2) on the plane. It starts like day 1, on the line. Novecento
## tells Slayme to look down, at the ground: the line opens into the Meadow
## seen from above, four directions (the way the Heroes walk). The job doubles
## (a pot and a sprout), the pay doesn't. On the way home the Heroes do their
## round in four directions too.
## Layout: data/meadow_d2.json. Lines: data/dialogue/meadow_d2.json.

signal day_finished(coins: int)

var day := 2
var state := "morning"     # morning, shift, home, done
var heroes: PlaneHeroes
var menu: HeroMenu
var had_incident := false
var hero_result := ""
var _bell_rung := false


func _init() -> void:
	layout_id = "meadow_d2"


func _ready() -> void:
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
	slime.pulse = 1.4
	Art.play_sound("plip")
	_morning()


func _morning() -> void:
	busy = true
	await get_tree().create_timer(Rules.num("story.first_talk_delay")).timeout
	await talk("morning")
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
	var near := heroes.state in ["menu", "loot", "strike", "pause"]
	cam_bias = ((proj(heroes.g) - slime.position) * Rules.num("plane.heroes_frame")).limit_length(450.0) if near else Vector2.ZERO
	cam_zoom_out = lerpf(cam_zoom_out, Rules.num("plane.heroes_zoom_out") if near else 1.0, minf(1.0, dt * 2.5))
	if state == "home" and heroes.state == "idle" and hero_result == "" and not had_incident and gpos.x > float(layout.get("heroes_trigger_x", 1300)):
		var pts: Array = []
		for p in layout.get("heroes_route", []):
			pts.append(Vector2(float(p[0]), float(p[1])))
		heroes.start(pts)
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
