extends Node
## The vertical slice, in order: prologue (as Brand) -> the Meadow -> home -> end card.
## A black fade between scenes.

const PROLOGUE := preload("res://scenes/prologue.gd")
const MEADOW := preload("res://scenes/meadow.gd")
const HOME := preload("res://scenes/home.gd")
const END := preload("res://scenes/end_card.gd")

var current: Node
var fade: ColorRect
var coins_home := 0


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	fade = ColorRect.new()
	fade.color = Color.BLACK
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(fade)
	go_prologue()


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
	var m := MEADOW.new()
	m.day_finished.connect(func(coins):
		coins_home = coins
		await _out()
		go_home())
	_swap(m)


func go_home() -> void:
	var h := HOME.new()
	h.coins = coins_home
	h.finished.connect(func():
		await get_tree().create_timer(1.0).timeout
		await _out()
		go_end())
	_swap(h)


func go_end() -> void:
	var e := END.new()
	e.restart.connect(func(): get_tree().reload_current_scene())
	_swap(e)
