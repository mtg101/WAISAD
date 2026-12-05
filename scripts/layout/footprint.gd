extends RefCounted
# gdlint: disable=max-line-length
## A catalogue thing's footprint, worked out from what it builds: its size on the ground (width
## along its own x, depth along z), where that sits relative to its origin, and its height. Things
## face +z (a house's door is on its +z side). Houses also give their walls' size (the roof
## overhangs them), for lanterns on the front wall.
##
## A footprint: {"size": [w, d], "centre": [x, z], "height": h, "walls": [half_w, half_d] (houses)}.
## Measured once per thing and variant, and saved in assets/footprints.json, so laying out a place
## doesn't have to load every model (that took seconds). The golden tests check the file still
## matches what's measured; tools/run_tests.py --golden saves it afresh. Where there's nothing in
## the file and nothing to measure (the kit's models aren't there), a small default by kind.

const Builder = preload("res://scripts/build/builder.gd")
const House = preload("res://scripts/build/house.gd")

const FILE := "res://assets/footprints.json"
const DEFAULTS := {"building": [6.0, 6.0], "ground": [6.0, 6.0], "structure": [3.0, 3.0], "prop": [1.2, 1.2], "foliage": [1.5, 1.5]}

static var _kept := {}
static var _loaded := false


## The footprint of a catalogue entry's variant: from the file if it's there, else measured.
static func of(entry: Dictionary, variant: int) -> Dictionary:
	if not _loaded:
		_loaded = true
		var saved = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
		if saved is Dictionary:
			_kept = saved
	var key := "%s:%d" % [entry.get("id", ""), variant]
	if _kept.has(key):
		return _kept[key]
	var out := measure(entry, variant)
	_kept[key] = out
	return out


## Every entry and variant in the catalogue, measured: what assets/footprints.json holds.
static func measure_all(catalogue: Dictionary) -> Dictionary:
	var out := {}
	for entry in catalogue.get("assets", []):
		for variant in Builder.variants(entry):
			out["%s:%d" % [entry["id"], variant]] = measure(entry, variant)
	return out


## Builds the thing and measures it.
static func measure(entry: Dictionary, variant: int) -> Dictionary:
	var node := Builder.make(entry, 0, variant)
	var box := bounds(node)
	node.free()
	var out := {}
	if box.size == Vector3.ZERO:
		var size: Array = DEFAULTS.get(str(entry.get("kind", "prop")), [1.0, 1.0])
		out = {"size": size, "centre": [0.0, 0.0], "height": 2.0}
	else:
		out = {
			"size": [snappedf(box.size.x, 0.01), snappedf(box.size.z, 0.01)],
			"centre": [snappedf(box.get_center().x, 0.01), snappedf(box.get_center().z, 0.01)],
			"height": snappedf(box.end.y, 0.01),
		}
	var recipe := Builder.recipe_of(entry, variant)
	if str(recipe.get("type", "")) == "house":
		var half := House.half_size(recipe)
		out["walls"] = [half.x, half.y]
		out["chimney"] = bool(recipe.get("chimney", false))
	return out


## The bounding box of every mesh under a node, in the node's own space (lights and labels left out).
static func bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for each in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := each as MeshInstance3D
		if mesh.mesh == null:
			continue
		var to_root := Transform3D.IDENTITY
		var walk: Node = mesh
		while walk != node and walk is Node3D:
			to_root = (walk as Node3D).transform * to_root
			walk = walk.get_parent()
		var piece := to_root * mesh.get_aabb()
		box = piece if first else box.merge(piece)
		first = false
	return box
