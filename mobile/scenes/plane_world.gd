extends Node2D
## The Meadow on a plane (decided 7 Dec 2026: "dimensions you unlock", 3/4 view).
## Every thing has a place on the ground (gx, gy). depth 0 = the side view of
## day 1 (one line, left/right only); depth 1 = the plane seen from above in
## 3/4. mode: "line" (2 directions), "four", "eight".
##
## Gestures, same as on the line:
##   tap a thing            -> go there (4 directions: an L path) and use it
##   tap the ground         -> go there
##   hold and drag anywhere -> a stick that snaps to the directions you have
##   tap the slime          -> spit the top thing     hold it -> flatten
##   drag from the slime    -> throw the top thing there
##
## Layout: data/<layout_id>.json. Numbers: rules.json "plane" (and "body", "input").
## Scenes built on it override _arrive(thing) and add their story.

signal arrived(t: Dictionary)
signal landed(t: Dictionary)   # a spat or thrown thing touched the ground

var layout_id := "dimensions"
var layout: Dictionary = {}
var mode := "line"
var depth := 0.0
var size := Vector2(1600, 1200)
var gpos := Vector2.ZERO
var path: Array[Vector2] = []
var goal: Dictionary = {}          # the thing we are going to use
var things: Array = []             # {kind, g, node, shadow?, ...}
var slime: Slime
var cam: Camera2D
var dialogue: Dialogue
var layer: CanvasLayer
var now := 0.0
var cam_bias := Vector2.ZERO
var cam_zoom_out := 1.0
var busy := false                  # story moments: no input

var _ground: Polygon2D
var _edge: Line2D
var _ground_corners: Array = []
var _side_ground: Sprite2D
var _hills: Sprite2D
var _press: Dictionary = {}
var _aim: Line2D
var _marker: ArtSprite
var _marker_tw: Tween


func P(k: String, default := 0.0) -> float:
	return Rules.num("plane." + k, default)


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.html(str(Art.entry("sky").get("color", "#f4efe3"))))
	layout = Content.dict(layout_id)
	size = Vector2(float(layout.size[0]), float(layout.size[1]))
	gpos = Vector2(float(layout.start[0]), float(layout.start[1]))
	mode = str(layout.get("mode", mode))
	depth = 0.0 if mode == "line" else 1.0
	_hills = ArtSprite.make("hills", false, true)
	_hills.centered = false
	_hills.z_index = -10
	_hills.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_hills.region_enabled = true
	_hills.region_rect = Rect2(0, 0, _hills.texture.get_width() * 8, _hills.texture.get_height())
	add_child(_hills)
	var side_id := "ground_side" if Art.has("ground_side") else "ground"
	var sk := float(Art.entry(side_id).get("scale", 1.0))
	_side_ground = Sprite2D.new()
	_side_ground.texture = Art.texture(side_id)
	_side_ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_side_ground.centered = false
	_side_ground.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_side_ground.region_enabled = true
	_side_ground.region_rect = Rect2(0, 0, 8000 / sk, 2400 / sk)
	_side_ground.scale = Vector2(sk, sk)
	_side_ground.position = Vector2(-2500, -2.0 * sk)
	_side_ground.z_index = -9
	add_child(_side_ground)
	var gk := float(Art.entry("ground").get("scale", 1.0))
	_ground = Polygon2D.new()
	_ground.texture = Art.texture("ground")
	_ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	# the grass goes on past the edges of the walkable plane (margin), so the view never shows the void
	var mg := P("ground_margin", 900.0)
	_ground_corners = [Vector2(-mg, -mg), Vector2(size.x + mg, -mg), size + Vector2(mg, mg), Vector2(-mg, size.y + mg)]
	_ground.uv = PackedVector2Array(_ground_corners.map(func(v): return (v + Vector2(mg, mg)) / gk))
	_ground.z_index = -8
	add_child(_ground)
	_edge = Line2D.new()
	_edge.width = 4
	_edge.default_color = Color.html("#2a2522")
	_edge.closed = true
	_edge.z_index = -7
	add_child(_edge)
	dialogue = Dialogue.new()
	add_child(dialogue)
	dialogue.setup(self)
	dialogue.view_rect = view_rect
	for o in layout.get("objects", []):
		_build(o)
	slime = Slime.new()
	add_child(slime)
	var defs := Content.dict("items")
	slime.body.setup(defs.get("items", {}), defs.get("recipes", []))
	slime.body.combined.connect(func(_r, _res): Art.play_sound("ding"); slime.pulse = 1.2)
	dialogue.speakers["slime"] = slime
	_aim = Line2D.new()
	_aim.width = 6
	_aim.default_color = Color(0.16, 0.14, 0.13, 0.5)
	_aim.z_index = 4000
	add_child(_aim)
	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	layer = CanvasLayer.new()
	add_child(layer)
	_project_all()
	slime.position = proj(gpos)
	cam.position = slime.position + Vector2(0, -150)


