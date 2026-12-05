extends RefCounted
# gdlint: disable=max-line-length
## Makes the 3D thing for a catalogue entry from its "build":
## - {"model": "village/Prop_Wagon"}: one model from the kit;
## - {"model": ["nature/Pine_1", "nature/Pine_2"]}: one of several, picked by the seed;
## - {"recipe": "well"}: a recipe in assets/recipes/<name>.json, either a house ("type": "house",
##   built by house.gd) or parts ("type": "parts": kit pieces placed, turned and scaled, plus lights);
## - {"recipe": ["cottage", "cottage_b"]}: one of several recipes.
## Where there are several, the variant is given (the layout picks it) or picked by the seed.
## A model is named by its pack's short name and its file: village/, props/ or nature/.
##
## A parts recipe: {"type": "parts", "note": "...", "parts": [part, ...], "lights": [light, ...]}
##   part: {"model": "village/Corner_Exterior_Wood", "at": [x, y, z], "turn": degrees about y,
##          "tilt": [x, y, z] degrees (instead of turn), "scale": number or [x, y, z]}
##         or a ring: {"ring": "nature/Pebble_Round_1", "count": 8, "radius": 0.6, "at": [...], "scale": ...}
##   light: {"at": [x, y, z], "color": [r, g, b], "energy": 2.0, "range": 5.0}

const House = preload("res://scripts/build/house.gd")
const SeededRng = preload("res://scripts/util/seeded_rng.gd")

const PACKS := {
	"village": "res://assets/kit/quaternius/medieval_village/",
	"props": "res://assets/kit/quaternius/fantasy_props/",
	"nature": "res://assets/kit/quaternius/stylized_nature/",
}
const RECIPES := "res://assets/recipes/"


## "village/Prop_Wagon" -> its res:// path ("" if the pack's unknown).
static func model_path(short: String) -> String:
	var pack := short.get_slice("/", 0)
	return PACKS[pack] + short.get_slice("/", 1) + ".gltf" if PACKS.has(pack) else ""


static func recipe(name: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(RECIPES + name + ".json")
	var parsed = JSON.parse_string(text) if text != "" else null
	return parsed if parsed is Dictionary else {}


## The thing a catalogue entry builds, named for its id. variant: which of several models or
## recipes (-1: picked by the seed).
static func make(entry: Dictionary, world_seed := 0, variant := -1) -> Node3D:
	var id := str(entry.get("id", "thing"))
	var choices := _choices(entry)
	var pick := variant if variant >= 0 else SeededRng.make(world_seed, id).randi_range(0, maxi(choices.size() - 1, 0))
	var build: Dictionary = entry.get("build", {})
	var node: Node3D
	if choices.is_empty():
		node = Node3D.new()
	elif build.has("model"):
		node = piece(str(choices[pick % choices.size()]))
	else:
		var steps := recipe(str(choices[pick % choices.size()]))
		node = House.build(steps) if str(steps.get("type", "")) == "house" else parts(steps)
	node.name = id
	return node


## How many variants an entry has (models or recipes to choose from).
static func variants(entry: Dictionary) -> int:
	return maxi(_choices(entry).size(), 1)


## The recipe a variant of an entry uses ({} if it's a model).
static func recipe_of(entry: Dictionary, variant: int) -> Dictionary:
	var build: Dictionary = entry.get("build", {})
	if not build.has("recipe"):
		return {}
	var choices := _choices(entry)
	return recipe(str(choices[variant % choices.size()]))


static func _choices(entry: Dictionary) -> Array:
	var build: Dictionary = entry.get("build", {})
	for key in ["model", "recipe"]:
		if build.has(key):
			return build[key] if build[key] is Array else [build[key]]
	return []


static func parts(steps: Dictionary) -> Node3D:
	var root := Node3D.new()
	for part in steps.get("parts", []):
		if part.has("ring"):
			var count := int(part.get("count", 8))
			for i in count:
				var angle := TAU * i / count
				var stone := piece(str(part["ring"]))
				stone.position = _vec(part.get("at", [0, 0, 0])) + Vector3(cos(angle), 0, sin(angle)) * float(part.get("radius", 1.0))
				stone.rotation.y = angle
				stone.scale = _scale(part.get("scale", 1.0))
				root.add_child(stone, true)
			continue
		var thing := piece(str(part["model"]))
		thing.position = _vec(part.get("at", [0, 0, 0]))
		if part.has("tilt"):
			thing.rotation_degrees = _vec(part["tilt"])
		else:
			thing.rotation_degrees.y = float(part.get("turn", 0.0))
		thing.scale = _scale(part.get("scale", 1.0))
		root.add_child(thing, true)
	for spec in steps.get("lights", []):
		var light := OmniLight3D.new()
		light.position = _vec(spec.get("at", [0, 1, 0]))
		var c: Array = spec.get("color", [1.0, 0.7, 0.4])
		light.light_color = Color(c[0], c[1], c[2])
		light.light_energy = float(spec.get("energy", 2.0))
		light.omni_range = float(spec.get("range", 5.0))
		root.add_child(light, true)
	return root


## Everything wrong with the catalogue's builds: unknown models, missing recipes ([] if none).
static func problems(catalogue: Dictionary) -> Array:
	var out := []
	for entry in catalogue.get("assets", []):
		var id := str(entry.get("id", ""))
		var build: Dictionary = entry.get("build", {})
		if build.has("model"):
			for short in (build["model"] if build["model"] is Array else [build["model"]]):
				if not ResourceLoader.exists(model_path(str(short))):
					out.append("%s: no model %s" % [id, short])
		elif build.has("recipe"):
			for name in _choices(entry):
				var steps := recipe(str(name))
				if steps.is_empty():
					out.append("%s: no recipe %s" % [id, name])
				for short in _recipe_models(steps):
					if not ResourceLoader.exists(model_path(short)):
						out.append("%s: recipe %s uses %s, which doesn't exist" % [id, name, short])
		else:
			out.append("%s: nothing to build it from" % id)
	return out


static func _recipe_models(steps: Dictionary) -> Array:
	var out := []
	if str(steps.get("type", "")) == "house":
		for name in [steps.get("roof", ""), steps.get("gable", "")]:
			if str(name) != "":
				out.append("village/" + str(name))
		return out
	for part in steps.get("parts", []):
		out.append(str(part.get("ring", part.get("model", ""))))
	return out


## A kit model by its short name, e.g. "props/Barrel" (an empty node if it isn't there).
static func piece(short: String) -> Node3D:
	var scene = load(model_path(short)) if ResourceLoader.exists(model_path(short)) else null
	return (scene as PackedScene).instantiate() if scene is PackedScene else Node3D.new()


static func _vec(v) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2]))


static func _scale(v) -> Vector3:
	return _vec(v) if v is Array else Vector3.ONE * float(v)
