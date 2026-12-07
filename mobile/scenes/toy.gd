extends Node2D
## Phase 1 of the mobile redesign: the slime toy.
##
## One strip of meadow seen from the side, at grass level. No story, no
## Heroes: only the body. The question this scene must answer is
## "is it fun to play with the slime for five minutes, with no goal?"
##
## Touch only (the mouse is turned into touches in project settings):
##   tap the meadow        -> go there
##   tap a thing           -> go there and do the obvious thing
##   tap the slime         -> spit what is on top
##   hold the slime        -> flatten (hide in the tall grass, if small enough)
##   drag from the slime   -> throw what is on top
##   hold a thing          -> look at it
##
## The world layout is data/world.json, item stats data/items.json, every
## number data/rules.json, every word data/text/en.json, every image the art pack.

const SlimeScript := preload("res://scenes/slime.gd")

var world_id := "world"
var usable_kinds: Array = ["item", "pedestal", "chest"]
var show_help := true
var dialogue: Node = null
var world: Dictionary = {}
var width := 3000.0
var objects: Array[Dictionary] = []
var slime: Slime
var cam: Camera2D
var far: Node2D
var blades: Array[Dictionary] = []
var help: Label
var aim_line: Line2D
var font: Font
var now := 0.0
## Scenes built on the toy can push the camera (e.g. to frame the Heroes).
var cam_bias := 0.0
var cam_zoom_out := 1.0
var _press: Dictionary = {}
var _marker: ArtSprite
var _marker_tw: Tween
var _was_hidden := false


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.html(str(Art.entry("sky").get("color", "#f4efe3"))))
	font = Art.font("main")
	world = Content.dict(world_id)
	width = float(world.get("width", 3000))
	var defs := Content.dict("items")
	_build_background()
	_build_objects()
	slime = SlimeScript.new()
	slime.position = Vector2(float(world.get("start_x", 100)), 0)
	slime.z_index = 2
	slime.body.setup(defs.get("items", {}), defs.get("recipes", []))
	slime.arrived.connect(_on_arrived)
	slime.body.combined.connect(func(_r, _res): Art.play_sound("ding"); slime.pulse = 1.2)
	add_child(slime)
	_build_grass()
	aim_line = Line2D.new()
	aim_line.width = 6
	aim_line.default_color = Color(0.16, 0.14, 0.13, 0.5)
	aim_line.z_index = 20
	add_child(aim_line)
	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	_build_ui()
	_update_camera(1.0)


# ---------------------------------------------------------------- building

func _sprite(id: String, pos: Vector2, z: int = 0, bottom := true, still := false) -> ArtSprite:
	var s := ArtSprite.make(id, bottom, still)
	s.position = pos
	s.z_index = z
	add_child(s)
	return s


func _build_background() -> void:
	far = Node2D.new()
	far.z_index = -10
	add_child(far)
	var hills := Art.texture("hills")
	if hills:
		var x := -hills.get_width()
		while x < width * 1.2:
			var s := Sprite2D.new()
			s.texture = hills
			s.centered = false
			s.position = Vector2(x, -hills.get_height() + 60)
			far.add_child(s)
			x += hills.get_width()
	var ground := Sprite2D.new()
	ground.texture = Art.texture("ground")
	ground.centered = false
	ground.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	ground.region_enabled = true
	ground.region_rect = Rect2(0, 0, width + 2000, 1200)
	ground.position = Vector2(-1000, 0)
	ground.z_index = -5
	add_child(ground)
	var edge := Art.texture("ground_edge")
	if edge:
		var e := Sprite2D.new()
		e.texture = edge
		e.hframes = maxi(1, int(Art.entry("ground_edge").get("frames", 1)))
		e.centered = false
		e.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		e.region_enabled = true
		e.region_rect = Rect2(0, 0, width + 2000, edge.get_height())
		e.position = Vector2(-1000, -edge.get_height() * 0.5)
		e.z_index = -4
		add_child(e)
	var sg := Sprite2D.new()
	sg.texture = Art.texture("short_grass")
	if sg.texture:
		sg.centered = false
		sg.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		sg.region_enabled = true
		sg.region_rect = Rect2(0, 0, width + 2000, sg.texture.get_height())
		sg.position = Vector2(-1000, -sg.texture.get_height() + 4)
		sg.z_index = -4
		add_child(sg)


