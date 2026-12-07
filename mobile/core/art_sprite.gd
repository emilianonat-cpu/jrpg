class_name ArtSprite
extends Sprite2D
## A sprite whose image comes from the art pack by id.
## Manifest keys: file, frames (horizontal strip), fps, offset [x,y], scale.
## In style G1 the mobs' world "boils": 3 frames of the same drawing with
## slightly different lines. Set still = true for things that must not boil
## (the Heroes already have 1 frame; a Ricalco uses the same drawing, still).

var art_id := ""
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
	hframes = maxi(1, int(e.get("frames", 1)))
	frame = randi() % hframes if not still else 0
	_fps = float(e.get("fps", 0))
	_t = randf() / maxf(_fps, 1.0)
	var sc := float(e.get("scale", 1.0))
	scale = Vector2(sc, sc)
	if e.has("offset"):
		var o: Array = e.offset
		offset = Vector2(float(o[0]), float(o[1]))
	elif bottom and texture:
		offset = Vector2(0, -texture.get_height() * 0.5)
	set_process(hframes > 1 and _fps > 0.0 and not still)


func size() -> Vector2:
	if texture == null:
		return Vector2(40, 40)
	return Vector2(texture.get_width() / float(hframes), texture.get_height()) * scale


func _process(delta: float) -> void:
	_t += delta
	var step := 1.0 / _fps
	while _t >= step:
		_t -= step
		frame = (frame + 1) % hframes
