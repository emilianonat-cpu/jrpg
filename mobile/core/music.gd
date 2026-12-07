extends Node
## Music: two players that crossfade. Tracks are sound ids from the art pack
## (music_meadow, music_heroes); volumes and fade times in rules.json "music".
##   Music.play("music_heroes")   Music.stop()

var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var current := ""


func _ready() -> void:
	_a = AudioStreamPlayer.new()
	_b = AudioStreamPlayer.new()
	for p in [_a, _b]:
		p.volume_db = -80.0
		add_child(p)


func play(id: String, volume_key := "") -> void:
	if id == current:
		return
	current = id
	var s := Art.sound(id)
	if s is AudioStreamWAV:
		var w: AudioStreamWAV = s
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	var fade := Rules.num("music.fade_seconds", 0.8)
	var vol := Rules.num("music.volume_db." + (volume_key if volume_key != "" else id), -8.0)
	# the old one fades out, the new one fades in
	var old := _a
	_a = _b
	_b = old
	var t := create_tween().set_parallel(true)
	t.tween_property(_b, "volume_db", -60.0, fade)
	if s:
		_a.stream = s
		_a.volume_db = -60.0
		_a.play()
		t.tween_property(_a, "volume_db", vol, fade)
	t.chain().tween_callback(func(): if _b.volume_db <= -59.0: _b.stop())


func stop() -> void:
	play("")
