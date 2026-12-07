extends Node
## Headless test of the vertical slice. Run from mobile/:
##   godot --headless --fixed-fps 60 --path . res://tests/slice_test.tscn
## 1. The whole slice in order, hiding from the Heroes: prologue -> pot -> pay -> hide -> home with 3 coins -> end.
## 2. The Meadow alone, walking into the Heroes with the pay: incident, Brand takes the coins, respawn, home with 0.
## 3. The Meadow alone, throwing a coin while they choose: Brand goes for it.

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  FAIL ") + what)
	if not ok:
		fails += 1


func wait_until(cond: Callable, seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await get_tree().process_frame
		t += 1.0 / 60.0
	return cond.call()


func wait(seconds: float) -> void:
	await wait_until(func(): return false, seconds)


func _ready() -> void:
	await full_run()
	await incident_run()
	await coin_run()
	print("FAILS: %d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


# positions come from data/meadow.json, so moving things there doesn't break the test
func at(kind: String, n: int = 0, file := "meadow") -> float:
	var found := 0
	for o in Content.dict(file).get("objects", []):
		if o.get("kind") == kind or o.get("id") == kind:
			if found == n:
				return float(o.get("x", (float(o.get("from", 0)) + float(o.get("to", 0))) * 0.5))
			found += 1
	return 0.0


func meadow_go(m: Node, x: float, secs: float = 12.0) -> void:
	m.tap_world(Vector2(x, -20))
	await wait_until(func(): return m.slime.target.is_empty() and absf(m.slime.position.x - x) < 40.0, secs)
	await wait(0.3)


func full_run() -> void:
	print("full slice, hiding")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.start_menu = false
	add_child(main)
	await wait(0.5)
	check(main.current.has_method("choose_attack"), "starts with the prologue")
	main.current.choose_attack()
	check(await wait_until(func(): return main.current.has_method("jobs_done"), 30.0), "prologue ends on the Meadow")
	var m: Node = main.current
	check(m.day == 1 and m.mode == "line", "day 1: the Meadow on the line")
	m.dialogue.auto_seconds = 0.2
	await wait_until(func(): return not m.busy and not m.dialogue.active, 15.0)
	await plane_go(m, "shard", 0)
	await plane_go(m, "shard", 0)
	await plane_go(m, "shard", 0)
	await plane_go(m, "resin", 0, 20.0)
	await wait(2.0)
	check(m.slime.body.contents == ["pot"], "glued the pot: %s" % [m.slime.body.contents])
	await plane_go(m, "pedestal", 0, 20.0)
	check(m.pedestal_full(), "pot on the stand")
	check(await wait_until(func(): return m.state == "shift" and not m.busy, 15.0), "shift bell, Novecento talks")
	await plane_go(m, "pay", 0, 25.0)
	check(m.state == "home" and m.slime.body.count("coin") == 3, "pay inside: 3 coins")
	var grass: Dictionary = m.find("grass")
	m.go_to(Vector2(grass.rect.get_center().x, m.gpos.y))
	await wait_until(func(): return m.path.is_empty(), 20.0)
	m.slime.holding = true
	await wait(0.6)
	check(m.hidden_now(), "flat in the tall grass with the pay")
	check(await wait_until(func(): return m.hero_result != "", 40.0), "the Heroes came and went (%s)" % m.hero_result)
	check(m.hero_result in ["passed", "hidden"], "not seen")
	m.slime.holding = false
	await wait_until(func(): return m.heroes.state == "idle", 20.0)
	await plane_go(m, "exit", 0, 30.0)
	check(await wait_until(func(): return main.current.has_method("give_pay"), 10.0), "home")
	var h: Node = main.current
	check(h.coins == 3, "home with 3 coins")
	h.dialogue.auto_seconds = 0.2
	await wait_until(func(): return h._phase == "give", 15.0)
	h.give_pay()
	check(await wait_until(func(): return h._phase == "done", 20.0), "Ada counted, Bit played")
	check(h.given == 3, "gave 3 coins")
	await day_two(main)
	await day_three(main)
	check(await wait_until(func(): return main.current is CanvasLayer, 20.0), "end card")
	main.queue_free()
	await wait(0.3)


func plane_go(m: Node, kind: String, n: int = 0, secs := 15.0) -> void:
	var t: Dictionary = {}
	var k := 0
	for x in m.things:
		if (x.kind == kind or str(x.get("id", "")) == kind) and x.kind != "placed":
			if k == n:
				t = x
				break
			k += 1
	if t.is_empty():
		print("  (no %s %d)" % [kind, n])
		return
	m.use(t)
	await wait_until(func(): return m.path.is_empty() and m.goal.is_empty(), secs)
	await wait(0.3)


func day_two(main: Node) -> void:
	print("day 2: the line opens, sprout, mud shell, same pay")
	check(await wait_until(func(): return main.current.has_method("jobs_done"), 15.0) and main.current.day == 2, "day 2 on the Meadow")
	var m: Node = main.current
	m.dialogue.auto_seconds = 0.2
	check(m.mode == "line" and m.depth < 0.01, "day 2 starts on the line")
	check(await wait_until(func(): return not m.busy and m.mode == "four", 20.0), "Novecento: look down. The line opens: 4 directions")
	check(m.depth > 0.95, "the plane is seen from above")
	await plane_go(m, "seed")
	await plane_go(m, "pool")
	check(await wait_until(func(): return m.slime.body.count("sprout") == 1, 4.0), "seed + water from the Pool = sprout")
	await plane_go(m, "mud")
	await plane_go(m, "pebble")
	check(await wait_until(func(): return m.slime.body.count("armor") == 1, 4.0), "mud + pebble = shell")
	await plane_go(m, "shard", 0)
	await plane_go(m, "pedestal", 0)
	await plane_go(m, "shard", 0)
	await plane_go(m, "shard", 0)
	await plane_go(m, "resin", 0, 20.0)
	await wait(2.0)
	await plane_go(m, "pedestal", 1, 20.0)
	check(m.jobs_done(), "pot and sprout both placed: %s" % [m.slime.body.contents])
	check(await wait_until(func(): return m.state == "shift" and not m.busy, 15.0), "day 2 bell")
	await plane_go(m, "pay", 0, 25.0)
	check(m.slime.body.count("coin") == 3, "same pay: 3 coins")
	await plane_go(m, "colleague", 0, 25.0)
	await wait(0.5)
	m.use(m.find("exit"))
	check(await wait_until(func(): return m.hero_result != "", 40.0), "the Heroes on the way home (4 directions)")
	check(m.hero_result == "armored" and not m.had_incident, "the shell took the blow (%s)" % m.hero_result)
	await wait_until(func(): return m.heroes.state == "idle", 20.0)
	await plane_go(m, "exit", 0, 30.0)
	check(await wait_until(func(): return main.current.has_method("give_pay"), 10.0) and main.current.coins == 3, "home on day 2 with 3 coins")
	var h: Node = main.current
	h.dialogue.auto_seconds = 0.2
	await wait_until(func(): return h._phase == "give", 15.0)
	h.give_pay()


func day_three(main: Node) -> void:
	print("day 3: open from the start, 2 pots + 1 sprout")
	check(await wait_until(func(): return main.current.has_method("jobs_done") and main.current.day == 3, 20.0), "day 3 on the Meadow")
	var m: Node = main.current
	m.dialogue.auto_seconds = 0.1
	check(m.mode == "four" and m.depth > 0.95, "day 3 starts on the plane")
	await wait_until(func(): return not m.busy, 15.0)
	m._round = 99   # the Heroes' rounds have their own test (gig_run)
	await plane_go(m, "seed")
	await plane_go(m, "pool")
	await wait_until(func(): return m.slime.body.count("sprout") == 1, 4.0)
	await plane_go(m, "pedestal", 0, 20.0)
	for pot in 2:
		for i in 3:
			await plane_go(m, "shard", 0, 20.0)
		await plane_go(m, "resin", 0, 25.0)
		await wait(2.0)
		await plane_go(m, "pedestal", 1 + pot, 25.0)
	check(m.jobs_done(), "two pots and a sprout: %s" % [m.slime.body.contents])
	check(await wait_until(func(): return m.state == "shift" and not m.busy, 15.0), "day 3 bell")
	await plane_go(m, "pay", 0, 25.0)
	check(m.slime.body.count("coin") == 3, "same pay again: 3 coins")
	await plane_go(m, "exit", 0, 40.0)
	check(await wait_until(func(): return main.current.has_method("give_pay"), 10.0), "home on day 3")
	var h: Node = main.current
	h.dialogue.auto_seconds = 0.2
	await wait_until(func(): return h._phase == "give", 15.0)
	h.give_pay()


func _meadow_with_pay() -> Node:
	var m: Node = load("res://scenes/plane_meadow.gd").new()
	m.day = 1
	add_child(m)
	m.dialogue.auto_seconds = 0.05
	await wait_until(func(): return not m.busy, 15.0)
	m.state = "home"
	for i in 3:
		m.slime.body.contents.append("coin")
	m.slime.body.changed.emit()
	return m


func incident_run() -> void:
	print("day 1, incident with the pay")
	var m: Node = await _meadow_with_pay()
	var finished := [-1]
	m.day_finished.connect(func(c): finished[0] = c)
	m.go_to(Vector2(2300, m.gpos.y))
	check(await wait_until(func(): return m.heroes.state == "menu", 30.0), "spotted: their menu opens")
	check(await wait_until(func(): return m.had_incident, 10.0), "Brand's attack: incident")
	await wait(1.2)
	check(m.slime.body.count("coin") == 0, "the pay is gone: Brand took it")
	check(await wait_until(func(): return m.slime.visible, 6.0) and m.gpos.x < 500.0, "back at the Pool")
	await wait_until(func(): return m.heroes.state == "idle", 25.0)
	await plane_go(m, "exit", 0, 30.0)
	check(await wait_until(func(): return finished[0] == 0, 5.0), "home with 0 coins (%d)" % finished[0])
	m.queue_free()
	await wait(0.3)


func coin_run() -> void:
	print("day 1, throwing a coin")
	var m: Node = await _meadow_with_pay()
	var looted := [0]
	m.heroes.looted.connect(func(n): looted[0] += n)
	m.go_to(Vector2(2300, m.gpos.y))
	check(await wait_until(func(): return m.heroes.state == "menu", 30.0), "spotted")
	m.throw_top(m.gpos + Vector2(400, 0))
	check(await wait_until(func(): return looted[0] > 0, 8.0), "Brand went for the coin")
	check(m.slime.body.count("coin") == 2, "two coins left inside")
	m.queue_free()
