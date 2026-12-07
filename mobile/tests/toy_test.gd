extends Node
## Headless test of the slime toy. Run from mobile/:
##   godot --headless --path . res://tests/toy_test.tscn
## It checks the body rules, then plays the toy by itself: gathers three
## shards and the resin, waits for the pot to glue itself inside, places it,
## tries the roots full and empty, spits, flattens in the grass, fills the chest.

var fails := 0
var toy: Node2D


func check(ok: bool, what: String) -> void:
	if ok:
		print("  ok  ", what)
	else:
		fails += 1
		print("  FAIL ", what)


func _ready() -> void:
	await get_tree().process_frame
	body_rules()
	toy = load("res://scenes/toy.tscn").instantiate()
	get_tree().root.add_child(toy)
	await get_tree().process_frame
	toy.set_process(false)
	play()
	touches()
	print("FAILS: %d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func body_rules() -> void:
	print("body rules")
	var defs: Dictionary = Content.dict("items")
	var b := BodyModel.new()
	b.setup(defs.items, defs.recipes)
	var r0 := b.radius()
	check(b.absorb("feather") and b.absorb("pebble") and b.absorb("coin"), "absorbs three things")
	check(b.ordered() == ["pebble", "coin", "feather"], "heavy at the bottom, light on top: %s" % [b.ordered()])
	check(b.top() == "feather", "the top is the lightest")
	check(b.radius() > r0, "swells with volume")
	var s_full := b.speed()
	check(b.release_top() == "feather" and b.top() == "coin", "spit releases the top")
	check(b.speed() >= s_full, "lighter is not slower")
	var b2 := BodyModel.new()
	b2.setup(defs.items, defs.recipes)
	var n := 0
	while b2.absorb("pot"):
		n += 1
	check(n >= 1 and not b2.can_absorb("pot"), "capacity stops absorbing (%d pots fit)" % n)
	var b3 := BodyModel.new()
	b3.setup(defs.items, defs.recipes)
	for id in ["shard", "shard", "resin", "shard"]:
		b3.absorb(id)
	for i in 120:
		b3.update(1.0 / 60.0)
	check(b3.contents == ["pot"], "three shards and resin glue into a pot: %s" % [b3.contents])


func run(seconds: float) -> void:
	for i in int(seconds * 60.0):
		toy.tick(1.0 / 60.0)


func go(x: float, seconds: float = 12.0) -> void:
	toy.tap_world(Vector2(x, -20))
	run(seconds)


func play() -> void:
	print("play")
	var s: Slime = toy.slime
	for x in [540.0, 720.0, 1090.0, 1210.0]:
		go(x, 6.0)
	run(2.0)
	check(s.body.contents == ["pot"], "carried the glued pot: %s" % [s.body.contents])
	go(1420.0)
	check(toy.pedestal_full() and s.body.contents.is_empty(), "pot on the stand")
	go(1640.0)
	go(1760.0)
	check(s.body.contents.size() == 2, "feather and pebble inside")
	toy.tap_world(Vector2(2600, -20))
	run(14.0)
	check(s.position.x < 2020.0, "too full to pass under the roots (x=%d)" % s.position.x)
	toy.spit()
	run(0.5)
	toy.spit()
	run(1.5)
	check(s.body.contents.is_empty() and toy.items_on_ground("pebble").size() == 1, "spat both things out")
	go(2260.0)
	go(2340.0)
	check(s.position.x > 2200.0 and s.body.count("coin") == 2, "small enough to pass, picked up two coins")
	go(2720.0)
	check(toy.chest_count() == 2, "coins in the chest")
	go(600.0, 16.0)
	s.holding = true
	run(1.0)
	check(s.in_hiding, "flat and small in the tall grass = hidden")
	s.holding = false
	run(1.0)
	check(not s.in_hiding, "standing up = visible")


func touches() -> void:
	print("touch: a thing next to the slime is not the slime")
	var s: Slime = toy.slime
	toy._drop("seed", s.position + Vector2(s.body.radius() + 30.0, 0), Vector2.ZERO)
	for i in 30:
		toy.tick(1.0 / 60.0)
	var seed: Dictionary = toy.items_on_ground("seed").back()
	var n: int = s.body.count("seed")
	var at := Vector2(float(seed.x), -20)
	toy.press_at(at, Vector2(300, 600))
	check(s.target == seed, "touching the seed targets the seed at once")
	toy.release_at(at)
	for i in 120:
		toy.tick(1.0 / 60.0)
	check(s.body.count("seed") == n + 1, "and swallows it, no spit")
