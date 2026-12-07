extends "res://tests/slice_test.gd"
## Headless test of day 2 on the plane, the Heroes part:
##   godot --headless --fixed-fps 60 --path . res://tests/plane_test.tscn
## 1. hide in the tall grass with the pay  2. no shell: incident  3. throw a coin
## 4. throw a blue mushroom: they nap, nobody gets hurt.


func _ready() -> void:
	await hide_run()
	await incident_run()
	await throw_run()
	await mushroom_run()
	await gig_run(false)
	await gig_run(true)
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


func mushroom_run() -> void:
	print("a blue mushroom puts them to sleep")
	var m: Node = await _plane_with_pay()
	m.slime.body.contents.append("mushroom")
	m.slime.body.changed.emit()
	m.go_to(Vector2(1700, 640))
	check(await wait_until(func(): return m.heroes.state == "menu", 30.0), "spotted")
	m.throw_top(m.heroes.g)
	check(await wait_until(func(): return m.heroes.state == "sleep", 3.0), "they doze off")
	check(await wait_until(func(): return m.heroes.state in ["leave", "idle"], 12.0), "they wake up and wander off")
	check(not m.had_incident and m.slime.body.count("coin") == 3, "no incident, pay kept")
	m.queue_free()


## Day 3: Gig walks off to see the Heroes. Not warned: they hit him. Warned: he hides.
func gig_run(warn: bool) -> void:
	print("day 3, Gig %s" % ("warned" if warn else "not warned"))
	var m: Node = load("res://scenes/plane_meadow.gd").new()
	m.day = 3
	add_child(m)
	m.dialogue.auto_seconds = 0.05
	await wait_until(func(): return not m.busy, 15.0)
	var ambushed := [false]
	if warn:
		await plane_go(m, "colleague", 0, 20.0)
		await wait_until(func(): return not m.dialogue.active, 10.0)
		check(m.gig_state == "warned", "told Gig not to go")
	m.go_to(Vector2(860, 1250))
	check(await wait_until(func(): return m.heroes.state != "idle", 20.0), "the Heroes come during the shift")
	m.slime.visible = false    # out of their way: this test is about Gig
	while m.heroes.state != "idle":
		if m.heroes.state == "ambush":
			ambushed[0] = true
		await get_tree().process_frame
	if warn:
		check(not ambushed[0] and m.gig_state == "warned", "Gig stayed in the grass, nobody got hit")
	else:
		check(ambushed[0], "the Heroes met Gig on their road")
		check(await wait_until(func(): return m.gig_state == "hit", 10.0), "Gig: incident, back at the Pool")
	m.queue_free()
	await wait(0.3)
