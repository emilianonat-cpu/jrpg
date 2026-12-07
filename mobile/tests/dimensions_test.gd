extends "res://tests/slice_test.gd"
## Headless test of the "dimensions" scene:
##   godot --headless --fixed-fps 60 --path . res://tests/dimensions_test.tscn


func _ready() -> void:
	var d: Node = load("res://scenes/dimensions.gd").new()
	add_child(d)
	await wait(0.2)
	var y0: float = d.gpos.y
	d.go_to(Vector2(d.gpos.x + 200, y0 + 300))
	await wait(2.0)
	check(absf(d.gpos.y - y0) < 0.1 and d.gpos.x > y0 * 0 + 300, "line: only left and right (%s)" % d.gpos)
	d.set_mode("four")
	await wait(2.0)
	check(d.depth > 0.95, "4 directions: the line opens into a plane")
	var g := Vector2(d.gpos.x + 150, d.gpos.y + 150)
	d.go_to(g)
	await wait(0.3)
	check(absf(d.gpos.y - y0) < 0.1, "4 directions: first along x (an L, no diagonal)")
	await wait(3.0)
	check(d.gpos.distance_to(g) < 1.0, "4 directions: arrives")
	d.set_mode("eight")
	var start: Vector2 = d.gpos
	d.go_to(start + Vector2(200, 200))
	await wait(0.3)
	var moved: Vector2 = d.gpos - start
	check(moved.x > 1.0 and absf(moved.x - moved.y) < 1.0, "8 directions: diagonal")
	d.go_to(Vector2(900, 640))
	await wait(5.0)
	check(d.slime.body.count("shard") >= 1, "swallows a shard on the plane")
	d.set_view("iso")
	await wait(0.2)
	var s: Vector2 = d.proj(d.gpos)
	check(d.unproj(s).distance_to(d.gpos) < 1.0, "iso: screen and plane agree")
	print("FAILS: %d" % fails)
	get_tree().quit(1 if fails > 0 else 0)
