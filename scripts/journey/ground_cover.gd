extends RefCounted
# gdlint: disable=max-line-length
## A carpet of small things on the ground near the way (M8): grass tufts, clover, flowers, pebbles,
## ferns and mushrooms (the kit's fallen petals looked like purple arrows, so they're left out), a thousand or so to a piece, by its scenery. They're drawn as copies
## of a few models (one MultiMesh each), which a graphics card draws far faster than as many
## separate things, cast no shadows, and fade out by 80 m, where they'd be too small to see.
##
## prepare() loads and paints the models once, on the main thread; build() then works on a worker
## thread (it only reads them). Where things go is seeded by the piece, so the same piece gets the
## same carpet. Scenery.build_ground() calls it, with Scenery's own check for free ground.

const Builder = preload("res://scripts/build/builder.gd")
const Painterly = preload("res://scripts/look/painterly.gd")
const Route = preload("res://scripts/journey/route.gd")
const SeededRng = preload("res://scripts/util/seeded_rng.gd")
const Terrain = preload("res://scripts/layout/terrain.gd")

## Each kind of thing: its models, and how big ([least, most] times the model's own size).
const KINDS := {
	"tuft": {"models": ["nature/Grass_Common_Short"], "scale": [0.45, 0.8]},
	"wisp": {"models": ["nature/Grass_Wispy_Short"], "scale": [0.4, 0.7]},
	"clover": {"models": ["nature/Clover_1"], "scale": [0.45, 0.75]},
	"flower": {"models": ["nature/Flower_3_Single", "nature/Flower_4_Single"], "scale": [0.18, 0.3]},
	"pebble": {"models": ["nature/Pebble_Round_1", "nature/Pebble_Round_3", "nature/Pebble_Square_2"], "scale": [0.5, 1.2]},
	"fern": {"models": ["nature/Fern_1"], "scale": [0.3, 0.5]},
	"mushroom": {"models": ["nature/Mushroom_Common"], "scale": [0.35, 0.6]},
}
## How many of each, per 100 m² near the way, by scenery.
const CARPET := {
	"meadow": {"tuft": 12.0, "wisp": 3.0, "clover": 4.0, "flower": 1.2, "pebble": 1.0},
	"fields": {"tuft": 4.0, "clover": 1.0, "pebble": 1.5},
	"woods": {"tuft": 3.0, "fern": 1.2, "mushroom": 0.6, "pebble": 2.0},
	"hills": {"tuft": 10.0, "clover": 2.0, "pebble": 4.0},
	"moor": {"wisp": 8.0, "tuft": 2.0, "pebble": 5.0},
	"river_bank": {"tuft": 10.0, "wisp": 5.0, "clover": 2.0, "pebble": 2.0},
	"village_edge": {"tuft": 8.0, "clover": 4.0, "flower": 1.5, "pebble": 2.0},
}
## Things grow in clumps with gaps between, not evenly: each kind's own patches (noise this many
## per metre), and this many tries for each one kept, so the counts above stay about right.
const CLUMPS := 0.12
const TRIES := 2.2
## How far out from the way's edge the carpet goes, in metres.
const BAND := 24.0
## Past this distance from the camera they fade out (and the margin it fades over).
const SEEN := 80.0
const FADE := 15.0

## model -> [the painted mesh, the model's own transform for it].
static var _meshes := {}


## Loads and paints every model the carpet uses (main thread, once).
static func prepare() -> void:
	if not _meshes.is_empty():
		return
	for kind in KINDS:
		for model in KINDS[kind]["models"]:
			var node := Builder.piece(str(model))
			var found := node.find_children("*", "MeshInstance3D", true, false)
			if not found.is_empty():
				var instance := found[0] as MeshInstance3D
				var mesh := instance.mesh.duplicate() as Mesh
				for surface in mesh.get_surface_count():
					var original := instance.get_surface_override_material(surface)
					if original == null:
						original = mesh.surface_get_material(surface)
					if mesh is ArrayMesh and original != null:
						(mesh as ArrayMesh).surface_set_material(surface, Painterly.painted(original))
				_meshes[model] = [mesh, _to_root(instance)]
			node.free()


static func is_prepared() -> bool:
	return not _meshes.is_empty()


## Where each thing goes on a piece: {model: [Transform3D, ...]}. `open` says whether (s, lat) is
## free ground. Nothing at sea.
static func plan(piece: Dictionary, open: Callable) -> Dictionary:
	var out := {}
	var way := str(piece.get("mode", "road"))
	if way == "sea":
		return out
	var rng := SeededRng.make(int(piece["seed"]), "cover/%d" % int(piece["index"]))
	var half: float = Route.HALF[way]
	var length := float(piece["length"])
	var area := length * 2.0 * BAND
	var sceneries: Array = piece["scenery"]
	for scenery in sceneries:
		var carpet: Dictionary = CARPET.get(scenery, CARPET["meadow"])
		for kind in carpet:
			var count := int(float(carpet[kind]) * area / 100.0 / sceneries.size() * TRIES)
			var patches := Vector2(KINDS.keys().find(kind) * 37.0, 11.0)
			var models: Array = KINDS[kind]["models"]
			var sizes: Array = KINDS[kind]["scale"]
			for i in count:
				var s := rng.randf_range(0.0, length)
				var lat := (1.0 if rng.randf() < 0.5 else -1.0) * (half + 0.4 + rng.randf() * BAND)
				var model := str(models[rng.randi() % models.size()])
				var turn := rng.randf_range(0.0, TAU)
				var size := rng.randf_range(sizes[0], sizes[1])
				var keep := rng.randf()
				if not open.call(s, lat):
					continue
				var p := Route.spot(piece, s, lat)
				if keep > clampf(Terrain.noise(p * CLUMPS + patches) * 2.2 - 0.6, 0.0, 1.0):
					continue
				var at := Vector3(p.x, Route.height(piece, s, lat) - 0.02, p.y)
				if not out.has(model):
					out[model] = []
				out[model].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at))
	return out


## The carpet for a piece, as a node of MultiMeshes (null if prepare() hasn't run, or nothing fits).
static func build(piece: Dictionary, open: Callable) -> Node3D:
	if not is_prepared():
		return null
	var planned := plan(piece, open)
	if planned.is_empty():
		return null
	var root := Node3D.new()
	root.name = "Carpet"
	for model in planned:
		if not _meshes.has(model):
			continue
		var places: Array = planned[model]
		var own: Transform3D = _meshes[model][1]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _meshes[model][0]
		many.instance_count = places.size()
		for i in places.size():
			many.set_instance_transform(i, (places[i] as Transform3D) * own)
		var drawn := MultiMeshInstance3D.new()
		drawn.name = str(model).get_file()
		drawn.multimesh = many
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drawn.visibility_range_end = SEEN
		drawn.visibility_range_end_margin = FADE
		drawn.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		root.add_child(drawn)
	return root


## A node's transform relative to the top of its model (outside the tree, so no global_transform).
static func _to_root(node: Node3D) -> Transform3D:
	var out := node.transform
	var up := node.get_parent()
	while up != null and up.get_parent() != null and up is Node3D:
		out = (up as Node3D).transform * out
		up = up.get_parent()
	return out
