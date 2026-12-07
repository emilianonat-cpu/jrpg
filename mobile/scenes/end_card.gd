extends CanvasLayer
## The end of the vertical slice.

signal restart


func _ready() -> void:
	var st := Art.entry("card")
	var bg := ColorRect.new()
	bg.color = Color.html(str(st.get("bg", "#2a2522")))
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.offset_left = -300
	box.offset_right = 300
	box.offset_top = -200
	box.offset_bottom = 200
	add_child(box)
	var col := Color.html(str(st.get("text", "#f4efe3")))
	for pair in [["end.title", 72, "slime"], ["end.text", 34, "main"]]:
		var l := Label.new()
		l.text = Content.text(pair[0])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var f := Art.font(pair[2])
		if f:
			l.add_theme_font_override("font", f)
		l.add_theme_font_size_override("font_size", pair[1])
		l.add_theme_color_override("font_color", col)
		box.add_child(l)
	var b := Button.new()
	b.text = Content.text("end.restart")
	b.add_theme_font_size_override("font_size", 34)
	b.custom_minimum_size = Vector2(0, 90)
	b.pressed.connect(func(): restart.emit())
	box.add_child(b)
