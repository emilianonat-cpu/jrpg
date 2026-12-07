class_name Slime
extends Node2D
## Slayme's body on screen. The shape is a ring of points pulled by springs
## toward an ellipse that depends on what is inside (BodyModel): it swells
## with volume, squashes with weight, flattens when held, wobbles while two
## things combine inside. Items are drawn inside, heaviest at the bottom.
##
## The shape is computed (it has to deform); its colours come from the art
## pack (ui.slime_skin). Every number is in data/rules.json under "body".

signal arrived(target: Dictionary)

var body := BodyModel.new()
var target_x := 0.0
var target: Dictionary = {}
var face := 1.0
var flat := 0.0
var holding := false
var pulse := 0.0
var wobble := 0.0
var in_hiding := false
var scared := 0.0
var skin: Dictionary = {}
## A Ricalco: same shape, but its line never boils.
var still := false
var body_color := ""
var size_scale := 1.0
var _boil: Array[Vector2] = []
var _boil_t := 0.0

var _pts: Array[Vector2] = []   # world positions of the ring
var _vel: Array[Vector2] = []
var _items: Array[Sprite2D] = []
var _overlay: Node2D
var _t := 0.0


func _ready() -> void:
	skin = Art.entry("slime_skin")
	target_x = position.x
	var n := Rules.integer("body.points", 24)
	for i in n:
		_pts.append(position + _shape_point(i, n, _r()))
		_vel.append(Vector2.ZERO)
		_boil.append(Vector2.ZERO)
	_overlay = Node2D.new()
	_overlay.z_index = 1
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	body.changed.connect(_rebuild_items)


func move_to(x: float, what: Dictionary = {}) -> void:
	target_x = x
	target = what


func stop() -> void:
	target_x = position.x
	target = {}


## blocker(from_x, to_x) -> the x the slime is allowed to reach.
func tick(dt: float, blocker: Callable) -> void:
	_t += dt
	var dx := target_x - position.x
	var reach := Rules.num("body.reach")
	if absf(dx) > 1.0:
		var step := signf(dx) * minf(absf(dx), body.speed() * dt)
		var nx: float = blocker.call(position.x, position.x + step)
		face = signf(dx)
		position.x = nx
	if not target.is_empty() and absf(position.x - target_x) < reach:
		var t := target
		target = {}
		target_x = position.x
		arrived.emit(t)
	flat = lerpf(flat, 1.0 if holding else 0.0, minf(1.0, dt * 9.0))
	pulse = maxf(0.0, pulse - dt * Rules.num("body.pulse_decay"))
	wobble = body.update(dt)
	_spring(dt)
	_update_boil(dt)
	_place_items(dt)
	queue_redraw()
	_overlay.queue_redraw()


func _shape_size(r: float) -> Vector2:
	var w := body.weight()
	var heavy := minf(Rules.num("body.weight_squash_max"), w * Rules.num("body.weight_squash"))
	var jig := sin(_t * 40.0) * 0.12 * wobble
	var rx := r * (1.0 + flat * Rules.num("body.flatten_wide") + heavy * 0.5 + pulse * 0.15 + jig)
	var ry := r * (1.0 - flat * Rules.num("body.flatten_low") - heavy * 0.4 - scared * 0.08 + pulse * 0.1 - jig)
	return Vector2(rx, ry)


func _shape_point(i: int, n: int, r: float) -> Vector2:
	var s := _shape_size(r)
	var a := TAU * float(i) / float(n)
	var p := Vector2(cos(a) * s.x, -s.y + sin(a) * s.y)
	p.y = minf(p.y, 0.0)
	return p


func _spring(dt: float) -> void:
	var n := _pts.size()
	var r := _r()
	var k := Rules.num("body.stiffness") / (1.0 + body.weight() * Rules.num("body.stiffness_weight_loss"))
	var d := Rules.num("body.damping")
	for i in n:
		var goal := position + _shape_point(i, n, r)
		_vel[i] += (goal - _pts[i]) * k * dt - _vel[i] * d * dt
		_pts[i] += _vel[i] * dt
		if _pts[i].y > position.y:   # the ground is where the slime stands
			_pts[i].y = position.y
			_vel[i].y = 0.0


