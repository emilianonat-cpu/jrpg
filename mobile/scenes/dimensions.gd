extends Node2D
## TEST: "dimensions you unlock". The same Meadow lives on a plane (gx, gy).
## depth 0 = the side view we have now: everything on one line, the slime goes
## only left and right. Unlocking opens the line into a plane seen from above
## (3/4, like the Heroes' overworld, or isometric): first 4 directions, like
## the Heroes walk, then 8, which the Heroes never get.
## Controls: tap a spot to go there (4 directions = an L path), or hold and
## drag anywhere for a stick that snaps to the directions you have.
## Layout in data/dimensions.json, numbers in rules.json "dimensions".

signal leave

const MODES := ["line", "four", "eight"]

var mode := "line"
var view := "tq"            # "tq" (3/4 from above) or "iso"
var depth := 0.0            # 0 = side line, 1 = full plane
var slime: Slime
var cam: Camera2D
var ground: Polygon2D
var side_ground: Sprite2D
var hills: Sprite2D
var size := Vector2(1600, 1200)
var gpos := Vector2.ZERO    # the slime on the plane
var path: Array[Vector2] = []
var things: Array = []      # {kind, g: Vector2, node, shadow, ...}
var heroes: Array = []
var _stick := {}
var _label: Label
var _buttons := {}
var now := 0.0


func R(k: String) -> float:
	return Rules.num("dimensions." + k)


func _ready() -> void:
	Music.play("music_meadow", "dimensions")
	RenderingServer.set_default_clear_color(Color.html(str(Art.entry("sky").get("color", "#f4efe3"))))
	var d := Content.dict("dimensions")
	size = Vector2(float(d.size[0]), float(d.size[1]))
	gpos = Vector2(float(d.start[0]), float(d.start[1]))
	mode = Rules.text("dimensions.start_mode", "line")
	depth = 0.0 if mode == "line" else 1.0
	hills = ArtSprite.make("hills", false, true)
	hills.centered = false
	hills.scale = Vector2(1.6, 1.6)
	hills.z_index = -10
	add_child(hills)
	side_ground = Sprite2D.new()
	side_ground.texture = Art.texture("ground")
	side_ground.centered = false
	side_ground.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	side_ground.region_enabled = true
	side_ground.region_rect = Rect2(0, 0, 6000, 2000)
	side_ground.position = Vector2(-2000, 0)
	side_ground.z_index = -9
	add_child(side_ground)
	ground = Polygon2D.new()
	ground.texture = Art.texture("ground")
	ground.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	ground.uv = PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	ground.z_index = -8
	add_child(ground)
	var edge := Line2D.new()
	edge.width = 4
	edge.default_color = Color.html("#2a2522")
	edge.closed = true
	edge.z_index = -7
	edge.name = "Edge"
	add_child(edge)
	for o in d.objects:
		_build(o)
	slime = Slime.new()
	add_child(slime)
	var defs := Content.dict("items")
	slime.body.setup(defs.get("items", {}), defs.get("recipes", []))
	slime.body.combined.connect(func(_r, _res): Art.play_sound("ding"); slime.pulse = 1.2)
	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	_build_ui()
	_project_all()
	slime.position = proj(gpos)
	cam.position = slime.position + Vector2(0, -150)


func _sprite_at(art: String, scale_k: float) -> ArtSprite:
	var s := ArtSprite.make(art)
	s.extra_scale = scale_k
	s.scale *= scale_k
	add_child(s)
	return s


func _build(o: Dictionary) -> void:
	var k := str(o.kind)
	var sc := R("sprite_scale")
	if k == "tuft":
		var rnd := RandomNumberGenerator.new()
		rnd.seed = 7
		for i in int(o.count):
			var t := {"kind": "tuft", "g": Vector2(rnd.randf() * size.x, rnd.randf() * size.y)}
			t.node = _sprite_at("tuft", 1.0)
			things.append(t)
		return
	var t := {"kind": k, "g": Vector2(float(o.get("gx", 0)), float(o.get("gy", 0)))}
	match k:
		"pool":
			t.node = _sprite_at("pool", 1.0)
			t.node.offset = Vector2.ZERO
			t.flat = true
		"prop":
			t.node = _sprite_at(str(o.art), sc)
		"item":
			t.id = str(o.id)
			t.node = _sprite_at(str(Content.dict("items").get("items", {}).get(o.id, {}).get("art", "missing")), 1.0)
		"hero":
			t.node = _sprite_at(str(o.who) + "_walk", R("hero_scale"))
			t.who = str(o.who)
			t.loop = []
			for p in o.loop:
				t.loop.append(Vector2(float(p[0]), float(p[1])))
			t.g = t.loop[0]
			t.next = 1
			heroes.append(t)
	if not t.get("flat", false) and k != "tuft":
		t.shadow = _sprite_at("shadow", 1.0)
		t.shadow.offset = Vector2.ZERO
	things.append(t)


