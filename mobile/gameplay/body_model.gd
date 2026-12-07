class_name BodyModel
extends RefCounted
## What is inside the slime, and what that does to its body. Pure logic, no
## drawing: the Slime scene reads this and shows it.
##
## Rules of the body (all numbers in data/rules.json, item stats in data/items.json):
## - every item has a volume (the slime swells) and a weight (it sinks inside
##   and slows the slime down);
## - inside, items sort themselves by weight: heavy at the bottom, light on top;
## - spitting releases the item on top (the lightest);
## - items that touch can combine (recipes), after a short wobble;
## - the body grows in volume, never in strength.

signal changed
signal combined(recipe_id: String, result: String)

var contents: Array[String] = []
var items: Dictionary = {}
var recipes: Array = []
var combine_progress := 0.0
var _combining := {}


func setup(item_defs: Dictionary, recipe_list: Array) -> void:
	items = item_defs
	recipes = recipe_list


func stat(id: String, key: String, default: float = 0.0) -> float:
	return float(items.get(id, {}).get(key, default))


func volume() -> float:
	var v := 0.0
	for id in contents:
		v += stat(id, "volume")
	return Hooks.filter("body.volume", v, {"contents": contents})


func weight() -> float:
	var w := 0.0
	for id in contents:
		w += stat(id, "weight")
	return Hooks.filter("body.weight", w, {"contents": contents})


func capacity() -> float:
	return Rules.num("body.capacity")


func can_absorb(id: String) -> bool:
	return items.has(id) and volume() + stat(id, "volume") <= capacity() + 0.001


func absorb(id: String) -> bool:
	if not can_absorb(id):
		return false
	contents.append(id)
	changed.emit()
	Hooks.emit("body.absorbed", {"id": id})
	return true


## Bottom first: heaviest at index 0. Ties keep the order they went in.
func ordered() -> Array[String]:
	var idx: Array = range(contents.size())
	idx.sort_custom(func(a, b):
		var wa := stat(contents[a], "weight")
		var wb := stat(contents[b], "weight")
		return wa > wb if wa != wb else a < b)
	var out: Array[String] = []
	for i in idx:
		out.append(contents[i])
	return out


func top() -> String:
	var o := ordered()
	return o[o.size() - 1] if not o.is_empty() else ""


func release_top() -> String:
	var id := top()
	if id == "":
		return ""
	contents.remove_at(contents.rfind(id))
	combine_progress = 0.0
	changed.emit()
	Hooks.emit("body.released", {"id": id})
	return id


func remove(id: String) -> bool:
	var i := contents.rfind(id)
	if i < 0:
		return false
	contents.remove_at(i)
	changed.emit()
	return true


func count(id: String) -> int:
	return contents.count(id)


func has_tag(tag: String) -> bool:
	for id in contents:
		if tag in items.get(id, {}).get("tags", []):
			return true
	return false


## The first recipe whose ingredients are all inside, or {}.
func ready_recipe() -> Dictionary:
	for r in recipes:
		var ok := true
		var needs: Dictionary = r.get("needs", {})
		for id in needs.keys():
			if count(id) < int(needs[id]):
				ok = false
				break
		if ok:
			return r
	return {}


## Advance combinations. Returns the progress 0..1 of the one cooking (for the wobble).
func update(dt: float) -> float:
	var r := ready_recipe()
	if r.is_empty():
		combine_progress = 0.0
		return 0.0
	combine_progress += dt
	var secs := float(r.get("seconds", 1.0))
	if combine_progress < secs:
		return combine_progress / secs
	var needs: Dictionary = r.get("needs", {})
	for id in needs.keys():
		for i in int(needs[id]):
			contents.remove_at(contents.rfind(id))
	contents.append(str(r.get("makes", "")))
	combine_progress = 0.0
	changed.emit()
	combined.emit(str(r.get("id", "")), str(r.get("makes", "")))
	Hooks.emit("body.combined", {"recipe": r.get("id", ""), "result": r.get("makes", "")})
	return 0.0


func speed() -> float:
	return Rules.num("body.speed") / (1.0 + weight() * Rules.num("body.weight_slowdown"))


func radius() -> float:
	return Rules.num("body.radius") + sqrt(volume()) * Rules.num("body.radius_per_volume")


func fits_under(max_volume: float) -> bool:
	return volume() <= max_volume + 0.001
