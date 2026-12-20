extends Node
## Each thing's words shown above it (X on the pad, F3 on the keyboard, turns them on and off), so in
## a busy scene you can tell which thing is meant to be which. A child of the game: it looks over
## the ride's scenes a few times a second, giving each piece of each thing drawn (a "Made" node's
## `placed`) a label above its top, and shows those within NEAR of the camera. Scattered things aren't named:
## they lie all over their ground.

const SceneRide = preload("res://scripts/scene/scene_ride.gd")

## Names further from the camera than this (m) aren't shown: far off, they'd crowd the sky.
const NEAR := 150.0
## How often the scenes are looked over (s): new things and things drawn again get their names.
const EVERY := 0.25

var ride: SceneRide
var shown := false
var _due := 0.0


func _ready() -> void:
	if ride == null and get_parent().get("ride") is SceneRide:
		ride = get_parent().ride  # a child of the game


func toggle() -> void:
	shown = not shown
	_due = 0.0
	if not shown:
		for label in labels():
			label.visible = false


func _process(delta: float) -> void:
	_due -= delta
	if not shown or ride == null or _due > 0.0:
		return
	_due = EVERY
	var eye := ride.camera.global_position
	for thing in _things():
		if not thing.has_meta("named"):
			_name(thing)
	for label in labels():
		label.visible = label.global_position.distance_to(eye) < NEAR


## Every thing drawn in the ride's scenes (each "Made" node's `placed`).
func _things() -> Array[Node3D]:
	var found: Array[Node3D] = []
	if ride == null:
		return found
	for scene in ride.scenes:
		var made := (scene["node"] as Node).get_node_or_null("Made")
		if made == null:
			continue
		for thing in made.get_meta("placed", []):
			if is_instance_valid(thing):
				found.append(thing)
	return found


## Every name made so far.
func labels() -> Array[Label3D]:
	var found: Array[Label3D] = []
	for thing in _things():
		for label in thing.find_children("Name*", "Label3D", false, false):
			found.append(label)
	return found


## A name over each piece of the thing (a thing's node stands at its scene's start, its pieces
## placed out from it: three cottages are three pieces), a little above the piece's top, facing
## the camera, always in front, the same size near or far.
static func _name(thing: Node3D) -> void:
	thing.set_meta("named", true)
	for piece in thing.get_children():
		if not (piece is Node3D) or piece is Label3D:
			continue
		var box := _box(piece)
		if box.size == Vector3.ZERO:
			continue
		var label := Label3D.new()
		label.name = "Name"
		label.text = str(thing.get_meta("what", ""))
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.fixed_size = true
		label.pixel_size = 0.0012
		label.font_size = 28
		label.outline_size = 10
		label.modulate = Color(1, 1, 0.85)
		# Over the piece's top, in the thing's own space (which undoes its growing in from nothing).
		var centre := box.get_center()
		label.position = thing.to_local(Vector3(centre.x, box.end.y, centre.z)) + Vector3.UP * 0.6
		thing.add_child(label, true)


## The piece's meshes' box, in the world (empty if it has none).
static func _box(piece: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var meshes := piece.find_children("*", "MeshInstance3D", true, false)
	if piece is MeshInstance3D:
		meshes.append(piece)
	for mesh in meshes:
		var each: AABB = (mesh as MeshInstance3D).global_transform * (mesh as MeshInstance3D).get_aabb()
		box = each if first else box.merge(each)
		first = false
	return box