# ---------------------------------------------------------------- building

func _sprite_at(art: String, k := 1.0) -> ArtSprite:
	var s := ArtSprite.make(art)
	s.extra_scale = k
	s.scale *= k
	add_child(s)
	return s


func _g(o: Dictionary) -> Vector2:
	return Vector2(float(o.get("gx", 0)), float(o.get("gy", 0)))


func _build(o: Dictionary) -> void:
	var k := str(o.kind)
	var sc := float(o.get("scale", 1.0))
	if k == "tuft":
		# little plants scattered on the ground; they sway in the wind
		var rnd := RandomNumberGenerator.new()
		rnd.seed = int(o.get("seed", 7))
		var arts: Array = o.get("arts", ["tuft"])
		var keep_out: Array = []   # not on top of the pond or of things you use
		for other in layout.get("objects", []):
			if other.has("gx") and str(other.kind) in ["pool", "pedestal", "board", "pay", "npc", "exit", "item"]:
				keep_out.append([_g(other), P("pool_clear", 240.0) if other.kind == "pool" else P("thing_clear", 70.0)])
		for i in int(o.count):
			var where := Vector2(rnd.randf() * size.x, rnd.randf() * size.y)
			var a := str(arts[rnd.randi() % arts.size()])
			if keep_out.any(func(k): return where.distance_to(k[0]) < k[1]):
				continue
			if not Art.has(a):
				a = "tuft"
			things.append({"kind": "tuft", "g": where, "node": _sprite_at(a), "phase": rnd.randf() * TAU})
		return
	if k == "animal":
		var rnd := RandomNumberGenerator.new()
		rnd.seed = int(o.get("seed", 1))
		for i in int(o.get("count", 1)):
			var a := {"kind": "animal", "art": str(o.art), "g": _g(o) + Vector2(rnd.randf_range(-120, 120), rnd.randf_range(-80, 80)),
				"home": _g(o), "range": float(o.get("range", 260)), "speed": float(o.get("speed", 60)),
				"to": _g(o), "wait": rnd.randf() * 2.0, "skittish": bool(o.get("skittish", false)), "phase": rnd.randf() * TAU}
			a.node = _sprite_at(str(o.art))
			a.shadow = _sprite_at("shadow")
			a.shadow.offset = Vector2.ZERO
			things.append(a)
		return
	if k == "grass":
		# tall grass: a patch of blades; the slime hides in it when flat and small
		var t := {"kind": "grass", "g": _g(o), "rect": Rect2(_g(o), Vector2(float(o.w), float(o.h))), "blades": []}
		var rnd := RandomNumberGenerator.new()
		rnd.seed = int(o.get("seed", 3))
		var n := int(t.rect.size.x * t.rect.size.y / P("grass_area_per_blade", 900.0))
		for i in n:
			var b := {"kind": "blade", "g": t.rect.position + Vector2(rnd.randf() * t.rect.size.x, rnd.randf() * t.rect.size.y), "phase": rnd.randf() * TAU}
			var bid := "grass_blade_%d" % (i % 4)
			if not Art.has(bid):
				bid = "grass_blade" if i % 3 else "grass_blade_light"
			b.node = _sprite_at(bid, P("blade_scale", 1.0))
			b.node.flip_h = i % 2 == 0
			things.append(b)
		things.append(t)
		return
	var t := o.duplicate()
	t.g = _g(o)
	match k:
		"pool":
			t.node = _sprite_at("pool")
			t.node.offset = Vector2.ZERO
			t.node.material = _water_material()
			t.base_scale = t.node.scale
			t.flat = true
		"item":
			t.node = _sprite_at(_item_art(str(o.id)))
		"pedestal":
			t.node = _sprite_at(str(o.get("art", "pedestal")), sc)
			t.full = false
		"npc":
			if o.get("slime", false):
				var s := Slime.new()
				s.still = bool(o.get("still", false))
				add_child(s)
				s.body.setup({}, [])
				t.node = s
				t.height = 100.0
			else:
				t.node = _sprite_at(str(o.art), sc)
			if not dialogue.speakers.has(o.id):
				dialogue.speakers[o.id] = t.node
				dialogue.heights[o.id] = _height(t) + 10.0
		"board":
			t.node = _sprite_at(str(o.get("art", "board")), sc)
			dialogue.speakers["board"] = t.node
			dialogue.heights["board"] = _height(t) + 10.0
		_:
			t.node = _sprite_at(str(o.get("art", "missing")), sc)
	if not t.get("flat", false):
		t.shadow = _sprite_at("shadow")
		t.shadow.offset = Vector2.ZERO
	things.append(t)