# ---------------------------------------------------------------- projection

## Plane -> screen. At depth 0 the plane is a line (the side view we have now).
func proj(g: Vector2) -> Vector2:
	var full: Vector2
	if view == "iso":
		full = Vector2((g.x - g.y) * R("iso_x"), (g.x + g.y) * R("iso_y") - size.x * R("iso_y"))
	else:
		full = Vector2(g.x, (g.y - size.y * 0.5) * R("tilt"))
	return Vector2(g.x, 0.0).lerp(full, depth)


## Screen -> plane (where the finger is on the ground). At depth ~0, only x.
func unproj(s: Vector2) -> Vector2:
	if depth < 0.05:
		return Vector2(clampf(s.x, 0, size.x), gpos.y)
	# proj is affine in g: s = A g + b; solve
	var o := proj(Vector2.ZERO)
	var ax := proj(Vector2(1, 0)) - o
	var ay := proj(Vector2(0, 1)) - o
	var m := Transform2D(ax, ay, o)
	var g := m.affine_inverse() * s
	return Vector2(clampf(g.x, 0, size.x), clampf(g.y, 0, size.y))


func _project_all() -> void:
	ground.polygon = PackedVector2Array([proj(Vector2.ZERO), proj(Vector2(size.x, 0)), proj(size), proj(Vector2(0, size.y))])
	ground.modulate.a = depth
	get_node("Edge").points = ground.polygon
	get_node("Edge").modulate.a = depth
	side_ground.modulate.a = 1.0 - depth
	hills.modulate.a = 1.0 - depth
	hills.position = Vector2(-300 + cam_x() * 0.6 if cam else -300, -620)
	for t in things:
		var p := proj(t.g)
		var n: Node2D = t.node
		n.position = p
		n.z_index = 1000 + int(p.y) if depth > 0.01 else 0
		if t.get("flat", false):
			n.scale = Vector2(1.0, 0.35 + depth * 2.2)
			n.z_index = -6
		if t.kind == "tuft":
			n.visible = depth > 0.02
			n.modulate.a = depth
		if t.has("shadow"):
			t.shadow.position = p
			t.shadow.z_index = -5
			t.shadow.scale = Vector2(n.scale.x * 1.2 if t.kind == "prop" else 0.6, 1.0) * maxf(0.2, depth)
	slime.z_index = 1001 + int(slime.position.y) if depth > 0.01 else 2


func cam_x() -> float:
	return cam.position.x


# ---------------------------------------------------------------- loop

func _process(dt: float) -> void:
	now += dt
	_move(dt)
	_heroes(dt)
	var want := proj(gpos)
	slime.position = want
	slime.target_x = slime.position.x
	slime.tick(dt, func(_a, b): return b)
	_project_all()
	var vs := get_viewport_rect().size
	var z := vs.y / R("visible_height")
	cam.zoom = Vector2(z, z)
	cam.position = cam.position.lerp(want + Vector2(0, -120.0 * (1.0 - depth)), minf(1.0, dt * R("follow_speed")))
	_swallow()


