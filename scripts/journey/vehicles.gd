extends RefCounted
# gdlint: disable=max-line-length
## What the traveller rides in, round the camera: nothing by road (you're up on the carriage's seat,
## looking past the horses), a boat's bow by river or sea, and by rail a carriage's inside, with
## big windows down both sides and across the front, so the world goes past and the next place
## shows through the glass. Built from plain boxes (the kit has no train or boat inside), in the
## vehicle's own space: the way ahead is -z, the floor of the way (water or rails) at y 0.

const Builder = preload("res://scripts/build/builder.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const Route = preload("res://scripts/journey/route.gd")

const WOOD := Color(0.36, 0.22, 0.13)
const DARK_WOOD := Color(0.24, 0.15, 0.09)
const SEAT := Color(0.38, 0.12, 0.1)
const CEILING := Color(0.42, 0.33, 0.24)
## The carriage's inside, round the traveller in a seat by the right-hand window: its walls (x),
## its floor and ceiling above the rails, the windows' sill and top, and how far it reaches ahead
## of and behind the traveller.
const CAR := {"left": -2.15, "right": 0.65, "floor": 1.1, "ceiling": 3.5, "sill": 1.6, "head": 3.2, "front": -4.6, "back": 3.0}


## The vehicle for a mode (an empty node by road).
static func make(mode: String, catalogue: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Vehicle_" + mode
	if mode == "rail":
		root.add_child(_carriage())
	elif Route.WET.has(mode):
		var boat := Builder.make(Catalogue.find(catalogue, "rowing_boat"), 1, 0)
		# The bow ahead and below, the traveller at the stern.
		boat.position = Vector3(0, Route.WATER_LEVEL + 0.05, -1.5)
		boat.rotation_degrees.y = 180.0
		boat.scale = Vector3(1.4, 1.6, 1.4)
		root.add_child(boat)
	return root


## A railway carriage's inside from boxes: floor, the walls below the windows, pillars between
## them, the frame above, the ceiling, and the seats across the aisle.
static func _carriage() -> Node3D:
	var car := Node3D.new()
	car.name = "Carriage"
	var left: float = CAR["left"]
	var right: float = CAR["right"]
	var floor_y: float = CAR["floor"]
	var front: float = CAR["front"]
	var back: float = CAR["back"]
	var length := back - front
	var mid := (front + back) / 2.0
	var middle := (left + right) / 2.0
	var width := right - left
	_box(car, Vector3(width, 0.1, length), Vector3(middle, floor_y, mid), DARK_WOOD)
	_box(car, Vector3(width + 0.2, 0.08, length), Vector3(middle, CAR["ceiling"], mid), CEILING)
	for x in [left, right]:
		var side := signf(x - middle)
		_box(car, Vector3(0.1, CAR["sill"] - floor_y, length), Vector3(x, (floor_y + CAR["sill"]) / 2.0, mid), WOOD)
		_box(car, Vector3(0.1, CAR["ceiling"] - CAR["head"], length), Vector3(x, (CAR["head"] + CAR["ceiling"]) / 2.0, mid), WOOD)
		_box(car, Vector3(0.16, 0.06, length), Vector3(x - side * 0.05, CAR["sill"], mid), DARK_WOOD)
		var z := front
		while z <= back + 0.01:
			_box(car, Vector3(0.12, CAR["head"] - CAR["sill"], 0.12), Vector3(x, (CAR["sill"] + CAR["head"]) / 2.0, z), DARK_WOOD)
			z += 2.3
	# Seats across the aisle, facing forward.
	var z_seat := front + 1.0
	while z_seat < back:
		_seat(car, Vector3(left + 0.6, floor_y, z_seat))
		z_seat += 1.9
	# The front: a low wall under a wide window, and the frame over it.
	_box(car, Vector3(width, CAR["sill"] - floor_y, 0.1), Vector3(middle, (floor_y + CAR["sill"]) / 2.0, front), WOOD)
	_box(car, Vector3(width, CAR["ceiling"] - CAR["head"], 0.1), Vector3(middle, (CAR["head"] + CAR["ceiling"]) / 2.0, front), WOOD)
	_box(car, Vector3(width, CAR["ceiling"] - floor_y, 0.1), Vector3(middle, (floor_y + CAR["ceiling"]) / 2.0, back), WOOD)
	return car


## A seat facing forward: its cushion, its back (behind it), and the box under it.
static func _seat(car: Node3D, at: Vector3) -> void:
	_box(car, Vector3(0.9, 0.12, 0.55), at + Vector3(0, 0.5, 0), SEAT)
	_box(car, Vector3(0.9, 0.55, 0.12), at + Vector3(0, 0.82, 0.3), SEAT)
	_box(car, Vector3(0.9, 0.45, 0.5), at + Vector3(0, 0.22, 0), DARK_WOOD)


static func _box(parent: Node3D, size: Vector3, at: Vector3, colour: Color) -> void:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	box.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	box.material_override = material
	box.position = at
	parent.add_child(box)
