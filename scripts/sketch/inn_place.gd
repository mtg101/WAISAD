extends RefCounted
# gdlint: disable=max-line-length
## The inn narration's place, built by hand from the kit ("As night approached the carriage pulled
## into an inn, just as the rain started to fall"): the inn and its stable by a road, a brick yard
## with the wagon, barrels, a bench, fences and trees. Until M4 builds places from narration, this
## is what the look scene and the console show.
## Its lanterns and lit windows are in the "lamps" group, so the time of day turns them up and down.

const Builder = preload("res://scripts/build/builder.gd")
const House = preload("res://scripts/build/house.gd")

## Where to stand to see it: from the road, looking at the inn's front and the stable beyond.
const EYE := Vector3(-12, 1.7, 19)
const LOOK_AT := Vector3(4, 2.6, 0)


static func build() -> Node3D:
	var place := Node3D.new()
	place.name = "InnPlace"
	_ground(place)
	var inn := House.build(Builder.recipe("inn"))
	inn.name = "Inn"
	place.add_child(inn)
	var stable := House.build(Builder.recipe("stable"))
	stable.name = "Stable"
	stable.position = Vector3(9.5, 0, -1)
	place.add_child(stable)
	_yard(place)
	_props(place)
	_trees(place)
	for storey in [1.4, 4.4]:
		inn.add_child(lamp(Vector3(0, storey, 1.0), Color(1.0, 0.65, 0.35), 3.0, 7.0))
	return place


## A light that the time of day turns up and down.
static func lamp(at: Vector3, colour: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = colour
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	light.set_meta("energy", energy)
	light.add_to_group("lamps", true)
	return light


static func _put(place: Node3D, short: String, at: Vector3, turn_degrees := 0.0) -> Node3D:
	var thing := Builder.piece(short)
	thing.position = at
	thing.rotation_degrees.y = turn_degrees
	place.add_child(thing, true)
	return thing


static func _ground(place: Node3D) -> void:
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.36, 0.44, 0.22)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(600, 600)
	ground.mesh = plane
	ground.material_override = grass
	ground.name = "Ground"
	place.add_child(ground)
	var dirt := StandardMaterial3D.new()
	dirt.albedo_color = Color(0.45, 0.37, 0.27)
	var road := MeshInstance3D.new()
	var strip := PlaneMesh.new()
	strip.size = Vector2(300, 4.5)
	road.mesh = strip
	road.material_override = dirt
	road.position = Vector3(0, 0.02, 8.5)
	road.name = "Road"
	place.add_child(road)


static func _yard(place: Node3D) -> void:
	for x in [5.0, 7.0]:
		for z in [-3.0, -1.0, 1.0, 3.0, 5.0]:
			_put(place, "village/Floor_UnevenBrick", Vector3(x, 0.03, z))
	for z in [3.0, 5.0]:
		for x in [9.0, 11.0]:
			_put(place, "village/Floor_UnevenBrick", Vector3(x, 0.03, z))


static func _props(place: Node3D) -> void:
	_put(place, "village/Prop_Wagon", Vector3(6.2, 0, 3.0), -20)
	_put(place, "props/Barrel", Vector3(1.9, 0, 4.7))
	_put(place, "props/Barrel_Apples", Vector3(2.8, 0, 4.9))
	_put(place, "props/FarmCrate_Empty", Vector3(-2.6, 0, 4.8), 15)
	_put(place, "props/Bench", Vector3(-1.8, 0, 5.0))
	for x in [-1.6, 1.6]:
		var lantern := _put(place, "props/Lantern_Wall", Vector3(x, 2.4, 4.15))
		lantern.add_child(lamp(Vector3(0, 0, 0.4), Color(1.0, 0.7, 0.4), 2.0, 6.0))
	for x in [-10.0, -8.0, -6.0, -4.0, 13.0, 15.0, 17.0]:
		_put(place, "village/Prop_WoodenFence_Single", Vector3(x, 0, 6.2))


static func _trees(place: Node3D) -> void:
	var trees := [
		["CommonTree_1", Vector3(-6, 0, -7), 0.0], ["CommonTree_3", Vector3(2, 0, -11), 40.0],
		["CommonTree_2", Vector3(15, 0, -6), 10.0], ["Pine_2", Vector3(-12, 0, -3), 0.0],
		["Pine_4", Vector3(20, 0, -12), 0.0], ["CommonTree_4", Vector3(-17, 0, 16), 70.0],
		["CommonTree_5", Vector3(-26, 0, 3), 0.0], ["Pine_1", Vector3(9, 0, -14), 0.0],
	]
	for tree in trees:
		_put(place, "nature/" + tree[0], tree[1], tree[2])
	for at in [Vector3(-4.5, 0, 5.5), Vector3(-9, 0, 4), Vector3(13, 0, 4.5), Vector3(-17, 0, 6.5)]:
		_put(place, "nature/Bush_Common_Flowers", at)
	for at in [Vector3(-12, 0, 11), Vector3(-7, 0, 12), Vector3(4, 0, 12), Vector3(-18, 0, 10)]:
		_put(place, "nature/Grass_Common_Tall", at)