func _build_objects() -> void:
	for o in world.get("objects", []):
		var d: Dictionary = o.duplicate()
		var x := float(d.get("x", 0))
		match str(d.kind):
			"pool":
				d.node = _sprite("pool", Vector2(x, 14), -3)
			"tree":
				d.node = _sprite("tree", Vector2(x, 6), -2)
			"item":
				d.node = _sprite(str(_item_def(d.id).get("art", "missing")), Vector2(x, 0), 1)
				d.vel = Vector2.ZERO
			"pedestal":
				d.node = _sprite(str(d.get("art", "pedestal")), Vector2(x, 0), 0)
				d.full = false
			"chest":
				d.node = _sprite("chest", Vector2(x, 0), 0)
				d.count = 0
			"roots":
				d.node = _sprite("roots", Vector2(x, 4), 5)
			_:
				_build_extra(d)
		objects.append(d)


## For scenes built on the toy: other kinds of objects.
func _build_extra(d: Dictionary) -> void:
	if d.has("art"):
		d.node = _sprite(str(d.art), Vector2(float(d.get("x", 0)), float(d.get("y", 0))), int(d.get("z", 0)))


func _build_grass() -> void:
	var per := Rules.num("grass.blades_per_100px")
	var h := Rules.num("grass.height")
	for o in objects:
		if o.kind != "grass":
			continue
		var a := float(o.from)
		var b := float(o.to)
		var n := int((b - a) / 100.0 * per)
		for i in n:
			var front := i % 3 != 1
			var x := a + (b - a) * (float(i) + randf() * 0.6) / float(n)
			var s := _sprite("grass_blade" if i % 2 == 0 else "grass_blade_light", Vector2(x, 18 if front else 2), 10 if front else -1)
			var sc := (0.75 + randf() * 0.4) * (h / 300.0) * (1.0 if front else 0.7)
			s.scale = Vector2(1.0 + randf() * 0.5, sc)
			blades.append({"node": s, "x": x, "phase": randf() * TAU})


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var theme := Theme.new()
	if font:
		theme.default_font = font
	theme.default_font_size = 30
	help = Label.new()
	help.theme = theme
	help.text = Content.text("help.start")
	help.visible = show_help
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.set_anchors_preset(Control.PRESET_TOP_WIDE)
	help.offset_left = 28
	help.offset_right = -28
	help.offset_top = 36
	help.add_theme_color_override("font_color", Color.html("#2a2522"))
	layer.add_child(help)
	var restart := Button.new()
	restart.theme = theme
	restart.text = Content.text("help.restart")
	restart.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	restart.offset_left = -260
	restart.offset_top = -110
	restart.offset_right = -24
	restart.offset_bottom = -30
	restart.pressed.connect(func(): get_tree().reload_current_scene())
	restart.visible = show_help
	layer.add_child(restart)


func _item_def(id: String) -> Dictionary:
	return slime.body.items.get(id, {}) if slime else Content.dict("items").get("items", {}).get(id, {})


# ---------------------------------------------------------------- loop

func _process(dt: float) -> void:
	tick(dt)


func tick(dt: float) -> void:
	now += dt
	if not _press.is_empty():
		var held := now - float(_press.t)
		if _press.on_slime and not _press.drag and held > Rules.num("input.hold_seconds"):
			if not slime.holding:
				Art.play_sound("squish")
			slime.holding = true
		elif not _press.on_slime and not _press.looked and not _press.steer and held > Rules.num("input.look_seconds"):
			_press.looked = true
			_look(_press.world)
	slime.tick(dt, _blocker)
	_update_items(dt)
	_update_grass()
	_update_hidden()
	_update_camera(dt)


func _blocker(from_x: float, to_x: float) -> float:
	to_x = clampf(to_x, 20.0, width - 20.0)
	for o in objects:
		if o.kind != "roots":
			continue
		if slime.body.fits_under(float(o.max_volume)):
			continue
		var half := 150.0
		var l := float(o.x) - half - slime.body.radius() * 0.6
		var r := float(o.x) + half + slime.body.radius() * 0.6
		if from_x <= l and to_x > l:
			_bump(Content.text("fx.cant_fit"))
			return l
		if from_x >= r and to_x < r:
			_bump(Content.text("fx.cant_fit"))
			return r
	return to_x