func _dirs() -> Array:
	match mode:
		"line": return [Vector2.LEFT, Vector2.RIGHT]
		"four": return [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
	return [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN,
		Vector2(1, 1).normalized(), Vector2(1, -1).normalized(), Vector2(-1, 1).normalized(), Vector2(-1, -1).normalized()]


func _snap(v: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var bd := -2.0
	for d in _dirs():
		var dd := v.normalized().dot(d)
		if dd > bd:
			bd = dd
			best = d
	return best


func _move(dt: float) -> void:
	var sp := slime.body.speed() * dt
	if not _stick.is_empty() and _stick.get("on", false):
		var v: Vector2 = _stick.vec
		if v.length() > R("stick_deadzone"):
			var dir := _snap(_screen_to_plane_dir(v))
			gpos = (gpos + dir * sp).clamp(Vector2.ZERO, size)
			slime.face = signf(dir.x) if dir.x != 0.0 else slime.face
		return
	while not path.is_empty() and sp > 0.0:
		var to: Vector2 = path[0]
		var dv := to - gpos
		if dv.length() <= sp:
			gpos = to
			sp -= dv.length()
			path.pop_front()
		else:
			gpos += dv.normalized() * sp
			if dv.x != 0.0:
				slime.face = signf(dv.x)
			sp = 0.0


## A drag on screen -> a direction on the plane.
func _screen_to_plane_dir(v: Vector2) -> Vector2:
	if depth < 0.05:
		return Vector2(signf(v.x), 0)
	var o := proj(Vector2.ZERO)
	var m := Transform2D(proj(Vector2(1, 0)) - o, proj(Vector2(0, 1)) - o, Vector2.ZERO)
	return m.affine_inverse() * v


## Path to a spot with the directions you have: straight (8), L-shaped (4), x only (line).
func go_to(g: Vector2) -> void:
	path.clear()
	match mode:
		"line":
			path.append(Vector2(g.x, gpos.y))
		"four":
			path.append(Vector2(g.x, gpos.y))
			path.append(g)
		_:
			var d := g - gpos
			var diag := minf(absf(d.x), absf(d.y))
			path.append(gpos + Vector2(signf(d.x), signf(d.y)) * diag)
			path.append(g)


func _heroes(dt: float) -> void:
	for h in heroes:
		var to: Vector2 = h.loop[h.next]
		var dv: Vector2 = to - h.g
		var st := R("hero_speed") * dt
		if dv.length() <= st:
			h.g = to
			h.next = (h.next + 1) % h.loop.size()
		else:
			h.g += dv.normalized() * st
			if absf(dv.x) > 0.5:
				h.node.flip_h = dv.x > 0.0


func _swallow() -> void:
	for t in things.duplicate():
		if t.kind != "item":
			continue
		if t.g.distance_to(gpos) < R("reach") + slime.body.radius() * 0.5 and (depth > 0.05 or absf(t.g.x - gpos.x) < R("reach")):
			if slime.body.absorb(t.id):
				things.erase(t)
				t.node.queue_free()
				t.shadow.queue_free()
				slime.pulse = 1.0
				Art.play_sound("gulp")


# ---------------------------------------------------------------- unlocking

func set_mode(m: String) -> void:
	if m == mode:
		return
	var was_line := mode == "line"
	mode = m
	path.clear()
	var want := 0.0 if m == "line" else 1.0
	if was_line != (m == "line"):
		Art.play_sound("fanfare_small" if want > 0.5 else "plop")
		var tw := create_tween()
		tw.tween_property(self, "depth", want, R("unlock_seconds")).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		Art.play_sound("ding")
	_refresh_ui()


func set_view(v: String) -> void:
	view = v
	_refresh_ui()


# ---------------------------------------------------------------- input / ui

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_stick = {"start": event.position, "vec": Vector2.ZERO, "on": false, "t": now}
		elif not _stick.is_empty():
			if not _stick.on:
				go_to(unproj(get_canvas_transform().affine_inverse() * event.position))
			_stick = {}
	elif event is InputEventScreenDrag and not _stick.is_empty():
		_stick.vec = event.position - _stick.start
		if _stick.vec.length() > R("stick_deadzone"):
			_stick.on = true
			path.clear()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var f := Art.font("main")
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_label.offset_top = 24
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f:
		_label.add_theme_font_override("font", f)
	_label.add_theme_font_size_override("font_size", 30)
	_label.add_theme_color_override("font_color", Color.html("#2a2522"))
	layer.add_child(_label)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_top = -130
	row.offset_bottom = -24
	row.offset_left = 16
	row.offset_right = -16
	row.add_theme_constant_override("separation", 10)
	layer.add_child(row)
	for key in ["line", "four", "eight", "view", "back"]:
		var b := Button.new()
		b.text = Content.text("dim.btn." + key)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 28)
		b.focus_mode = Control.FOCUS_NONE
		match key:
			"view": b.pressed.connect(func(): set_view("iso" if view == "tq" else "tq"))
			"back": b.pressed.connect(func(): leave.emit())
			_: b.pressed.connect(set_mode.bind(key))
		row.add_child(b)
		_buttons[key] = b
	_refresh_ui()


func _refresh_ui() -> void:
	if _label == null:
		return
	_label.text = Content.text("dim.mode." + mode) + "\n" + Content.text("dim.view." + view)
	for k in ["line", "four", "eight"]:
		_buttons[k].modulate = Color(1, 1, 1, 1.0 if k == mode else 0.55)
