extends Node2D
## Evening at home. Ada asks how it went; there is only one answer.
## Then the pay: tap Ada (or drag from yourself to her) and the coins come out
## one by one onto the table. She counts. Bit plays Hero with a rag slime.

signal finished

var coins := 0
## Which evening: a sequence "<name>_d<day>" in dialogue/home.json wins over "<name>".
var day := 1
var slime: Slime
var ada: Slime
var bit: Slime
var dialogue: Dialogue
var cam: Camera2D
var help: Label
var given := 0
var _phase := "arrive"
var _table_x := 900.0


func _ready() -> void:
	Music.play("music_meadow", "home")
	RenderingServer.set_default_clear_color(Color.html("#2a2522"))
	var room := ArtSprite.make("home_room", false)
	room.centered = false
	room.position = Vector2(0, -900)
	add_child(room)
	ada = _slime_at(760, 1.0)
	var apron := ArtSprite.make("apron")
	apron.position = Vector2(0, -8)
	apron.z_index = 2
	ada.add_child(apron)
	bit = _slime_at(1020, 0.55)
	var sword := ArtSprite.make("wooden_sword")
	sword.position = Vector2(34, -6)
	sword.rotation = 0.3
	sword.z_index = 2
	bit.add_child(sword)
	var rag := ArtSprite.make("rag_slime")
	rag.position = Vector2(1110, 0)
	add_child(rag)
	slime = _slime_at(-80, 1.0)
	slime.body.setup(Content.dict("items").get("items", {}), [])
	for i in coins:
		slime.body.contents.append("coin")
	slime.body.changed.emit()
	cam = Camera2D.new()
	cam.position = Vector2(600, -420)
	add_child(cam)
	cam.make_current()
	var vs := get_viewport_rect().size
	var z := minf(vs.x / Rules.num("home.view_width", 1200.0), vs.y / 1100.0)
	cam.zoom = Vector2(z, z)
	dialogue = Dialogue.new()
	add_child(dialogue)
	dialogue.setup(self)
	dialogue.speakers = {"partner": ada, "kid": bit, "slime": slime}
	var layer := CanvasLayer.new()
	add_child(layer)
	help = Label.new()
	help.text = Content.text("help.give")
	var f := Art.font("main")
	if f:
		help.add_theme_font_override("font", f)
	help.add_theme_font_size_override("font_size", 32)
	help.add_theme_color_override("font_color", Color.html("#f4efe3"))
	help.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	help.offset_top = -170
	help.offset_left = -300
	help.offset_right = 300
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.visible = false
	layer.add_child(help)
	slime.move_to(560)
	_run()


func _slime_at(x: float, sc: float) -> Slime:
	var s := Slime.new()
	s.size_scale = sc
	s.position = Vector2(x, -160)
	add_child(s)
	if s.body.items.is_empty():
		s.body.setup({}, [])
	return s


func _process(dt: float) -> void:
	for s in [slime, ada, bit]:
		s.tick(dt, func(_a, b): return b)


func _run() -> void:
	await get_tree().create_timer(1.6).timeout
	await dialogue.play("home", _seq("arrive"))
	if coins > 0:
		_phase = "give"
		help.visible = true
		return
	await _after_pay()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch) or event.pressed:
		return
	if dialogue.active:
		dialogue.advance()
	elif _phase == "give":
		give_pay()


func give_pay() -> void:
	if _phase != "give":
		return
	_phase = "giving"
	help.visible = false
	while slime.body.remove("coin"):
		var c := ArtSprite.make("item_coin")
		c.position = slime.position + Vector2(0, -slime.radius())
		c.z_index = 3
		add_child(c)
		var to := Vector2(_table_x - 120 + given * 46, -300)
		var tw := create_tween()
		tw.tween_property(c, "position", to, 0.35).set_trans(Tween.TRANS_QUAD)
		given += 1
		slime.pulse = 0.6
		Art.play_sound("clink")
		await get_tree().create_timer(Rules.num("home.give_interval")).timeout
	await _after_pay()


func _after_pay() -> void:
	_phase = "talk"
	await dialogue.play("home", _seq("count_%d" % clampi(given, 0, 3)))
	await dialogue.play("home", _seq("kid"))
	var hit := create_tween()
	hit.tween_property(bit, "rotation", -0.4, 0.12)
	hit.tween_property(bit, "rotation", 0.0, 0.2)
	Art.play_sound("fanfare_small")
	await get_tree().create_timer(0.6).timeout
	await dialogue.play("home", _seq("night"))
	_phase = "done"
	finished.emit()


func _seq(name: String) -> String:
	var dn := "%s_d%d" % [name, day]
	return dn if Content.has_dialogue("home", dn) else name
