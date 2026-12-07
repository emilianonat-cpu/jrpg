class_name PlaneHeroes
extends Node
## The Heroes on the plane: Brand in front, Mira and Temp on his trail. They
## walk their round in four directions only, like an overworld party.
## Turn-based like on the line: when they spot the slime the menu opens and the
## cursor takes its time; the slime moves in real time meanwhile (hide in the
## grass, run, throw a coin: they go for loot).
## Numbers: rules.json "plane_heroes" (and "heroes" for the shared ones).

signal spotted
signal struck
signal lost_target
signal looted(coins: int)
signal gone

var state := "idle"        # walk, menu, loot, strike, pause, leave, idle
var world: Node2D          # a plane_world: slime, gpos, proj(), things, hidden_now(), absorb_hit()
var menu: HeroMenu
var g := Vector2.ZERO      # Brand on the plane
var route: Array = []
var _trail: Array[Vector2] = []
var _party: Dictionary = {}
var _anim := ""
var _t := 0.0
var _loot: Dictionary = {}
var _met := false
var _swinging := false
var _step := 0.0


func r(k: String) -> float:
	return Rules.num("plane_heroes." + k, Rules.num("heroes." + k))


func setup(w: Node2D, m: HeroMenu) -> void:
	world = w
	menu = m
	for who in ["temp", "mira", "brand"]:
		var sp := ArtSprite.make(who + "_walk")
		sp.extra_scale = r("sprite_scale")
		sp.scale *= r("sprite_scale")
		sp.visible = false
		world.add_child(sp)
		_party[who] = sp


func start(points: Array) -> void:
	route = points.duplicate()
	g = route.pop_front()
	_trail = [g]
	state = "walk"
	_met = false
	for who in _party:
		_party[who].visible = true


func _toward(to: Vector2, speed: float, dt: float) -> bool:
	# four directions: x first, then y
	var d := to - g
	var st := speed * dt
	if absf(d.x) > 0.5:
		g.x += clampf(d.x, -st, st)
	elif absf(d.y) > 0.5:
		g.y += clampf(d.y, -st, st)
	else:
		return true
	return false


func tick(dt: float) -> void:
	if state == "idle":
		return
	_t += dt
	var s: Slime = world.slime
	var dist: float = g.distance_to(world.gpos)
	match state:
		"walk", "leave":
			if route.is_empty() or _toward(route[0], r("walk_speed"), dt):
				if not route.is_empty():
					route.pop_front()
				if route.is_empty():
					state = "idle"
					for who in _party:
						_party[who].visible = false
					menu.close()
					gone.emit()
					return
			_step += dt * r("step_rate")
			if fmod(_step, 1.0) < dt * r("step_rate"):
				Art.play_sound("step")
			if state == "walk" and not _met and s.visible and dist < r("spot_range") and not world.hidden_now():
				_met = true
				state = "menu"
				_t = 0.0
				menu.open("hero.spotted")
				Art.play_sound("hero_sting")
				spotted.emit()
		"menu":
			menu.set_cursor(int(_t / r("cursor_step")) % 2 * 2 if _t < r("decide_seconds") - 0.6 else 0)
			if world.hidden_now():
				menu.say("hero.lost")
				lost_target.emit()
				_leave(r("lost_pause"))
				return
			if not s.visible or dist > r("lose_range"):
				menu.say("hero.ran_away")
				_leave(r("lost_pause"))
				return
			var coins := _coins_near()
			if not coins.is_empty():
				_loot = coins[0]
				state = "loot"
				_t = 0.0
				menu.say("hero.shiny")
				return
			if _t >= r("decide_seconds"):
				state = "strike"
				_t = 0.0
				menu.set_cursor(0)
				menu.say("hero.attacks")
				_swing()
		"loot":
			if not world.things.has(_loot):
				state = "menu"
				_t = 0.0
			elif _toward(_loot.g, r("walk_speed") * 2.0, dt):
				world.remove_thing(_loot)
				looted.emit(1)
				menu.say("hero.found_gold", {"n": 1})
				state = "menu"
				_t = -r("loot_pause")
		"strike":
			if _t >= r("strike_delay") and _swinging:
				_swinging = false
				if g.distance_to(world.gpos) < r("lunge_range") and not world.hidden_now():
					if world.has_method("absorb_hit") and world.absorb_hit():
						menu.say("hero.clang")
					else:
						struck.emit()
						menu.say("hero.incident")
				else:
					menu.say("hero.miss")
				_leave(r("after_pause"))
	_trail_update()
	_draw(dt)


func _coins_near() -> Array:
	return world.things.filter(func(t): return t.kind == "item" and str(t.get("id", "")) == "coin" and not t.has("fly") and t.g.distance_to(g) < r("loot_range"))


func _swing() -> void:
	_swinging = true
	var to: Vector2 = world.gpos
	var d := to - g
	var lunge := d.normalized() * minf(d.length() - 60.0, r("lunge_range") * 0.8)
	var tw := create_tween()
	tw.tween_property(self, "g", g + lunge, r("strike_delay") * 0.7)
	_set_anim("slash", false)


func _leave(pause: float) -> void:
	state = "pause"
	var tw := create_tween()
	tw.tween_interval(pause)
	tw.tween_callback(func():
		menu.close()
		state = "leave")


func _trail_update() -> void:
	if _trail.is_empty() or _trail[0].distance_to(g) > 4.0:
		_trail.push_front(g)
		if _trail.size() > 400:
			_trail.resize(400)


func _trail_at(dist: float) -> Vector2:
	var acc := 0.0
	for i in range(1, _trail.size()):
		acc += _trail[i - 1].distance_to(_trail[i])
		if acc >= dist:
			return _trail[i]
	return _trail.back()


func _set_anim(a: String, looping := true) -> void:
	if a == _anim:
		return
	_anim = a
	for who in _party:
		var id: String = who + "_" + a
		if a == "slash" and who != "brand":
			id = who + "_idle"
		_party[who].play(id, looping or who != "brand")


func _draw(_dt: float) -> void:
	match state:
		"walk", "leave", "loot":
			_set_anim("walk")
		"menu", "pause":
			if not _swinging and _anim != "slash" or (_anim == "slash" and state == "pause" and _t > 0.6):
				_set_anim("idle")
	var places := {"brand": g, "mira": _trail_at(r("gap")), "temp": _trail_at(r("gap") * 2.0)}
	for who in _party:
		var sp: ArtSprite = _party[who]
		var p: Vector2 = places[who]
		var prev := sp.position
		sp.position = world.proj(p)
		sp.z_index = world._zfor(sp.position.y)
		if absf(sp.position.x - prev.x) > 0.3:
			sp.flip_h = sp.position.x > prev.x
	# when they face the slime, turn toward it
	if state in ["menu", "strike"]:
		for who in _party:
			_party[who].flip_h = world.gpos.x > g.x
