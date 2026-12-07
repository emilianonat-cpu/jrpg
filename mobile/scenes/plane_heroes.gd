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

var state := "idle"        # walk, menu, loot, strike, pause, leave, idle, sleep, ambush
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
var _ambush_at := Vector2.ZERO
var _ambush_hit := Callable()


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
				_emote("brand", "exclamation")
				spotted.emit()
		"menu":
			menu.set_cursor(int(_t / r("cursor_step")) % 2 * 2 if _t < r("decide_seconds") - 0.6 else 0)
			if world.hidden_now():
				menu.say("hero.lost")
				_emote("brand", "question")
				_emote("temp", "question", 0.25)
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
				_emote("temp", "cash")
				return
			if _t >= r("decide_seconds"):
				state = "strike"
				_t = 0.0
				menu.set_cursor(0)
				menu.say("hero.attacks")
				_swing()
		"ambush":
			# another mob on their road (Gig): same menu, same blow
			menu.set_cursor(0 if _t > r("decide_seconds") * 0.5 else 2)
			if _t >= r("decide_seconds") and not _swinging and _ambush_hit.is_valid():
				_swing(_ambush_at)
			elif _swinging and _t >= r("decide_seconds") + r("strike_delay"):
				_swinging = false
				_ambush_hit.call()
				_ambush_hit = Callable()
				menu.say("hero.incident_other")
				var tw := create_tween()
				tw.tween_interval(r("after_pause"))
				tw.tween_callback(func():
					menu.close()
					if state == "ambush":
						state = "walk")
		"sleep":
			# the blue mushroom's spores: they sit down and doze; the slime walks off
			if _t >= r("sleep_seconds"):
				menu.say("hero.wakes")
				for who in _party:
					_emote(who, "question", randf() * 0.4)
				_met = true
				_leave(r("lost_pause"))
				lost_target.emit()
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
					_emote("mira", "dots3")
				_leave(r("after_pause"))
	_trail_update()
	_draw(dt)


## A blue mushroom landed at `at`: if the party is near, they all yawn and doze off.
func spores(at: Vector2) -> bool:
	if not state in ["walk", "menu", "loot"] or g.distance_to(at) > r("spore_range"):
		return false
	state = "sleep"
	_t = 0.0
	_met = true
	if not menu.visible:
		menu.open("hero.yawn")
	else:
		menu.say("hero.yawn")
	Art.play_sound("squish")
	var k := 0.0
	for who in _party:
		_emote(who, "sleeps", k, r("sleep_seconds") - k)
		k += 0.35
	return true


func _emote(who: String, id: String, delay := 0.0, secs := 1.3) -> void:
	if not world.has_method("emote_at") or not _party.has(who):
		return
	if delay <= 0.0:
		world.emote_at(_party[who], id, secs)
	else:
		get_tree().create_timer(delay).timeout.connect(func(): world.emote_at(_party[who], id, secs))


func _coins_near() -> Array:
	return world.things.filter(func(t): return t.kind == "item" and str(t.get("id", "")) == "coin" and not t.has("fly") and t.g.distance_to(g) < r("loot_range"))


## Another mob on the road: they stop, open the menu and hit it. on_hit runs at the blow.
func ambush(at: Vector2, on_hit: Callable) -> void:
	state = "ambush"
	_t = 0.0
	_ambush_at = at
	_ambush_hit = on_hit
	menu.open("hero.spotted")
	Art.play_sound("hero_sting")
	_emote("brand", "exclamation")


func _swing(to: Vector2 = Vector2.INF) -> void:
	_swinging = true
	if to == Vector2.INF:
		to = world.gpos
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
		"sleep":
			_set_anim("idle")
			for who in _party:
				_party[who].rotation = sin(_t * 2.0 + who.length()) * 0.06
		"menu", "pause", "ambush":
			for who in _party:
				_party[who].rotation = 0.0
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
	if state in ["menu", "strike", "ambush"]:
		var face: Vector2 = _ambush_at if state == "ambush" else world.gpos
		for who in _party:
			_party[who].flip_h = face.x > g.x
