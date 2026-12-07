extends "res://tests/slice_test.gd"
## Headless test of day 2 on the plane, the Heroes part:
##   godot --headless --fixed-fps 60 --path . res://tests/plane_test.tscn
## 1. hide in the tall grass with the pay  2. no shell: incident  3. throw a coin.


func _ready() -> void:
	await hide_run()
	await incident_run()
	await throw_run()
	print("FAILS: %d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _plane_with_pay() -> Node:
	var m: Node = load("res://scenes/plane_meadow.gd").new()
	add_child(m)
	m.dialogue.auto_seconds = 0.05
	await wait_until(func(): return not m.busy and m.mode == "four", 20.0)
	m.state = "home"
	for i in 3:
		m.slime.body.contents.append("coin")
	m.slime.body.changed.emit()
	return m


func hide_run() -> void:
	print("hide in the grass on the plane")
	var m: Node = await _plane_with_pay()
	var grass: Dictionary = m.find("grass")
	var spot: Vector2 = grass.rect.get_center()
	m.go_to(spot)
	await wait_until(func(): return m.path.is_empty(), 20.0)
	check(m.heroes.state != "idle", "the Heroes start their round")
	m.slime.holding = true
	await wait(0.6)
	check(m.hidden_now(), "flat in the tall grass, small enough")
	check(await wait_until(func(): return m.hero_result != "", 40.0) and m.hero_result in ["hidden", "passed"], "not seen (%s)" % m.hero_result)
	check(m.slime.body.count("coin") == 3, "kept the pay")
	m.queue_free()
	await wait(0.3)


func incident_run() -> void:
	print("no shell: incident")
	var m: Node = await _plane_with_pay()
	m.go_to(Vector2(1700, 640))
	check(await wait_until(func(): return m.heroes.state == "menu", 30.0), "spotted: their menu opens")
	check(await wait_until(func(): return m.had_incident, 10.0), "Brand's attack: incident")
	await wait(1.2)
	check(m.slime.body.count("coin") == 0, "the pay is gone")
	check(await wait_until(func(): return m.slime.visible, 6.0) and m.gpos.x < 500.0, "back at the Pool")
	m.queue_free()
	await wait(0.3)


func throw_run() -> void:
	print("throwing a coin on the plane")
	var m: Node = await _plane_with_pay()
	var looted := [0]
	m.heroes.looted.connect(func(n): looted[0] += n)
	m.go_to(Vector2(1700, 640))
	check(await wait_until(func(): return m.heroes.state == "menu", 30.0), "spotted")
	m.throw_top(m.gpos + Vector2(300, 200))
	check(await wait_until(func(): return looted[0] > 0, 8.0), "Brand went for the coin")
	check(m.slime.body.count("coin") == 2, "two coins left inside")
	m.queue_free()
