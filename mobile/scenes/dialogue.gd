class_name Dialogue
extends Node
## Speech bubbles above whoever talks. Tap to go on.
## Lines come from data/dialogue/<file>.json: [{"who": "mentor", "text": "key"}].
## Slayme ("slime") speaks rarely, in a handwritten font (bubble_slime).

signal finished

var active := false
## Tests set this to go on by themselves after a few seconds.
var auto_seconds := 0.0
var speakers: Dictionary = {}   # who -> Node2D (its position is the speaker's feet)
var heights: Dictionary = {}    # who -> float (where the bubble starts above the feet)
var view_rect: Callable          # -> Rect2 of the visible world, to keep bubbles on screen

var _queue: Array = []
var _bubble: PanelContainer
var _label: Label
var _shown_at := 0.0
var _clock := 0.0
var _who := ""
var _host: Node2D


func setup(host: Node2D) -> void:
	_host = host
	_bubble = PanelContainer.new()
	_bubble.z_index = 4060
	_bubble.visible = false
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(420, 0)
	_bubble.add_child(_label)
	host.add_child(_bubble)


func play(file: String, sequence: String, args: Dictionary = {}) -> void:
	var lines: Array = Content.dict("dialogue/" + file).get(sequence, [])
	if lines.is_empty():
		push_warning("Missing dialogue %s/%s" % [file, sequence])
		return
	_queue = []
	for l in lines:
		var d: Dictionary = l.duplicate()
		d.args = args
		_queue.append(d)
	active = true
	_show_next()
	await finished


func advance() -> void:
	if not active or _clock - _shown_at < 0.25:
		return
	_show_next()


func _show_next() -> void:
	if _queue.is_empty():
		_bubble.visible = false
		active = false
		finished.emit()
		return
	var l: Dictionary = _queue.pop_front()
	_who = str(l.get("who", ""))
	var style := Art.entry("bubble_slime" if _who == "slime" else "bubble")
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.html(str(style.get("bg", "#ffffff")))
	sb.border_color = Color.html(str(style.get("border", "#000000")))
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(int(style.get("radius", 16)))
	sb.set_content_margin_all(20)
	_bubble.add_theme_stylebox_override("panel", sb)
	var f := Art.font("slime" if _who == "slime" else "main")
	if f:
		_label.add_theme_font_override("font", f)
	_label.add_theme_font_size_override("font_size", int(style.get("size", 30)))
	_label.add_theme_color_override("font_color", Color.html(str(style.get("text", "#000000"))))
	var who_name := ""
	if _who != "slime" and _who != "" and bool(l.get("name", true)):
		who_name = Content.name_of(_who) + "\n"
	_label.text = who_name + Content.text(str(l.get("text", "")), l.get("args", {}))
	_bubble.size = Vector2.ZERO
	_bubble.visible = true
	_shown_at = _clock
	Art.play_sound("blip")
	_place()


func _process(dt: float) -> void:
	_clock += dt
	if not active:
		return
	_place()
	if auto_seconds > 0.0 and _clock - _shown_at > auto_seconds:
		_shown_at = 0.0
		_show_next()


func _place() -> void:
	var n: Node2D = speakers.get(_who)
	if n == null or not is_instance_valid(n):
		return
	var h := float(heights.get(_who, 120.0))
	if n is Slime:
		h = n.radius() * 2.2
	var sz := _bubble.get_combined_minimum_size()
	var p := n.global_position + Vector2(-sz.x * 0.5, -h - sz.y - 16.0)
	if view_rect.is_valid():
		var r: Rect2 = view_rect.call()
		var want := minf(420.0, r.size.x - 72.0)
		if absf(_label.custom_minimum_size.x - want) > 1.0:
			_label.custom_minimum_size.x = want
			_bubble.size = Vector2.ZERO
			sz = _bubble.get_combined_minimum_size()
		p.x = clampf(p.x, r.position.x + 16.0, r.end.x - sz.x - 16.0)
		p.y = clampf(p.y, r.position.y + 150.0, r.end.y - sz.y - 16.0)
	_bubble.position = p
