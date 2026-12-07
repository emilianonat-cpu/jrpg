extends Node2D
## Prologue: the first thirty seconds are the Hero's. The party walks in, a
## wild Slime appears (the JRPG swirl), the player taps Attack, Brand dashes,
## swings, 999 damage on a 3 HP slime, the party poses, Temp bags the gold,
## and they walk off. The camera does not follow them: it drops to the ground.
## (From the bible's archive, §12: "the opening as the Hero".)
## Every number is in data/rules.json under "prologue"; art ids in the pack.

signal finished

var menu: HeroMenu
var slime: Slime
var cam: Camera2D
var help: Label
var flash: ColorRect
var party: Dictionary = {}   # role -> ArtSprite
var chosen := false
var ready_to_fight := false
var _queued := false
var _shake := 0.0
var _cam_base := Vector2.ZERO


func R(key: String) -> float:
	return Rules.num("prologue." + key)


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.html(str(Art.entry("sky").get("color", "#f4efe3"))))
	# the same side view as the Meadow on the line: hills behind, a row of trees, grass and earth
	var hills := ArtSprite.make("hills", false, true)
	var hk := hills.scale.x
	hills.centered = false
	hills.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	hills.region_enabled = true
	hills.region_rect = Rect2(0, 0, 4000 / hk, hills.texture.get_height())
	hills.position = Vector2(-2000, -hills.texture.get_height() * hk + 6.0)
	hills.z_index = -10
	add_child(hills)
	if Art.has("forest"):
		for i in range(-4, 5):
			var f := ArtSprite.make("forest")
			f.position = Vector2(i * Rules.num("prologue.forest_step", 420.0), 2.0)
			f.modulate = Color.html(str(Rules.get_value("plane.backdrop_tint", "#a9c4b8")))
			f.z_index = -9
			add_child(f)
	var side_id := "ground_side" if Art.has("ground_side") else "ground"
	var sk := float(Art.entry(side_id).get("scale", 1.0))
	var ground := Sprite2D.new()
	ground.texture = Art.texture(side_id)
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.centered = false
	ground.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	ground.region_enabled = true
	ground.region_rect = Rect2(0, 0, 4000 / sk, 1600 / sk)
	ground.scale = Vector2(sk, sk)
	ground.position = Vector2(-2000, -2.0 * sk)
	ground.z_index = -8
	add_child(ground)
	slime = Slime.new()
	slime.size_scale = R("slime_scale")
	slime.position = Vector2(R("slime_x"), 0)
	slime.z_index = 3
	add_child(slime)
	slime.body.setup({}, [])
	for who in ["temp", "mira", "brand"]:
		var s := ArtSprite.make(who + "_walk")
		s.extra_scale = R("hero_scale")
		s.scale *= R("hero_scale")
		s.position = Vector2(R("enter_x") + R("gap") * party.size(), 0)
		s.z_index = 4 + party.size()
		add_child(s)
		party[who] = s
	cam = Camera2D.new()
	cam.position = Vector2(R("cam_x"), R("cam_y"))
	_cam_base = cam.position
	add_child(cam)
	cam.make_current()
	_fit()
	menu = HeroMenu.new()
	add_child(menu)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	flash = ColorRect.new()
	flash.color = Color.html(str(Art.entry("flash").get("color", "#ffffff")))
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.modulate.a = 0.0
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(flash)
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
	help.visible = false
	layer.add_child(help)
	Music.play("music_heroes")
	_intro()


func _fit() -> void:
	var vs := get_viewport_rect().size
	var z := vs.y / R("visible_height")
	cam.zoom = Vector2(z, z)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _walk(who: String, to_x: float, secs: float) -> void:
	var s: ArtSprite = party[who]
	s.play(who + "_walk")
	s.flip_h = to_x > s.position.x
	var tw := create_tween()
	tw.tween_property(s, "position:x", to_x, secs)
	await tw.finished
	s.flip_h = false
	s.play(who + "_idle")


# ---------------------------------------------------------------- the scene

func _intro() -> void:
	_hop_loop()
	Art.play_sound("step")
	var i := 0
	for who in ["brand", "mira", "temp"]:
		_walk(who, R("battle_x") + R("gap") * i, R("walk_in_seconds"))
		i += 1
	await _wait(R("walk_in_seconds") * 0.75)
	# the encounter: flash, punch-in, sting
	Art.play_sound("hero_sting")
	var tw := create_tween()
	tw.tween_property(flash, "modulate:a", 1.0, 0.08)
	tw.tween_property(flash, "modulate:a", 0.0, 0.35)
	var z := cam.zoom
	var tz := create_tween()
	tz.tween_property(cam, "zoom", z * 1.12, 0.1)
	tz.tween_property(cam, "zoom", z, 0.3).set_trans(Tween.TRANS_BACK)
	await _wait(R("walk_in_seconds") * 0.25 + 0.2)
	menu.open("hero.spotted")
	help.visible = true
	ready_to_fight = true
	if _queued:
		choose_attack()


