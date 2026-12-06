extends RefCounted
## The shapes the model made (M9, workshop.gd), used in the world: a place's feature whose words
## name a kept shape ("tent_2" and the tent made for "tents") is built as that shape instead of
## its stand-in, scaled to fit the stand-in's footprint, so the layout doesn't change. The game
## hands over the world's kept shapes (use()); building a place asks for_id(). Only when a place
## is built, so a stand-in never changes in front of you: a shape made after a place was built
## is there the next time it's built (going back). A thing the storyteller designed (M11,
## stand_in_designs.gd) comes first: design_for() and build_design().
##
##   MadeShapes.use(store.data.get("shapes", {}))
##   var obj := MadeShapes.for_id("ruined_tower")   # "" if there's none

const ObjMesh = preload("res://scripts/mesh/obj_mesh.gd")
const Workshop = preload("res://scripts/mesh/workshop.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const PartBuilder = preload("res://scripts/make/part_builder.gd")

## How much taller than its stand-in a shape may be: a tower stood in for by a hut is a tower,
## but nothing gets wider or deeper than the space laid out for it.
const TALLER := 3.0
## The widest or deepest a designed thing's own footprint may be, in metres: a place is about 84 m
## across (Layout.REACH), and a castle at its usual 60 m would fill it.
const WIDEST := 26.0
## A colour like the kit's weathered wood, until shapes get materials of their own.
const COLOUR := Color(0.55, 0.45, 0.33)

## {words: {"obj", ...}}: the world's kept shapes (WorldStore's "shapes").
static var kept := {}
## {words: design}: the things the storyteller designed (WorldStore's "designs").
static var designs := {}


static func use(shapes: Dictionary) -> void:
	kept = shapes


## The kept shape for a feature's id ("ruined_tower_1"): its words, or failing that its last
## word ("market_tent" finds "tent"). "" if there's none.
static func for_id(id: String) -> String:
	var words := _words_in(id, kept)
	return "" if words == "" else str(kept[words].get("obj", ""))


## The storyteller's design for a feature's id, found the same way; {} if there's none.
static func design_for(id: String) -> Dictionary:
	var words := _words_in(id, designs)
	return {} if words == "" or str(designs[words].get("family", "")) == "not_a_thing" else designs[words]


## The words in an id that name something kept in from: all of them, or the last.
static func _words_in(id: String, from: Dictionary) -> String:
	if from.is_empty():
		return ""
	var words := Workshop.design_words(id.replace("_", " "))
	if words == "":
		return ""
	if from.has(words):
		return words
	var last := words.get_slice(" ", words.get_slice_count(" ") - 1)
	return last if from.has(last) else ""


## The footprint a designed feature is laid out and built in: its own (`foot_m`, measured at its
## usual size when it was designed: a castle, not the hut that stood in for it), at most WIDEST
## across; else the stand-in's (designs from before foot_m, and shapes).
static func foot_for(design: Dictionary, foot: Dictionary) -> Dictionary:
	var own = design.get("foot_m", null)
	if not own is Array or (own as Array).size() != 3:
		return foot
	var wide := maxf(float(own[0]), float(own[1]))
	var k := minf(1.0, WIDEST / wide) if wide > 0.0 else 1.0
	return {"size": [maxf(0.3, float(own[0]) * k), maxf(0.3, float(own[1]) * k)], "centre": [0.0, 0.0], "height": maxf(0.3, float(own[2]) * k)}


## A design's own footprint at size_m, [width, depth, height] in metres, for foot_for (kept in
## the design as foot_m when it's made).
static func measure_design(design: Dictionary, size_m: float) -> Array:
	var thing := PartBuilder.build(design, size_m, false)
	var box := PartBuilder.extent(thing)
	thing.free()
	return [snappedf(box.size.x, 0.01), snappedf(box.size.z, 0.01), snappedf(box.size.y, 0.01)]


## A design built its own size (things passed on the way, scenery.gd): an empty node if there's
## no design. lifted false: not raised by its aloft_m (it's placed in the air already).
static func build_design_sized(design: Dictionary, size_m: float, lifted := true) -> Node3D:
	if design.is_empty():
		return Node3D.new()
	var node := PartBuilder.build(design, size_m, lifted)
	node.set_meta("made_shape", true)
	return node


## A design built to fit a footprint, like build(): within its width and depth, up to TALLER
## times its height, stood on the ground in its middle.
static func build_design(design: Dictionary, foot: Dictionary) -> Node3D:
	var thing := PartBuilder.build(design, 1.0, false)
	var box := PartBuilder.extent(thing)
	var size: Array = foot.get("size", [1.0, 1.0])
	var height := float(foot.get("height", 2.0))
	var fit := minf(minf(float(size[0]) / maxf(box.size.x, 0.0001), float(size[1]) / maxf(box.size.z, 0.0001)), height * TALLER / maxf(box.size.y, 0.0001))
	thing.scale = Vector3.ONE * fit
	var centre: Array = foot.get("centre", [0.0, 0.0])
	# Fitted on the ground, then raised if it flies (an airship moored over the inn).
	thing.position = Vector3(float(centre[0]), clampf(float(design.get("aloft_m", 0.0)), 0.0, 200.0), float(centre[1]))
	var node := Node3D.new()
	node.add_child(thing)
	node.set_meta("made_shape", true)
	return node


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