func _item_art(id: String) -> String:
	return str(Content.dict("items").get("items", {}).get(id, {}).get("art", "missing"))


func _height(t: Dictionary) -> float:
	var n: Variant = t.get("node")
	if n is ArtSprite:
		return n.size().y
	return float(t.get("height", 120.0))


# ---------------------------------------------------------------- projection

## Plane -> screen. At depth 0 the plane is a line (the side view).
func proj(g: Vector2) -> Vector2:
	var full := Vector2(g.x, (g.y - size.y * 0.5) * P("tilt", 0.55))
	return Vector2(g.x, 0.0).lerp(full, depth)


## Screen -> plane. At depth ~0, only x counts.
func unproj(s: Vector2) -> Vector2:
	if depth < 0.05:
		return Vector2(clampf(s.x, 0, size.x), gpos.y)
	var o := proj(Vector2.ZERO)
	var m := Transform2D(proj(Vector2(1, 0)) - o, proj(Vector2(0, 1)) - o, o)
	var g := m.affine_inverse() * s
	return Vector2(clampf(g.x, 0, size.x), clampf(g.y, 0, size.y))


func _zfor(y: float) -> int:
	return 1000 + int(y) if depth > 0.01 else 0


func _project_all() -> void:
	# on the line the plane is flat (no area): nothing to draw, and nothing to triangulate
	_ground.visible = depth > 0.01
	if _ground.visible:
		_ground.polygon = PackedVector2Array(_ground_corners.map(func(v): return proj(v)))
	_ground.modulate.a = depth
	_edge.points = PackedVector2Array([proj(Vector2.ZERO), proj(Vector2(size.x, 0)), proj(size), proj(Vector2(0, size.y))])
	_edge.modulate.a = depth * P("edge_alpha", 0.0)
	_side_ground.modulate.a = 1.0 - depth
	_hills.modulate.a = 1.0 - depth
	if _hills.texture:
		var hs := _hills.scale.y
		_hills.position = Vector2((cam.position.x if cam else 0.0) * 0.6 - 1500.0, -_hills.texture.get_height() * hs + 6.0)
	for t in things:
		if not t.has("node"):
			continue
		var p := proj(t.g)
		var n: Node2D = t.node
		n.position = p
		n.z_index = _zfor(p.y)
		match str(t.kind):
			"pool":
				var bs: Vector2 = t.get("base_scale", Vector2.ONE)
				n.scale = bs * Vector2(1.0, lerpf(P("pool_side_squash", 0.3), 1.0, depth))
				n.z_index = -6
			"tuft":
				n.visible = depth > 0.02
				n.modulate.a = depth
			"prop", "animal":
				# in the side view, things far from the slime's row are the backdrop
				var far := clampf(absf(t.g.y - gpos.y) / P("backdrop_rows", 500.0), 0.0, 1.0) * (1.0 - depth)
				if far > 0.3:
					n.z_index = -9
				n.modulate = Color.WHITE.lerp(Color.html(str(Rules.get_value("plane.backdrop_tint", "#a9c4b8"))), far)
			"blade":
				# in the side view the blades stand in front of the slime (it hides in them)
				n.z_index = _zfor(p.y) if depth > 0.01 else 3
		_sway(t, n)
		if t.has("shadow"):
			t.shadow.position = p
			t.shadow.z_index = -5
			t.shadow.scale = Vector2(0.7, 1.0) * maxf(0.15, depth)
			t.shadow.visible = depth > 0.05
	slime.z_index = _zfor(slime.position.y) + 1 if depth > 0.01 else 2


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
	if slime.visible and not slime.holding:
		_move(dt)
	slime.position = proj(gpos)
	slime.target_x = slime.position.x
	slime.tick(dt, func(_a, b): return b)
	for t in things:
		if t.get("node") is Slime:   # pool mates, Gig: they breathe too
			var n: Slime = t.node
			n.target_x = n.position.x
			n.tick(dt, func(_a, b): return b)
	_update_items(dt)
	_update_animals(dt)
	_update_hidden()
	_project_all()
	_update_camera(dt)


