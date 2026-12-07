extends Node
## The vertical slice, in order: prologue (as Brand) -> the Meadow -> home, for
## story.days days (turni) -> end card.
## A black fade between scenes.

const PROLOGUE := preload("res://scenes/prologue.gd")
const MEADOW := preload("res://scenes/meadow.gd")
const HOME := preload("res://scenes/home.gd")
const END := preload("res://scenes/end_card.gd")
const DIMENSIONS := preload("res://scenes/dimensions.gd")
const PLANE_MEADOW := preload("res://scenes/plane_meadow.gd")

var current: Node
var fade: ColorRect
var coins_home := 0
var day := 1
## The test build opens on a small menu (the slice, or the dimensions test).
var start_menu := true


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	fade = ColorRect.new()
	fade.color = Color.BLACK
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(fade)
	if start_menu:
		go_start()
	else:
		go_prologue()


func go_start() -> void:
	var c := CanvasLayer.new()
	var bg := ColorRect.new()
	bg.color = Color.html(str(Art.entry("sky").get("color", "#f4efe3")))
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -280
	box.offset_right = 280
	box.offset_top = -260
	box.offset_bottom = 260
	box.add_theme_constant_override("separation", 28)
	c.add_child(box)
	var t := Label.new()
	t.text = Content.text("start.title")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f := Art.font("slime")
	if f:
		t.add_theme_font_override("font", f)
	t.add_theme_font_size_override("font_size", 56)
	t.add_theme_color_override("font_color", Color.html("#2a2522"))
	box.add_child(t)
	var pairs := [["start.slice", go_prologue]]
	for d in range(2, Rules.integer("story.days", 1) + 1):   # test build: jump to a day
		pairs.append(["start.day_%d" % d, func(): day = d; go_meadow()])
	pairs.append(["start.dimensions", go_dimensions])
	for pair in pairs:
		var b := Button.new()
		b.text = Content.text(pair[0])
		b.custom_minimum_size = Vector2(0, 110)
		b.add_theme_font_size_override("font_size", 40)
		var go: Callable = pair[1]
		b.pressed.connect(func():
			await _out()
			go.call())
		box.add_child(b)
	_swap(c)


func go_dimensions() -> void:
	var d := DIMENSIONS.new()
	d.leave.connect(func():
		await _out()
		go_start())
	_swap(d)


func _swap(n: Node) -> void:
	if current:
		current.queue_free()
	current = n
	add_child(n)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.6)


func _out() -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.6)
	await tw.finished


func go_prologue() -> void:
	var p := PROLOGUE.new()
	p.finished.connect(func():
		await _out()
		go_meadow())
	_swap(p)


func go_meadow() -> void:
	# every day runs on the plane engine: day 1 stays on the line, day 2 opens it
	var m: Node = PLANE_MEADOW.new() if Rules.flag("story.plane_day_one", true) or day > 1 else MEADOW.new()
	m.day = day
	m.day_finished.connect(func(coins):
		coins_home = coins
		await _out()
		go_home())
	_swap(m)


func go_home() -> void:
	var h := HOME.new()
	h.coins = coins_home
	h.day = day
	h.finished.connect(func():
		await get_tree().create_timer(1.0).timeout
		await _out()
		if day < Rules.integer("story.days", 1):
			day += 1
			go_meadow()
		else:
			go_end())
	_swap(h)


func go_end() -> void:
	var e := END.new()
	e.restart.connect(func(): get_tree().reload_current_scene())
	_swap(e)
