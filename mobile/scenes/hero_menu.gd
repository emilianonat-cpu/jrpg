class_name HeroMenu
extends CanvasLayer
## The Heroes' battle window, the classic blue box with a white border.
## The player sees it; the slime lives its consequences.
## Colours and font from the art pack (ui.hero_menu, fonts.heroes).

var panel: PanelContainer
var title: Label
var options: Array[Label] = []
var cursor := 0
var _blink := 0.0


func _ready() -> void:
	layer = 5
	var st := Art.entry("hero_menu")
	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.html(str(st.get("bg", "#1a2a8a")))
	sb.border_color = Color.html(str(st.get("border", "#ffffff")))
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	panel.offset_left = 20
	panel.offset_right = -20
	panel.offset_top = 24
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var f := Art.font("heroes")
	var size := int(st.get("size", 34))
	var col := Color.html(str(st.get("text", "#ffffff")))
	title = _label(f, size + 4, col)
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 60)
	box.add_child(grid)
	for key in ["hero.menu.attack", "hero.menu.skill", "hero.menu.item", "hero.menu.run"]:
		var l := _label(f, size, col)
		l.set_meta("key", key)
		grid.add_child(l)
		options.append(l)
	visible = false


func _label(f: Font, size: int, col: Color) -> Label:
	var l := Label.new()
	if f:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func open(title_key: String, args: Dictionary = {}) -> void:
	say(title_key, args)
	cursor = 0
	visible = true
	_refresh()


func say(title_key: String, args: Dictionary = {}) -> void:
	title.text = Content.text(title_key, args)


func close() -> void:
	visible = false


func set_cursor(i: int) -> void:
	cursor = posmod(i, options.size())
	_refresh()


func _process(dt: float) -> void:
	if not visible:
		return
	_blink += dt
	_refresh()


func _refresh() -> void:
	var on := fmod(_blink, 0.5) < 0.32
	for i in options.size():
		var mark := "> " if i == cursor and on else "  "
		options[i].text = mark + Content.text(str(options[i].get_meta("key")))
