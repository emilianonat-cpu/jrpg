class_name HeroParty
extends Node2D
## The Heroes crossing the Meadow, seen from the slime's height: only boots,
## legs and the hem of a cape fit in the frame. Their line never boils.
##
## Their battle is turn-based: when they spot the slime the menu opens and the
## cursor takes its time. The slime is not turn-based: while they choose, it
## can move, flatten in the tall grass, or throw a coin (Heroes go for loot).
## Every number is in data/rules.json under "heroes".

signal spotted
signal struck
signal lost_target
signal looted(coins: int)
signal gone

var state := "idle"     # walk, menu, loot, strike, leave, idle
var menu: HeroMenu
var meadow: Node2D       # asks: slime, slime_hidden(), coins_near(x, r), take_coin(o)
var _t := 0.0
var _step := 0.0
var _legs: Array[ArtSprite] = []
var _cape: ArtSprite
var _sword: ArtSprite
var _loot_target: Dictionary = {}
var _looted := 0
var _met := false


func _ready() -> void:
	z_index = 8
	for i in 2:
		var l := ArtSprite.make("hero_leg", true, true)
		add_child(l)
		_legs.append(l)
	_cape = ArtSprite.make("hero_cape", false, true)
	_cape.centered = true
	add_child(_cape)
	_sword = ArtSprite.make("hero_sword", false, true)
	_sword.visible = false
	add_child(_sword)
	visible = false


func start(from_x: float) -> void:
	position = Vector2(from_x, 0)
	state = "walk"
	visible = true
	_met = false
	_looted = 0


func r(key: String) -> float:
	return Rules.num("heroes." + key)


func tick(dt: float) -> void:
	if state == "idle":
		return
	_t += dt
	var s: Slime = meadow.slime
	match state:
		"walk", "leave":
			position.x -= r("walk_speed") * dt
			_step += dt * r("step_rate")
			if fmod(_step, 1.0) < dt * r("step_rate"):
				Art.play_sound("step")
			if state == "walk" and not _met and absf(s.position.x - position.x) < r("spot_range") and not meadow.slime_hidden() and not meadow.slime_away():
				_met = true
				state = "menu"
				_t = 0.0
				menu.open("hero.spotted")
				Art.play_sound("hero_sting")
				spotted.emit()
			if position.x < meadow.view_left() - 600.0:
				state = "idle"
				visible = false
				menu.close()
				gone.emit()
		"menu":
			menu.set_cursor(int(_t / r("cursor_step")) % 2 * 2 if _t < r("decide_seconds") - 0.6 else 0)
			if meadow.slime_hidden():
				menu.say("hero.lost")
				lost_target.emit()
				_leave(r("lost_pause"))
				return
			if meadow.slime_away():
				menu.say("hero.ran_away")
				_leave(r("lost_pause"))
				return
			var coins: Array = meadow.coins_near(position.x, r("loot_range"))
			if not coins.is_empty():
				_loot_target = coins[0]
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
			var tx := float(_loot_target.get("x", position.x))
			position.x = move_toward(position.x, tx, r("walk_speed") * 2.0 * dt)
			_step += dt * r("step_rate") * 2.0
			if absf(position.x - tx) < 8.0:
				if meadow.take_coin(_loot_target):
					_looted += 1
					looted.emit(1)
					menu.say("hero.found_gold", {"n": 1})
				state = "menu"
				_t = -r("loot_pause")
		"strike":
			if _t >= r("strike_delay") and _sword.visible:
				var near := absf(s.position.x - position.x) < r("lunge_range")
				if near and not meadow.slime_hidden():
					if meadow.has_method("absorb_hit") and meadow.absorb_hit():
						menu.say("hero.clang")
					else:
						struck.emit()
						menu.say("hero.incident")
				else:
					menu.say("hero.miss")
				_leave(r("after_pause"))
	_pose()


func _leave(pause: float) -> void:
	state = "pause"
	var tw := create_tween()
	tw.tween_interval(pause)
	tw.tween_callback(func():
		menu.close()
		_sword.visible = false
		state = "leave")


func _swing() -> void:
	_sword.visible = true
	var s: Slime = meadow.slime
	var lunge := clampf(s.position.x - position.x, -r("lunge_range"), r("lunge_range"))
	var tw := create_tween()
	tw.tween_property(self, "position:x", position.x + lunge * 0.8, r("strike_delay") * 0.7)
	_sword.position = Vector2(-60, -900)
	_sword.rotation = -0.9
	var sw := create_tween()
	sw.tween_property(_sword, "rotation", 0.05, r("strike_delay")).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)


func _pose() -> void:
	var a := sin(_step * PI)
	var lift := r("step_lift")
	_legs[0].position = Vector2(-70, -maxf(0.0, a) * lift)
	_legs[1].position = Vector2(70, -maxf(0.0, -a) * lift)
	_cape.position = Vector2(-10 + sin(_t * 2.0) * 6.0, -820)
	_cape.rotation = sin(_t * 1.6) * 0.03