func _bump(msg: String) -> void:
	slime.stop()
	slime.pulse = 0.9
	Art.play_sound("bump")
	_float(msg, slime.position + Vector2(0, -slime.body.radius() * 2.4))


func _update_items(dt: float) -> void:
	var g := Rules.num("world.gravity")
	for o in objects:
		if o.kind != "item" or not o.has("vel"):
			continue
		var v: Vector2 = o.vel
		var n: Node2D = o.node
		if v == Vector2.ZERO and n.position.y >= 0.0:
			continue
		v.y += g * dt
		n.position += v * dt
		n.rotation += v.x * dt * 0.01
		if n.position.y >= 0.0:
			n.position.y = 0.0
			v = Vector2.ZERO
			n.rotation = 0.0
			Art.play_sound("plop")
		n.position.x = clampf(n.position.x, 10.0, width - 10.0)
		o.vel = v
		o.x = n.position.x


func _update_grass() -> void:
	var dist := Rules.num("grass.part_distance")
	var k := Rules.num("grass.part_strength")
	var r := slime.body.radius()
	for b in blades:
		var dx: float = float(b.x) - slime.position.x
		var lean := sin(now * 1.2 + float(b.phase)) * 0.05
		var reach := r + dist
		if absf(dx) < reach:
			lean += signf(dx if dx != 0.0 else 1.0) * (reach - absf(dx)) / reach * k * (1.0 - slime.flat * 0.6)
		b.node.rotation = lerpf(b.node.rotation, lean, 0.25)


func _update_hidden() -> void:
	var inside := false
	for o in objects:
		if o.kind == "grass" and slime.position.x > float(o.from) and slime.position.x < float(o.to):
			inside = true
	slime.in_hiding = inside and slime.flat > Rules.num("grass.hide_min_flat") and slime.body.volume() < Rules.num("grass.hide_max_volume")
	if slime.in_hiding and not _was_hidden:
		_float(Content.text("fx.hidden"), slime.position + Vector2(0, -slime.body.radius() * 2.0))
	_was_hidden = slime.in_hiding


func _update_camera(dt: float) -> void:
	var vs := get_viewport_rect().size
	var vh := Rules.num("camera.visible_height") * cam_zoom_out
	var z := vs.y / vh
	cam.zoom = Vector2(z, z)
	var vw := vs.x / z
	var keep := Rules.num("camera.slime_from_left") * vw - slime.body.radius() * 2.0
	var want_x := slime.position.x + (0.5 - Rules.num("camera.slime_from_left")) * vw + minf(cam_bias, keep)
	want_x = clampf(want_x, vw * 0.5, maxf(vw * 0.5, width - vw * 0.5))
	cam.position.x = lerpf(cam.position.x, want_x, minf(1.0, dt * Rules.num("camera.follow_speed")))
	cam.position.y = -vh * (Rules.num("camera.ground_from_top") - 0.5)
	far.position.x = cam.position.x * Rules.num("camera.far_parallax")


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if dialogue and dialogue.active:
		# advance on the touch itself, not on the release: it feels quicker
		if event is InputEventScreenTouch and event.pressed:
			dialogue.advance()
		return
	if event is InputEventScreenTouch:
		var wp := _to_world(event.position)
		if event.pressed:
			press_at(wp, event.position)
		else:
			release_at(wp)
	elif event is InputEventScreenDrag and not _press.is_empty():
		var wp := _to_world(event.position)
		var moved: bool = event.position.distance_to(_press.screen) > Rules.num("input.drag_pixels")
		if _press.on_slime:
			if moved:
				_press.drag = true
				slime.holding = false
			if _press.drag:
				aim_line.points = PackedVector2Array([slime.position + Vector2(0, -slime.body.radius()), wp])
		elif (moved and event.position.distance_to(_press.screen) > Rules.num("input.steer_pixels")) or _press.steer:
			# finger held on the world: the slime follows it
			_press.steer = true
			_press.world = wp
			slime.move_to(wp.x)
			_mark(wp.x)