func _hop_loop() -> void:
	# a wild slime, bouncing in place, the way mobs do
	while is_instance_valid(slime) and slime.visible and not chosen:
		var tw := create_tween()
		tw.tween_property(slime, "position:y", -R("hop"), 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(slime, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(func(): slime.pulse = 0.6)
		await tw.finished
		await _wait(0.35)


func _process(dt: float) -> void:
	slime.tick(dt, func(_a, b): return b)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - dt)
		cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * R("shake") * (_shake / 0.35)
	else:
		cam.offset = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		choose_attack()


func choose_attack() -> void:
	if chosen:
		return
	if not ready_to_fight:
		_queued = true
		return
	chosen = true
	help.visible = false
	menu.set_cursor(0)
	menu.say("hero.attacks")
	var brand: ArtSprite = party.brand
	var home_x := brand.position.x
	# dash in
	Art.play_sound("step")
	await _walk("brand", slime.position.x + R("strike_reach"), R("dash_seconds"))
	brand.play("brand_slash", false)
	await _wait(1.0 / maxf(1.0, float(Art.entry("brand_slash").get("fps", 10))) * 1.2)
	_hit()
	await brand.anim_finished
	await _wait(0.5)
	await _walk("brand", home_x, R("dash_seconds"))
	# victory poses
	Art.play_sound("fanfare_small")
	for who in party:
		party[who].play(who + "_win")
	menu.say("hero.prologue_exp")
	await _wait(R("win_seconds"))
	# Temp picks up the gold where the slime was
	for who in party:
		party[who].play(who + "_idle")
	await _walk("temp", slime.position.x + 40.0, R("dash_seconds") * 1.6)
	Art.play_sound("clink")
	for c in get_tree().get_nodes_in_group("prologue_coin"):
		c.queue_free()
	menu.say("hero.moves_on")
	await _wait(0.6)
	menu.close()
	var i := 0
	for who in ["brand", "mira", "temp"]:
		_walk(who, R("exit_x") + R("gap") * i, R("walk_out_seconds"))
		i += 1
	await _wait(R("walk_out_seconds") * 0.6)
	# the camera does not follow the party: it goes down to the grass
	Music.play("music_meadow")
	var down := create_tween()
	down.tween_property(cam, "position", Vector2(slime.position.x, -30), 1.3).set_trans(Tween.TRANS_SINE)
	down.parallel().tween_property(cam, "zoom", cam.zoom * 3.0, 1.3).set_trans(Tween.TRANS_SINE)
	await down.finished
	finished.emit()


func _hit() -> void:
	Art.play_sound("pop")
	_shake = 0.35
	var tw := create_tween()
	tw.tween_property(flash, "modulate:a", 0.7, 0.04)
	tw.tween_property(flash, "modulate:a", 0.0, 0.2)
	# overkill
	_number(Content.text("hero.damage", {"n": int(R("damage"))}), slime.position + Vector2(0, -120))
	# the slime bursts into drops
	var at := slime.position + Vector2(0, -20)
	slime.visible = false
	for k in int(R("drops")):
		var d := ArtSprite.make("slime_drop", false)
		d.position = at
		d.z_index = 6
		add_child(d)
		var a := randf_range(PI * 1.05, PI * 1.95)
		var to := at + Vector2(cos(a), sin(a)) * randf_range(60, 160)
		var td := create_tween()
		td.tween_property(d, "position", Vector2(to.x, minf(-4.0, to.y)), 0.25).set_ease(Tween.EASE_OUT)
		td.tween_property(d, "position:y", -4.0, 0.3).set_ease(Tween.EASE_IN)
		td.tween_property(d, "modulate:a", 0.0, 1.5).set_delay(1.5)
		td.tween_callback(d.queue_free)
	for k in int(R("coins")):
		var c := ArtSprite.make("item_coin")
		c.position = at
		c.z_index = 5
		c.add_to_group("prologue_coin")
		add_child(c)
		var tc := create_tween()
		tc.tween_property(c, "position", Vector2(at.x - 30 + 60 * k, -60), 0.2)
		tc.tween_property(c, "position:y", 0.0, 0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _number(msg: String, at: Vector2) -> void:
	var st := Art.entry("hero_menu")
	var l := Label.new()
	l.text = msg
	var f := Art.font("heroes")
	if f:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", int(st.get("number_size", 90)))
	l.add_theme_color_override("font_color", Color.html(str(st.get("number", "#ffffff"))))
	l.add_theme_color_override("font_outline_color", Color.html(str(st.get("bg", "#1a2a8a"))))
	l.add_theme_constant_override("outline_size", 16)
	l.z_index = 30
	add_child(l)
	l.position = at - Vector2(l.get_minimum_size().x * 0.5, 0)
	var tw := create_tween()
	tw.tween_property(l, "position:y", at.y - 60.0, 0.25).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", at.y - 40.0, 0.15)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.8)
	tw.tween_callback(l.queue_free)
