extends Node
## Dev tool: runs a scene and saves screenshots at given seconds.
## godot --path . res://tests/shots.tscn -- scene=res://scenes/prologue.gd at=1,3,5 out=/tmp/shots tap=2.5
var times: Array = []
var out := "/tmp/shots"
var taps: Array = []
var calls: Array = []   # "seconds:method:arg" separated by ;
var t := 0.0
var k := 0
var node: Node

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	for s in str(args.get("at", "1")).split(","):
		times.append(float(s))
	for s in str(args.get("tap", "")).split(",", false):
		taps.append(float(s))
	for s in str(args.get("call", "")).split(";", false):
		calls.append(s.split(":"))
	out = str(args.get("out", out))
	DirAccess.make_dir_recursive_absolute(out)
	var sc := str(args.get("scene", "res://scenes/main.tscn"))
	node = load(sc).instantiate() if sc.ends_with(".tscn") else load(sc).new()
	for kv in str(args.get("set", "")).split(";", false):   # set=day:1 -> node.day = 1 before it starts
		var p: PackedStringArray = kv.split(":")
		node.set(p[0], int(p[1]) if p[1].is_valid_int() else p[1])
	add_child(node)

func _process(dt: float) -> void:
	t += dt
	while not taps.is_empty() and t >= float(taps[0]):
		taps.pop_front()
		var e := InputEventScreenTouch.new()
		e.pressed = true
		e.position = get_viewport().get_visible_rect().size * Vector2(0.5, 0.6)
		Input.parse_input_event(e)
		var e2 := e.duplicate()
		e2.pressed = false
		Input.parse_input_event(e2)
	while not calls.is_empty() and t >= float(calls[0][0]):
		var c: PackedStringArray = calls.pop_front()
		if c.size() > 2:
			if c[1] == "go_to":
				var xy := c[2].split(",")
				node.call(c[1], Vector2(float(xy[0]), float(xy[1])))
			else:
				node.call(c[1], c[2])
		else:
			node.call(c[1])
	if k < times.size() and t >= float(times[k]):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/s%02d.png" % [out, k])
		k += 1
		if k >= times.size():
			get_tree().quit()