func _to_world(screen: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen


func _on_slime(wp: Vector2) -> bool:
	var r := slime.body.radius()
	return wp.distance_to(slime.position + Vector2(0, -r)) < r + 24.0


func press_at(wp: Vector2, screen: Vector2 = Vector2.ZERO) -> void:
	if help.visible:
		var tw := create_tween()
		tw.tween_property(help, "modulate:a", 0.0, 0.6)
		tw.tween_callback(func(): help.visible = false)
	# decide at once what the finger means: a thing to use, the slime, or a spot.
	# A thing right next to the slime wins over the slime if the finger is closer to it.
	var o := _pick(wp, true)
	var on_slime := _on_slime(wp)
	if on_slime and not o.is_empty():
		var r := slime.body.radius()
		var ds := wp.distance_to(slime.position + Vector2(0, -r))
		var dobj := absf(wp.x - float(o.x))
		on_slime = ds < r * 0.7 or ds < dobj
	_press = {"world": wp, "screen": screen, "t": now, "on_slime": on_slime, "drag": false,
		"looked": false, "steer": false, "obj": {} if on_slime else o}
	if on_slime:
		return
	if o.is_empty():
		slime.move_to(wp.x)
		_mark(wp.x)
	else:
		slime.move_to(float(o.x), o)
		_mark_thing(o)


func release_at(wp: Vector2) -> void:
	if _press.is_empty():
		return
	var p := _press
	_press = {}
	var held := now - float(p.t)
	slime.holding = false
	aim_line.points = PackedVector2Array()
	if p.drag:
		throw_top(wp)
	elif p.on_slime:
		if held < Rules.num("input.hold_seconds"):
			spit()
	elif p.steer:
		# let go after steering: if there is something right there, use it
		var o := _pick(p.world, true)
		if not o.is_empty() and absf(float(o.x) - p.world.x) < Rules.num("input.tap_radius") * 0.6:
			slime.move_to(float(o.x), o)
			_mark_thing(o)
	# a plain tap was already handled on touch


## Feedback for "I'll use that": the thing hops once and gets a ring.
func _mark_thing(o: Dictionary) -> void:
	_mark(float(o.x))
	var n: Node2D = o.get("node")
	if n == null:
		return
	var base := n.scale
	var tw := create_tween()
	tw.tween_property(n, "scale", base * Vector2(1.12, 0.9), 0.07)
	tw.tween_property(n, "scale", base * Vector2(0.94, 1.1), 0.08)
	tw.tween_property(n, "scale", base, 0.1)


## A little ink ring where the finger asked to go: the touch was heard.
func _mark(x: float) -> void:
	if _marker == null:
		_marker = ArtSprite.make("tap_mark", false)
		if _marker == null:
			return
		_marker.z_index = 19
		add_child(_marker)
	_marker.position = Vector2(x, 0)
	_marker.modulate.a = 1.0
	_marker.scale = Vector2.ONE * 0.6
	if _marker_tw:
		_marker_tw.kill()
	_marker_tw = create_tween()
	_marker_tw.tween_property(_marker, "scale", Vector2.ONE, 0.18)
	_marker_tw.parallel().tween_property(_marker, "modulate:a", 0.0, 0.5).set_delay(0.25)


## A tap on the world (not on the slime): go to the nearest thing, or to the spot.
func tap_world(wp: Vector2) -> void:
	var o := _pick(wp, true)
	if o.is_empty():
		slime.move_to(wp.x)
	else:
		slime.move_to(float(o.x), o)


func _pick(wp: Vector2, usable_only: bool) -> Dictionary:
	var best := {}
	var bd := Rules.num("input.tap_radius")
	for o in objects:
		if usable_only and not o.kind in usable_kinds:
			continue
		if not o.has("node"):
			continue
		var n: Node2D = o.node
		var h := _obj_height(o)
		var top := n.position.y - h
		var x := float(o.x)
		var dx := absf(wp.x - x)
		var dy := 0.0 if wp.y >= top - 20.0 and wp.y <= n.position.y + 30.0 else minf(absf(wp.y - top), absf(wp.y - n.position.y))
		var d := dx + dy
		if o.kind in ["tree", "roots", "pool"]:
			d += 40.0
		if d < bd:
			bd = d
			best = o
	return best


func spit() -> void:
	var id := slime.body.release_top()
	if id == "":
		return
	var v := Vector2(slime.face * 0.45, -1.0) * Rules.num("body.spit_speed")
	_drop(id, slime.position + Vector2(slime.face * slime.body.radius() * 0.6, -slime.body.radius() * 1.6), v)
	slime.pulse = 0.8
	Art.play_sound("plop")


func throw_top(wp: Vector2) -> void:
	var id := slime.body.release_top()
	if id == "":
		return
	var from := slime.position + Vector2(0, -slime.body.radius() * 1.6)
	var dir := (wp - from)
	var dist := dir.length()
	dir = dir.normalized()
	var spd := minf(Rules.num("body.throw_speed"), 300.0 + dist * 1.4)
	_drop(id, from, dir * spd + Vector2(0, -260))
	slime.face = signf(dir.x) if dir.x != 0.0 else slime.face
	slime.pulse = 1.0
	Art.play_sound("plop")


func _drop(id: String, at: Vector2, vel: Vector2) -> void:
	var d := {"kind": "item", "id": id, "x": at.x, "vel": vel}
	d.node = _sprite(str(_item_def(id).get("art", "missing")), at, 1)
	objects.append(d)


func _look(wp: Vector2) -> void:
	var o := _pick(wp, false)
	if o.is_empty():
		for g in objects:
			if g.kind == "grass" and wp.x > float(g.from) and wp.x < float(g.to):
				_float(Content.text("look.grass"), wp)
		return
	var msg := ""
	match str(o.kind):
		"item": msg = Content.name_of(str(o.id))
		"pedestal": msg = Content.text("look.pedestal.full" if o.full else "look.pedestal.empty")
		"chest": msg = Content.text("look.chest", {"n": o.count})
		_: msg = Content.text("look." + str(o.kind))
	_float(msg, Vector2(float(o.x), o.node.position.y - _obj_height(o) - 30))


func _on_arrived(o: Dictionary) -> void:
	match str(o.kind):
		"item":
			if not objects.has(o):
				return
			if slime.body.absorb(str(o.id)):
				objects.erase(o)
				o.node.queue_free()
				slime.pulse = 1.0
				Art.play_sound(str(_item_def(o.id).get("sound", "gulp")))
			else:
				_bump(Content.text("fx.too_full"))
		"pedestal":
			if not o.full and slime.body.remove(str(o.accepts)):
				o.full = true
				_sprite(str(_item_def(o.accepts).get("art", "missing")), Vector2(float(o.x), -float(o.get("place_y", 100))), 1)
				Art.play_sound("ding")
				slime.pulse = 1.0
				_float(Content.text("fx.placed"), Vector2(float(o.x), -260))
		"chest":
			var n := 0
			while slime.body.remove(str(o.accepts)):
				n += 1
			if n > 0:
				o.count += n
				Art.play_sound("clink")
				slime.pulse = 0.8
		_:
			_arrived_extra(o)


## For scenes built on the toy: arriving at other kinds of objects.
func _arrived_extra(_o: Dictionary) -> void:
	pass


func _float(msg: String, at: Vector2) -> void:
	if msg == "":
		return
	var e := Art.entry("float_text")
	var l := Label.new()
	l.text = msg
	if font:
		l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", int(e.get("size", 34)))
	l.add_theme_color_override("font_color", Color.html(str(e.get("color", "#2a2522"))))
	l.add_theme_color_override("font_outline_color", Color.html(str(e.get("outline", "#f4efe3"))))
	l.add_theme_constant_override("outline_size", 10)
	l.z_index = 30
	add_child(l)
	l.position = at - Vector2(l.get_minimum_size().x * 0.5, 0)
	var tw := create_tween()
	tw.tween_property(l, "position:y", at.y - 70.0, 1.4)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.4).set_delay(0.6)
	tw.tween_callback(l.queue_free)


func _obj_height(o: Dictionary) -> float:
	var n: Variant = o.get("node")
	if n is ArtSprite:
		return n.size().y
	return float(o.get("height", 120.0))


## For tests and debugging.
## True when every stand has what it wants (the day's job is done).
func pedestal_full() -> bool:
	var any := false
	for o in objects:
		if o.kind == "pedestal":
			any = true
			if not o.full:
				return false
	return any


func chest_count() -> int:
	for o in objects:
		if o.kind == "chest":
			return o.count
	return 0


func items_on_ground(id: String) -> Array:
	return objects.filter(func(o): return o.kind == "item" and o.id == id)
