extends Node3D
## What the traveller rides in, under the camera (seen from behind and above): built from the design
## for the answer's own `riding` words ("in a horse-drawn carriage", "aboard a barge"; on foot, the
## traveller themselves), its made shape once there is one, a block till it's designed. Static: it
## doesn't move its parts, so a walker is a figure standing still for now.
##
##   vehicle.show_for(words, designs, said)   # built again for these words, with the designs there are now,
##                                            # at the answer's riding_size_m (width, depth, height) if it gives one
##   vehicle.span                       # its length (x, front to back), height and width, in metres
##
## The ride places it on the way and puts the camera behind it (SceneRide.step). What it is stays
## in the model's words: they're only the key to its design (golden rule 3).

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## Till it's designed: a plain block about a cart's size (length, height, width), so something's
## there at once without saying what.
const BLOCK := Vector3(4.0, 2.0, 2.0)
const BLOCK_COLOUR := "#8a8378"

var words := ""
var span := BLOCK
## The answer's size for it (width, depth, height; zero when it gives none): from draft 37.
var said := Vector3.ZERO


## Built again for these words (the ride's words, as the answer says them), from their design.
func show_for(ride_words: String, designs: Dictionary, size_said := Vector3.ZERO) -> void:
	words = ride_words
	said = size_said
	for child in get_children():
		remove_child(child)
		child.free()
	var design: Dictionary = designs.get(words, {}) if designs.get(words, {}) is Dictionary else {}
	var shape := build(design, said)
	shape.name = "Ride"
	add_child(shape)
	span = SceneDrawer.extent_of(shape).size * shape.scale
	RunLog.write("ride_shown", {"riding": words, "span_m": [snappedf(span.x, 0.1), snappedf(span.y, 0.1), snappedf(span.z, 0.1)],
		"as": "made" if design.has("made") else ("stand-in" if design.has("stand_in") else ("design" if design.has("parts") else "block"))})


## The ride's shape from its design, standing on the ground, its front towards +x: its parts, or its
## made shape (or a like thing's standing in); a block till it's designed. Fitted side by side to the
## size the answer says (as a thing is: the designer, with only the words, drew a carriage 7.6 m
## wide and a mule 40 m wide); with none, at the design's size, since a made shape has none of its own.
static func build(design: Dictionary, size_said := Vector3.ZERO) -> Node3D:
	var made := str(design.get("made", design.get("stand_in", "")))
	var parts := design.duplicate()
	parts.erase("made")
	parts.erase("stand_in")
	var designed: bool = parts.get("parts", []) is Array and not (parts.get("parts", []) as Array).is_empty()
	var has_made := made != "" and SceneDrawer._made_mesh(made) != null
	if size_said != Vector3.ZERO:
		# Sized by the answer, a made shape needn't wait for its design.
		var fitted := SceneDrawer.build_design({"made": made} if has_made else (parts if designed else _block()))
		if has_made:
			lengthwise(fitted, Vector3(size_said.y, size_said.z, size_said.x))
		SceneDrawer._fit(fitted, size_said)
		return fitted
	if not designed:
		return SceneDrawer.build_design(_block())
	var shape := SceneDrawer.build_design(parts)
	if not has_made:
		return shape
	var sized := SceneDrawer.extent_of(shape).size
	shape.free()
	shape = SceneDrawer.build_design({"made": made})
	lengthwise(shape, sized)
	var own := SceneDrawer.extent_of(shape).size
	shape.scale = Vector3.ONE * maxf(sized.x, maxf(sized.y, sized.z)) / maxf(0.01, maxf(own.x, maxf(own.y, own.z)))
	return shape


## A shape made from a picture has no front of its own (TripoSR's is wherever the picture's side
## fell): turned a quarter so its long side lies the way `along` (length x, height, width z) says,
## so a boat 4 m long and 1.6 wide isn't fitted crossways, squashed fat (the first playtest's boat).
static func lengthwise(shape: Node3D, along: Vector3) -> void:
	var own := SceneDrawer.extent_of(shape).size
	var crossways := (own.z > own.x * 1.15 and along.x > along.z * 1.15) or (own.x > own.z * 1.15 and along.z > along.x * 1.15)
	if not crossways:
		return
	for child in shape.get_children():
		if child is Node3D:
			(child as Node3D).transform = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO) * (child as Node3D).transform


static func _block() -> Dictionary:
	return {"parts": [{"shape": "box", "size_m": [BLOCK.x, BLOCK.y, BLOCK.z], "at_m": [0, 0, 0], "colour": BLOCK_COLOUR}]}
