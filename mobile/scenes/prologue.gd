extends Node2D
## Prologue: the first thirty seconds are the Hero's. A wild Slime appears,
## the player taps Attack, +3 EXP, the party moves on, and the camera does not
## follow them: it drops to the ground, where a blue slime comes back at the Pool.
## (From the bible's archive, §12: "the opening as the Hero".)

signal finished

var menu: HeroMenu
var slime: Slime
var cam: Camera2D
var help: Label
var chosen := false


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.html(str(Art.entry("sky").get("color", "#f4efe3"))))
	var hills := ArtSprite.make("hills", false, true)
	hills.centered = false
	hills.position = Vector2(-700, -420)
	hills.scale = Vector2(1.4, 1.4)
	add_child(hills)
	var ground := Sprite2D.new()
	ground.texture = Art.texture("ground")
	ground.centered = false
	ground.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	ground.region_enabled = true
	ground.region_rect = Rect2(0, 0, 3000, 1600)
	ground.position = Vector2(-1500, 0)
	add_child(ground)
	slime = Slime.new()
	slime.size_scale = 0.55
	add_child(slime)
	slime.body.setup({}, [])
	cam = Camera2D.new()
	cam.position = Vector2(0, -260)
	add_child(cam)
	cam.make_current()
	_fit()
	menu = HeroMenu.new()
	add_child(menu)
	menu.open("hero.spotted")
	var layer := CanvasLayer.new()
	add_child(layer)
	help = Label.new()
	help.text = Content.text("prologue.help")
	var f := Art.font("main")
	if f:
		help.add_theme_font_override("font", f)
	help.add_theme_font_size_override("font_size", 34)
	help.add_theme_color_override("font_color", Color.html("#2a2522"))
	help.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	help.offset_top = -200
	help.offset_left = -200
	help.offset_right = 200
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(help)


func _fit() -> void:
	var vs := get_viewport_rect().size
	var z := vs.y / 1300.0
	cam.zoom = Vector2(z, z)


func _process(dt: float) -> void:
	slime.tick(dt, func(_a, b): return b)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not event.pressed:
		choose_attack()


func choose_attack() -> void:
	if chosen:
		return
	chosen = true
	help.visible = false
	menu.set_cursor(0)
	menu.say("hero.attacks")
	var sword := ArtSprite.make("hero_sword", false, true)
	sword.position = Vector2(-40, -1100)
	sword.rotation = -0.8
	sword.z_index = 5
	add_child(sword)
	var tw := create_tween()
	tw.tween_property(sword, "rotation", 0.1, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await tw.finished
	Art.play_sound("pop")
	var pop := create_tween()
	pop.tween_property(slime, "scale", Vector2(1.8, 0.05), 0.18)
	pop.tween_callback(func(): slime.visible = false)
	menu.say("hero.incident")
	await get_tree().create_timer(1.3).timeout
	sword.queue_free()
	Art.play_sound("fanfare_small")
	menu.say("hero.prologue_exp")
	await get_tree().create_timer(1.6).timeout
	menu.say("hero.moves_on")
	await get_tree().create_timer(1.2).timeout
	menu.close()
	# the camera does not follow the party: it goes down to the grass
	var down := create_tween()
	down.tween_property(cam, "position", Vector2(0, -30), 1.3).set_trans(Tween.TRANS_SINE)
	down.parallel().tween_property(cam, "zoom", cam.zoom * 3.0, 1.3).set_trans(Tween.TRANS_SINE)
	await down.finished
	finished.emit()
