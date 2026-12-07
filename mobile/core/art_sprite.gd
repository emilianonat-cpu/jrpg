class_name ArtSprite
extends Sprite2D
## A sprite whose image comes from the art pack by id.
## Manifest keys: file, frames (horizontal strip), fps, offset [x,y], scale.
## In style G1 the mobs' world "boils": 3 frames of the same drawing with
## slightly different lines. Set still = true for things that must not boil
## (the Heroes already have 1 frame; a Ricalco uses the same drawing, still).

## A pose animation (manifest "still": true with several frames, like a Hero
## swinging): plays from frame 0 in order. loop = false stops on the last frame.
signal anim_finished

var art_id := ""
var loop := true
## Multiplies the pack's own scale (kept when the animation changes).
var extra_scale := 1.0
var _poses := false
var still := false
var _fps := 0.0
var _t := 0.0


static func make(id: String, bottom := true, is_still := false) -> ArtSprite:
	var s := ArtSprite.new()
	s.still = is_still
	s.set_art(id, bottom)
	return s


func set_art(id: String, bottom := true) -> void:
	art_id = id
	var e := Art.entry(id)
	texture = Art.texture(id)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if str(e.get("filter", "")) == "nearest" else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	hframes = maxi(1, int(e.get("frames", 1)))
	_poses = bool(e.get("still", false)) and hframes > 1
	frame = 0 if still or _poses else randi() % hframes
	_fps = float(e.get("fps", 0))
	_t = 0.0 if _poses else randf() / maxf(_fps, 1.0)
	var sc := float(e.get("scale", 1.0))
	scale = Vector2(sc, sc) * extra_scale
	if e.has("offset"):
		var o: Array = e.offset
		offset = Vector2(float(o[0]), float(o[1]))
	elif bottom and texture:
		offset = Vector2(0, -texture.get_height() * 0.5)
	set_process(hframes > 1 and _fps > 0.0 and (_poses or not still))


## Change animation keeping position; for pose strips.
func play(id: String, looping := true) -> void:
	loop = looping
	set_art(id, offset.y < 0.0 or offset == Vector2.ZERO)


func size() -> Vector2:
	if texture == null:
		return Vector2(40, 40)
	return Vector2(texture.get_width() / float(hframes), texture.get_height()) * scale


func _process(delta: float) -> void:
	_t += delta
	var step := 1.0 / _fps
	while _t >= step:
		_t -= step
		if _poses and not loop and frame == hframes - 1:
			set_process(false)
			anim_finished.emit()
			return
		frame = (frame + 1) % hframes