func outline_points() -> PackedVector2Array:
	# Catmull-Rom through the ring, in local coordinates
	var out := PackedVector2Array()
	var n := _pts.size()
	for i in n:
		var p0 := _pts[(i - 1 + n) % n] - position + _boil[(i - 1 + n) % n]
		var p1 := _pts[i] - position + _boil[i]
		var p2 := _pts[(i + 1) % n] - position + _boil[(i + 1) % n]
		var p3 := _pts[(i + 2) % n] - position + _boil[(i + 2) % n]
		for s in 3:
			var t := float(s) / 3.0
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	return out


func _color(key: String, fallback: String) -> Color:
	return Color.html(str(skin.get(key, fallback)))


func _draw() -> void:
	var poly := outline_points()
	var c := Color.html(body_color) if body_color != "" else _color("color", "#5fb6e8")
	c.a = Rules.num("body.alpha") * (0.55 if in_hiding else 1.0)
	draw_colored_polygon(poly, c)


func _draw_overlay() -> void:
	var poly := outline_points()
	var tint := _color("color", "#5fb6e8")
	tint.a = 0.22
	_overlay.draw_colored_polygon(poly, tint)
	var closed := poly.duplicate()
	closed.append(poly[0])
	_overlay.draw_polyline(closed, _color("outline", "#2a2522"), float(skin.get("outline_width", 4)), true)
	var s := _shape_size(_r())
	# highlight
	var hl := _color("highlight", "#ffffff")
	hl.a = 0.85
	_overlay.draw_set_transform(Vector2(-s.x * 0.38, -s.y * 1.55), -0.5, Vector2(1.0, 0.55))
	_overlay.draw_circle(Vector2.ZERO, s.x * 0.17, hl)
	# eyes
	var ec := _color("eyes", "#1d2430")
	var ey := -s.y * 1.45 + s.y * 0.35 * flat
	var ex := face * s.x * 0.12
	var blink := fmod(_t, 4.3) < 0.12
	var er := (4.8 if scared > 0.5 else 3.8) * (Rules.num("body.radius") / 30.0) * size_scale
	for side in [-1.0, 1.0]:
		var pos := Vector2(ex + side * s.x * 0.32, ey)
		if blink:
			_overlay.draw_set_transform(pos, 0.0, Vector2(1.0, 0.18))
		else:
			_overlay.draw_set_transform(pos, 0.0, Vector2(0.8, 1.0 - flat * 0.4))
		_overlay.draw_circle(Vector2.ZERO, er, ec)
	_overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _update_boil(dt: float) -> void:
	var amt := float(skin.get("boil", 0.0))
	if still or amt <= 0.0:
		return
	_boil_t += dt
	if _boil_t < 1.0 / float(skin.get("boil_fps", 8)):
		return
	_boil_t = 0.0
	for i in _boil.size():
		_boil[i] = Vector2(randf_range(-amt, amt), randf_range(-amt, amt))


func _rebuild_items() -> void:
	for s in _items:
		s.queue_free()
	_items.clear()
	var tint := Color.WHITE.lerp(_color("inside_tint", "#bfe6ff"), 0.35)
	for id in body.ordered():
		var sp := Sprite2D.new()
		sp.texture = Art.texture(str(body.items.get(id, {}).get("art", "missing")))
		sp.modulate = tint
		sp.scale = Vector2.ONE * 0.8
		add_child(sp)
		move_child(sp, _overlay.get_index())
		_items.append(sp)


func _place_items(_dt: float) -> void:
	var s := _shape_size(_r())
	var y := -10.0
	for i in _items.size():
		var sp := _items[i]
		if sp.texture == null:
			continue
		var h := sp.texture.get_height() * sp.scale.y
		var side := -1.0 if i % 2 == 0 else 1.0
		var sway := sin(_t * 2.6 + i * 1.7) * 4.0 * (1.0 - flat)
		var max_x := maxf(0.0, s.x * 0.45)
		sp.position = Vector2(clampf(side * 10.0 + sway, -max_x, max_x), (y - h * 0.5) * (1.0 - flat * 0.5))
		sp.rotation = sin(_t * 1.9 + i) * 0.15
		y -= h * 0.75
		# keep everything inside the body even when it is very full
		sp.position.y = maxf(sp.position.y, -s.y * 1.8)


func _r() -> float:
	return body.radius() * size_scale


## Radius on screen (Bit is smaller).
func radius() -> float:
	return _r()