func _update_camera(dt: float) -> void:
	var vs := get_viewport_rect().size
	var vh := P("visible_height", 1100.0) * lerpf(P("side_visible_factor", 0.72), 1.0, depth) * cam_zoom_out
	var z := vs.y / vh
	cam.zoom = Vector2(z, z)
	var want := slime.position + Vector2(0, lerpf(-P("side_lift", 200.0), -P("plane_lift", 80.0), depth)) + cam_bias
	cam.position = cam.position.lerp(want, minf(1.0, dt * P("follow_speed", 6.0)))


func view_rect() -> Rect2:
	var vs := get_viewport_rect().size
	var z := cam.zoom.x if cam else 1.0
	var sz := vs / z
	var c := cam.position if cam else Vector2.ZERO
	return Rect2(c - sz * 0.5, sz)


func dirs() -> Array:
	match mode:
		"line": return [Vector2.LEFT, Vector2.RIGHT]
		"four": return [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
	return [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN,
		Vector2(1, 1).normalized(), Vector2(1, -1).normalized(), Vector2(-1, 1).normalized(), Vector2(-1, -1).normalized()]


func _snap(v: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var bd := -2.0
	for d in dirs():
		var dd := v.normalized().dot(d)
		if dd > bd:
			bd = dd
			best = d
	return best


func _move(dt: float) -> void:
	var sp := slime.body.speed() * dt
	if not _press.is_empty() and _press.get("steer", false):
		var v: Vector2 = _press.vec
		if v.length() > Rules.num("input.drag_pixels"):
			var d := _snap(screen_dir_to_plane(v))
			gpos = (gpos + d * sp).clamp(Vector2.ZERO, size)
			if d.x != 0.0:
				slime.face = signf(d.x)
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
			if absf(dv.x) > 0.1:
				slime.face = signf(dv.x)
			sp = 0.0
	if path.is_empty() and not goal.is_empty():
		var t := goal
		goal = {}
		if things.has(t):
			_arrive(t)
			arrived.emit(t)


func screen_dir_to_plane(v: Vector2) -> Vector2:
	if depth < 0.05:
		return Vector2(signf(v.x), 0)
	var o := proj(Vector2.ZERO)
	var m := Transform2D(proj(Vector2(1, 0)) - o, proj(Vector2(0, 1)) - o, Vector2.ZERO)
	return m.affine_inverse() * v


## Path to a spot with the directions you have: x only (line), an L (4), straight-ish (8).
func go_to(g: Vector2, thing: Dictionary = {}) -> void:
	path.clear()
	goal = thing
	g = g.clamp(Vector2.ZERO, size)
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


## Where to stand to use a thing: on items, in front of everything else.
func stand_for(t: Dictionary) -> Vector2:
	if t.kind == "item":
		return t.g
	if mode == "line":
		return Vector2(t.g.x, gpos.y)
	return t.g + Vector2(0, P("stand_front", 50.0))


func use(t: Dictionary) -> void:
	go_to(stand_for(t), t)
	_mark_thing(t)


## Override: what happens on arrival at a thing.
func _arrive(t: Dictionary) -> void:
	match str(t.kind):
		"item":
			if slime.body.absorb(str(t.id)):
				remove_thing(t)
				slime.pulse = 1.0
				Art.play_sound(str(Content.dict("items").items.get(t.id, {}).get("sound", "gulp")))
			else:
				floater(Content.text("fx.too_full"), slime.position + Vector2(0, -slime.radius() * 2.4))
				Art.play_sound("bump")
		"pedestal":
			if not t.full and slime.body.remove(str(t.accepts)):
				t.full = true
				var on := _sprite_at(_item_art(str(t.accepts)))
				things.append({"kind": "placed", "g": t.g + Vector2(0, 1), "node": on, "lift": float(t.get("place_y", 100))})
				Art.play_sound("ding")
				slime.pulse = 1.0
				floater(Content.text("fx.placed"), proj(t.g) + Vector2(0, -260))


func remove_thing(t: Dictionary) -> void:
	things.erase(t)
	if t.has("node") and is_instance_valid(t.node):
		t.node.queue_free()
	if t.has("shadow") and is_instance_valid(t.shadow):
		t.shadow.queue_free()


func jobs_done() -> bool:
	var any := false
	for t in things:
		if t.kind == "pedestal":
			any = true
			if not t.full:
				return false
	return any


func find(kind: String, id := "") -> Dictionary:
	for t in things:
		if t.kind == kind and (id == "" or str(t.get("id", "")) == id):
			return t
	return {}


# ---------------------------------------------------------------- items flying

## Spit / throw / drop: the thing flies from the slime to a spot on the ground.
func drop_item(id: String, to: Vector2, secs := 0.45) -> Dictionary:
	var t := {"kind": "item", "id": id, "g": to.clamp(Vector2.ZERO, size), "node": _sprite_at(_item_art(id)), "fly": 0.0, "fly_secs": secs, "from": gpos}
	t.shadow = _sprite_at("shadow")
	t.shadow.offset = Vector2.ZERO
	t.g = t.from
	t.to = to.clamp(Vector2.ZERO, size)
	things.append(t)
	return t


func _update_items(dt: float) -> void:
	for t in things:
		if t.has("fly"):
			t.fly += dt
			var k := minf(1.0, t.fly / t.fly_secs)
			t.g = t.from.lerp(t.to, k)
			t.node.offset.y = -t.node.texture.get_height() * 0.5 - sin(k * PI) * P("throw_arc", 140.0) / maxf(0.01, t.node.scale.y)
			if k >= 1.0:
				t.erase("fly")
				t.node.offset.y = -t.node.texture.get_height() * 0.5
				Art.play_sound("plop")
				landed.emit(t)
		elif t.kind == "placed":
			t.node.offset.y = -t.node.texture.get_height() * 0.5 - t.lift / maxf(0.01, t.node.scale.y)


func spit() -> void:
	var id := slime.body.release_top()
	if id == "":
		return
	Art.play_sound("plop")
	slime.pulse = 0.8
	var fwd := Vector2(slime.face, 0) * P("spit_distance", 120.0)
	drop_item(id, gpos + fwd)


func throw_top(to: Vector2) -> void:
	var id := slime.body.release_top()
	if id == "":
		return
	Art.play_sound("plop")
	slime.pulse = 0.8
	var d := to - gpos
	if d.length() > P("throw_distance", 520.0):
		d = d.normalized() * P("throw_distance", 520.0)
	drop_item(id, gpos + d, 0.55)


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if dialogue.active:
		if event is InputEventScreenTouch and event.pressed:
			dialogue.advance()
		return
	if busy or not slime.visible:
		return
	if event is InputEventScreenTouch:
		var wp := _to_world(event.position)
		if event.pressed:
			press_at(wp, event.position)
		else:
			release_at(wp, event.position)
	elif event is InputEventScreenDrag and not _press.is_empty():
		_press.vec = event.position - _press.screen
		var moved: bool = _press.vec.length() > Rules.num("input.drag_pixels")
		if _press.on_slime:
			if moved:
				_press.drag = true
				slime.holding = false
			if _press.drag:
				_aim.points = PackedVector2Array([slime.position + Vector2(0, -slime.radius()), _to_world(event.position)])
		elif moved and _press.vec.length() > Rules.num("input.steer_pixels"):
			if not _press.steer:
				_press.steer = true
				path.clear()
				goal = {}


func _to_world(screen: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen


func on_slime(wp: Vector2) -> bool:
	var r := slime.radius()
	return wp.distance_to(slime.position + Vector2(0, -r)) < r + 24.0


## The thing under the finger, judged on screen (its picture, with some margin).
func pick(wp: Vector2) -> Dictionary:
	var best := {}
	var bd := Rules.num("input.tap_radius") / maxf(0.2, cam.zoom.x) * 0.5
	for t in things:
		if not t.kind in usable_kinds() or not t.has("node") or t.has("fly"):
			continue
		var n: Node2D = t.node
		var h := _height(t)
		var w := 60.0
		if n is ArtSprite:
			w = n.size().x * 0.6
		var r := Rect2(n.position.x - w * 0.5, n.position.y - h, w, h)
		var d := 0.0 if r.has_point(wp) else r.grow(0.0).get_center().distance_to(wp) - minf(w, h) * 0.5
		d = maxf(0.0, d)
		if t.kind == "item":
			d -= 10.0   # small things get a little help
		if d < bd:
			bd = d
			best = t
	return best


func usable_kinds() -> Array:
	return ["item", "pedestal", "npc", "board", "pay", "exit", "pool"]


func press_at(wp: Vector2, screen := Vector2.ZERO) -> void:
	var t := pick(wp)
	var os := on_slime(wp)
	if os and not t.is_empty():
		var ds := wp.distance_to(slime.position + Vector2(0, -slime.radius()))
		os = ds < slime.radius() * 0.7 or ds < wp.distance_to(t.node.position)
	_press = {"world": wp, "screen": screen, "t": now, "on_slime": os, "drag": false, "steer": false, "vec": Vector2.ZERO}
	if os:
		return
	if t.is_empty():
		var g := unproj(wp)
		go_to(g)
		mark(g)
	else:
		use(t)


func release_at(wp: Vector2, _screen := Vector2.ZERO) -> void:
	if _press.is_empty():
		return
	var p := _press
	_press = {}
	var held := now - float(p.t)
	slime.holding = false
	_aim.points = PackedVector2Array()
	if p.drag:
		throw_top(unproj(wp))
	elif p.on_slime and held < Rules.num("input.hold_seconds"):
		spit()


## For tests and scripts: a tap at a plane point (or on a thing there).
func tap_plane(g: Vector2) -> void:
	var wp := proj(g) + Vector2(0, -5)
	press_at(wp)
	release_at(wp)


func mark(g: Vector2) -> void:
	if _marker == null:
		_marker = ArtSprite.make("tap_mark", false)
		add_child(_marker)
	_marker.position = proj(g)
	_marker.z_index = 999
	_marker.modulate.a = 1.0
	_marker.scale = Vector2(0.6, 0.6 * lerpf(1.0, 1.4, depth))
	if _marker_tw:
		_marker_tw.kill()
	_marker_tw = create_tween()
	_marker_tw.tween_property(_marker, "scale:x", 1.0, 0.18)
	_marker_tw.parallel().tween_property(_marker, "modulate:a", 0.0, 0.5).set_delay(0.25)


func _mark_thing(t: Dictionary) -> void:
	mark(t.g)
	var n: Node2D = t.get("node")
	if n == null or n.has_meta("hop"):
		return
	n.set_meta("hop", true)
	var base := n.scale
	var tw := create_tween()
	tw.tween_property(n, "scale", base * Vector2(1.12, 0.9), 0.07)
	tw.tween_property(n, "scale", base * Vector2(0.94, 1.1), 0.08)
	tw.tween_property(n, "scale", base, 0.1)
	tw.tween_callback(func(): n.remove_meta("hop"))


func floater(msg: String, at: Vector2) -> void:
	if msg == "":
		return
	var e := Art.entry("float_text")
	var l := Label.new()
	l.text = msg
	var f := Art.font("main")
	if f:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", int(e.get("size", 34)))
	l.add_theme_color_override("font_color", Color.html(str(e.get("color", "#2a2522"))))
	l.add_theme_color_override("font_outline_color", Color.html(str(e.get("outline", "#f4efe3"))))
	l.add_theme_constant_override("outline_size", 10)
	l.z_index = 4050
	add_child(l)
	l.position = at - Vector2(l.get_minimum_size().x * 0.5, 0)
	var tw := create_tween()
	tw.tween_property(l, "position:y", at.y - 70.0, 1.4)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.4).set_delay(0.6)
	tw.tween_callback(l.queue_free)


# ---------------------------------------------------------------- unlocking

## Open (or close) the plane: the line becomes ground seen from above.
func set_mode(m: String, secs := -1.0) -> void:
	if m == mode:
		return
	var was_line := mode == "line"
	mode = m
	path.clear()
	if was_line != (m == "line"):
		var tw := create_tween()
		tw.tween_property(self, "depth", 0.0 if m == "line" else 1.0, P("unlock_seconds", 1.6) if secs < 0.0 else secs).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await tw.finished


## Is the slime hidden in tall grass? (flat, small enough, inside a patch)
func in_grass() -> bool:
	for t in things:
		if t.kind == "grass":
			var r: Rect2 = t.rect
			if mode == "line":
				if gpos.x >= r.position.x and gpos.x <= r.end.x:
					return true
			elif r.has_point(gpos):
				return true
	return false


func hidden_now() -> bool:
	return slime.flat > Rules.num("grass.hide_min_flat") and slime.body.volume() < Rules.num("grass.hide_max_volume") and in_grass()


func _update_hidden() -> void:
	var was := slime.in_hiding
	slime.in_hiding = hidden_now()
	if slime.in_hiding and not was:
		floater(Content.text("fx.hidden"), slime.position + Vector2(0, -slime.radius() * 2.0))


# ---------------------------------------------------------------- life

## Wind: plants and trees lean a little, in waves; tall grass parts around the slime.
func _sway(t: Dictionary, n: Node2D) -> void:
	var kind := str(t.kind)
	var amp := 0.0
	match kind:
		"blade": amp = P("sway_grass", 0.12)
		"tuft": amp = P("sway_tuft", 0.07)
		"prop": amp = P("sway_tree", 0.025) if str(t.get("art", "")).begins_with("tree") else 0.0
		_: return
	if amp == 0.0:
		return
	var g: Vector2 = t.g
	var wind := sin(now * P("wind_speed", 1.7) + g.x * 0.011 + g.y * 0.006 + float(t.get("phase", 0.0)) * 0.3)
	var push := 0.0
	if kind == "blade" or kind == "tuft":
		var d := g - gpos
		var r := P("part_radius", 110.0)
		if d.length() < r and slime.visible:
			push = signf(d.x if absf(d.x) > 2.0 else 1.0) * P("part_amount", 0.55) * (1.0 - d.length() / r)
	n.skew = wind * amp + push


func _water_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float speed = 1.5;
void fragment() {
	vec2 px = 1.0 / vec2(textureSize(TEXTURE, 0));
	float w = sin(TIME * speed + floor(UV.y / px.y) * 0.7) * px.x * 0.6;
	vec4 c = texture(TEXTURE, UV + vec2(floor(w / px.x + 0.5) * px.x, 0.0));
	float glint = step(0.995, fract(sin(dot(floor(UV / px), vec2(12.9898, 78.233)) + floor(TIME * 2.0)) * 43758.5453));
	COLOR = vec4(mix(c.rgb, vec3(1.0), glint * c.a * 0.7), c.a);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


## Animals graze, stroll about their spot, and scatter if the slime comes close.
func _update_animals(dt: float) -> void:
	for a in things:
		if a.kind != "animal":
			continue
		var n: Node2D = a.node
		var d: Vector2 = a.g - gpos
		if a.skittish and slime.visible and d.length() < P("animal_flee", 140.0):
			if not a.get("fleeing", false):
				a.fleeing = true
				emote_at(n, "exclamation")
				Art.play_sound("blip")
			a.to = (a.g + d.normalized() * 220.0).clamp(Vector2.ZERO, size)
			a.wait = 0.0
		var dv: Vector2 = a.to - a.g
		var sp: float = a.speed * (2.6 if a.get("fleeing", false) else 1.0) * dt
		if dv.length() > 3.0:
			a.g += dv.normalized() * minf(sp, dv.length())
			if absf(dv.x) > 0.5:
				n.flip_h = dv.x > 0.0
			a.phase += dt * 14.0
			n.offset.y = -n.texture.get_height() * 0.5 - absf(sin(a.phase)) * 1.5
		else:
			a.fleeing = false
			n.offset.y = -n.texture.get_height() * 0.5
			a.wait -= dt
			if a.wait <= 0.0:
				var rnd := randf() * TAU
				a.to = (a.home + Vector2(cos(rnd), sin(rnd)) * randf() * a.range).clamp(Vector2.ZERO, size)
				a.wait = randf_range(1.5, 4.5)


## A little speech-bubble icon over someone (Kenney's emotes): !, ?, zzz, hearts...
func emote_at(n: Node2D, id: String, secs := 1.3) -> void:
	if not is_instance_valid(n) or not Art.has("emote_" + id):
		return
	var e := ArtSprite.make("emote_" + id, false)
	var h := 100.0
	if n is ArtSprite:
		h = n.size().y
	elif n is Slime:
		h = n.radius() * 2.2
	e.position = n.position + Vector2(0, -h - 40.0)
	e.z_index = 4040
	add_child(e)
	var s0 := e.scale
	e.scale = s0 * 0.2
	var tw := create_tween()
	tw.tween_property(e, "scale", s0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(secs)
	tw.tween_property(e, "modulate:a", 0.0, 0.3)
	tw.tween_callback(e.queue_free)
