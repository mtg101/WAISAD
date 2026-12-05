extends RefCounted
## The shapes the model made (M9, workshop.gd), used in the world: a place's feature whose words
## name a kept shape ("tent_2" and the tent made for "tents") is built as that shape instead of
## its stand-in, scaled to fit the stand-in's footprint, so the layout doesn't change. The game
## hands over the world's kept shapes (use()); building a place asks for_id(). Only when a place
## is built, so a stand-in never changes in front of you: a shape made after a place was built
## is there the next time it's built (going back).
##
##   MadeShapes.use(store.data.get("shapes", {}))
##   var obj := MadeShapes.for_id("ruined_tower")   # "" if there's none

const ObjMesh = preload("res://scripts/mesh/obj_mesh.gd")
const Workshop = preload("res://scripts/mesh/workshop.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## How much taller than its stand-in a shape may be: a tower stood in for by a hut is a tower,
## but nothing gets wider or deeper than the space laid out for it.
const TALLER := 3.0
## A colour like the kit's weathered wood, until shapes get materials of their own.
const COLOUR := Color(0.55, 0.45, 0.33)

## {words: {"obj", ...}}: the world's kept shapes (WorldStore's "shapes").
static var kept := {}


static func use(shapes: Dictionary) -> void:
	kept = shapes


## The kept shape for a feature's id ("ruined_tower_1"): its words, or failing that its last
## word ("market_tent" finds "tent"). "" if there's none.
static func for_id(id: String) -> String:
	if kept.is_empty():
		return ""
	var words := Workshop.worth(id.replace("_", " "))
	if words == "":
		return ""
	if kept.has(words):
		return str(kept[words].get("obj", ""))
	var last := words.get_slice(" ", words.get_slice_count(" ") - 1)
	if kept.has(last):
		return str(kept[last].get("obj", ""))
	return ""


## The shape built to fit a footprint (footprint.gd: "size" [w, d], "centre" [x, z], "height"):
## as big as it can be within its width and depth, and up to TALLER times its height, stood on
## the ground in its middle.
static func build(obj: String, foot: Dictionary) -> Node3D:
	var shape := ObjMesh.parse(obj)
	var box := ObjMesh.bounds(shape)
	var size: Array = foot.get("size", [1.0, 1.0])
	var height := float(foot.get("height", 2.0))
	var fit := minf(minf(float(size[0]) / maxf(box.size.x, 0.0001), float(size[1]) / maxf(box.size.z, 0.0001)), height * TALLER / maxf(box.size.y, 0.0001))
	var biggest := maxf(maxf(box.size.x, box.size.y), box.size.z) * fit
	var mesh := MeshInstance3D.new()
	mesh.name = "Shape"
	mesh.mesh = ObjMesh.to_mesh(shape, biggest, COLOUR)
	var centre: Array = foot.get("centre", [0.0, 0.0])
	mesh.position = Vector3(float(centre[0]), 0.0, float(centre[1]))
	var node := Node3D.new()
	node.add_child(mesh)
	node.set_meta("made_shape", true)
	return node
