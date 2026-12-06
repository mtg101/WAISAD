extends RefCounted
# gdlint: disable=max-line-length
## The storyteller designs what it's told, out of simple shapes (M11, the "make anything" try-out,
## tools/compose_try.py): first the scene (the ground, the look, and the kinds of thing in it, with
## how many and how they're arranged), then each kind of thing, as parts that say how they attach,
## not where they go (PartBuilder places and builds them). Each thing's design is checked
## (PartBuilder.problems) and, if anything's wrong, asked for again once with the problems listed,
## as narrations are.
##
##   var made: Dictionary = await Designer.design(backend, "An airship with 78 cannons...")
##   # {"narration", "scene", "things": {name: design}, "problems": {name: [...]}, "seconds": {...}, "tries": {...}}

const PartBuilder = preload("res://scripts/make/part_builder.gd")
const Families = preload("res://scripts/make/families.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

const SHAPES := ["box", "cylinder", "sphere", "cone", "wedge", "torus", "capsule", "arch", "prism", "gear"]
const MATERIALS := ["wood", "stone", "brick", "iron", "brass", "gold", "canvas", "cloth", "thatch", "tile",
	"glass", "bone", "leather", "scales", "fur", "leaves", "bark", "ice", "snow", "water", "mud", "paint"]
const GROUNDS := ["grass", "mud", "swamp", "sand", "snow", "ice", "stone", "dirt", "water"]
const ARRANGEMENTS := ["one", "scattered", "row", "ring", "cluster", "grid", "along_the_road", "in_the_water", "in_the_air"]
const ATTEMPTS := 2
## Words that can only be one family (plain_family).
const PLAIN_FAMILIES := {
	"arch": ["gate", "gateway", "archway", "arch", "gallows", "lychgate"],
	"tower": ["tower", "windmill", "lighthouse", "belfry", "steeple", "minaret", "turret", "obelisk"],
	"tree": ["tree", "oak", "yew", "willow", "pine", "elm", "birch", "beech", "fir", "spruce", "cedar", "palm", "sycamore", "chestnut", "rowan"],
	"vessel": ["boat", "ship", "barge", "ferry", "raft", "galleon", "airship", "canoe", "skiff", "rowboat", "dinghy", "punt", "longship"],
	"vehicle": ["cart", "wagon", "waggon", "coach", "carriage", "sled", "sledge", "cab", "caravan", "chariot"],
	"building": ["house", "hut", "cottage", "hall", "barn", "shed", "chapel", "church", "temple", "tent", "shop", "stable", "cabin", "hovel", "shack", "pavilion"],
	"landform": ["rock", "crag", "boulder", "mound", "cairn", "outcrop"],
	"fortress": ["castle", "fort", "fortress", "citadel", "stronghold", "stockade", "fortification", "bastion"],
	"none": ["net", "fountain", "signpost", "headstone", "gravestone", "tombstone", "banner", "flag", "walkway", "gangway", "trough", "pillory", "stocks"],
}
## Things in a scene the narration doesn't name, at most.
const EXTRAS := 2

## The family for words that name nothing solid ("a fine supper", "gruff"): nothing's designed.
const NOT_A_THING := "not_a_thing"
## The family for words that name many things together (a graveyard): each kind is designed, and
## they're laid out as the scene step says (PartBuilder builds the group).
const GROUP := PartBuilder.GROUP
## Words that make a tree bare (the start of a word: "withered", "leafless").
const DEAD_WORDS := ["dead", "bare", "leafless", "withered", "blasted", "lifeless", "skeletal", "lightning-struck", "wintry"]
## The most kinds of thing in a group (each takes the storyteller a few seconds).
const GROUP_KINDS := 3
const FAMILY_RULES := """You help design things for a game world built from simple shapes. Given a thing, first write "sketch": a sentence or two on its shape (what its body is, what sticks out where, its colours). Then "usual_size_m": how big one usually is at its biggest, in metres (a sparrow 0.2, a sheep 1.3, a horse 2.4, a cart 3, a cottage 9, a church 25; for a group, how far across it is). Then "aloft_m": how high above the ground it hangs, if it flies or floats in the air (an airship moored above the road 12, a floating island 30); 0 for anything that stands on the ground or floats on water. Then pick the family it is closest to, whose shape code can build well: creature (any animal, person, monster or giant), vessel (any boat or ship, or an airship), building (any house, hall, hut, shop, tent or temple), tree (any tree or big plant), tower (any tower, windmill, lighthouse, chimney or column), arch (any arch, gate or doorway standing alone, or a frame of posts and a beam: a gallows), vehicle (any cart, wagon, coach or sled), fortress (any castle, fort, citadel or walled stronghold: walls round a keep, with towers), landform (a rock, crag, hill or pile). Or none, if it is none of these (a chessboard, a machine, a statue's plinth, a headstone, a signpost): it is then made from parts alone. Or group, if the words name many separate things together, standing apart (a graveyard of headstones, an orchard of trees, a camp of tents, a market of stalls): each kind in it is then designed in turn. Or not_a_thing, if the words don't name something solid you could see standing there (a meal, a mood, a sound, a quality, a person's manner): then nothing is built."""

const FAMILY_THING_RULES := """You design one thing for a game world. Code builds it as a %s from these numbers, which you choose to fit it (metres, counts, #rrggbb colours):
%s

Then add, in "parts", anything it has that the family doesn't (cannons, a chimney for a spout, gears, a saddle, banners), each "on" one of the family's parts (%s) or on a part you listed before, at a "side" of it: top, bottom, front, back (its front is the way it faces), left, right, sides (left and right), ends (front and back), around, middle. size is [length, height, width] in metres of one copy; count is how many in all (if you are told a number, exactly that), in rows; facing is the long way of a cylinder, cone or capsule: up, along, across, or out (pointing away from the side it's on). Shapes: box, cylinder, sphere, cone, wedge, torus, capsule, arch, prism, gear. Leave parts empty if the family has all it needs.

"patterns" puts a pattern on one of the parts by name (stripes, checks or dots) in a second colour: a striped tent roof, a checked board. Usually none."""

const SCENE_RULES := """You design scenes for a game world built from simple 3D shapes. Given what the traveller sees, give the ground (its kind and colour), how much of it is water, the time of day and the weather it suggests, and the things in it: every distinct kind of thing, each once, with how many there are, how they are arranged, and their biggest size in metres (a person is 1.8, a cottage 8, a tall tree 15). The most important thing first. Only what the narration names, and what the place plainly needs to be itself (the reeds of a swamp, the quay of a port): at most 5 kinds, fewer is better. Not the sky, the weather, the road or the ground: those are given. A thing's own parts are not separate things: a cart's wheels or a tower's windows belong in its looks_like (with their number, if the narration gives one), not in the list. Colours as #rrggbb."""

const THING_RULES := """You design one thing for a game world out of simple shapes (box, cylinder, sphere, cone, wedge, torus, capsule, and arch: a bar bent in a half circle, standing on its two feet, for gateways, jawbones, horns and tusks) by saying how the parts attach, not where they are: code places them.
- First, in "sketch", say in a sentence or two how its shape is made: what the main body is, and what goes where.
- The main body first, "on": "ground". It is the biggest part, the one the others hang on.
- Every other part is "on" a part listed before it, at a "side" of it: top, bottom, front, back (its front is the way it faces or goes), left, right, sides (left and right), ends (front and back), around (a ring round it), middle (inside it: only for things that show through, like a fire in a hearth).
- size is [length, height, width] in metres of one copy, as it stands in the thing.
- count is how many in all: if you are told a number, exactly that. rows is how many rows they are in.
- facing is the long way of a cylinder, cone or capsule: up, along (front to back), across (side to side), or out (pointing away from the side it's on).
- Give each part a fitting material and a #rrggbb colour. Use 4 to 14 parts.

For example, a handcart with six barrels: sketch "a flat wooden bed on two big wheels, handles out the back, the barrels standing on the bed in two rows"; the bed (box, wood, [3, 0.4, 1.6], on ground, top, count 1); the wheels (cylinder, wood, [1.1, 1.1, 0.15], on bed, sides, count 2, facing across); the handles (cylinder, wood, [1.5, 0.08, 0.08], on bed, back, count 2, facing along); the barrels (cylinder, wood, [0.6, 0.9, 0.6], on bed, top, count 6, rows 2, facing up)."""


## `stage` (optional) is told each step as it starts, in words ("designing the alligator (2 of 3): its family").
static func design(backend: Node, narration: String, stage := Callable()) -> Dictionary:
	var out := {"narration": narration, "scene": {}, "things": {}, "problems": {}, "seconds": {}, "tries": {}}
	var tell := func(what: String) -> void:
		if stage.is_valid():
			stage.call(what)
	tell.call("designing the scene: the ground, the look, and what's in it")
	var reply: Dictionary = await backend.ask_json([{"role": "system", "content": SCENE_RULES}, {"role": "user", "content": narration}], scene_schema())
	out["seconds"]["scene"] = snappedf(reply.get("ms", 0) / 1000.0, 0.1)
	var scene = JSON.parse_string(str(reply.get("text", ""))) if reply.get("ok", false) else null
	if not scene is Dictionary:
		return out
	scene["things"] = named_first(scene.get("things", []), narration)
	out["scene"] = scene
	var kinds: Array = scene.get("things", [])
	for k in kinds.size():
		var kind: Dictionary = kinds[k]
		var name := str(kind.get("name", "thing"))
		var one: Dictionary = await design_thing(backend, kind, narration, func(what: String): tell.call("the %s (%d of %d): %s" % [name, k + 1, kinds.size(), what]), true, false)
		out["things"][name] = one["design"]
		out["problems"][name] = one["problems"]
		out["seconds"][name] = one["seconds"]
		out["tries"][name] = one["tries"]
	return out


## One thing, as the scene describes it (`kind`: {name, looks_like, size_m}): which family it's
## closest to (and a sketch of it), then its numbers and its own parts, checked and asked again
## once with the problems. {"design", "problems", "seconds", "tries"}. A group (a graveyard) is
## designed as its kinds of thing (design_group); one of those can't be a group itself.
## nothing_ok false (a thing the scene step listed): "not a thing" is taken as "none".
static func design_thing(backend: Node, kind: Dictionary, narration: String, stage := Callable(), group_ok := true, nothing_ok := true) -> Dictionary:
	var tell := func(what: String) -> void:
		if stage.is_valid():
			stage.call(what)
	var name := str(kind.get("name", "thing"))
	tell.call("which family it is, and a sketch")
	var said := "%s: %s. About %s m at its biggest. (In: %s)" % [name, kind.get("looks_like", ""), kind.get("size_m", ""), narration]
	# Its family and usual size are asked without the size it was given, so it isn't copied.
	var asked := "%s: %s. (In: %s)" % [name, kind.get("looks_like", ""), narration]
	var picked: Dictionary = await backend.ask_json([{"role": "system", "content": FAMILY_RULES}, {"role": "user", "content": asked}], family_schema())
	var took: float = picked.get("ms", 0) / 1000.0
	var chosen = JSON.parse_string(str(picked.get("text", ""))) if picked.get("ok", false) else null
	var family := str(chosen.get("family", "none")) if chosen is Dictionary else "none"
	var sketch := str(chosen.get("sketch", "")) if chosen is Dictionary else ""
	var usual := clampf(float(chosen.get("usual_size_m", 0.0)), 0.0, 500.0) if chosen is Dictionary else 0.0
	var aloft := clampf(float(chosen.get("aloft_m", 0.0)), 0.0, 200.0) if chosen is Dictionary else 0.0
	var plain := plain_family(name)
	if plain != "" and family != plain and family != GROUP:
		# A gate is an arch, whatever the model picked (autoplay: a gate designed as a building).
		RunLog.write("family_plain", {"name": name, "picked": family, "family": plain})
		family = plain
	if family == NOT_A_THING and not nothing_ok:
		# The scene step listed it, so it's a thing (live, headstones came back "not a thing").
		family = "none"
	if family == NOT_A_THING:
		tell.call("not a thing: nothing to build")
		return {"design": {"family": NOT_A_THING, "sketch": sketch}, "problems": [], "seconds": snappedf(took, 0.1), "tries": 0}
	if family == GROUP and group_ok:
		var group := await design_group(backend, kind, sketch, narration, stage)
		group["design"]["usual_size_m"] = usual
		group["design"]["aloft_m"] = aloft
		group["seconds"] = snappedf(took + float(group["seconds"]), 0.1)
		return group
	var rules := THING_RULES
	var schema := thing_schema()
	if family in Families.PARAMS:
		rules = FAMILY_THING_RULES % [family, Families.described(family), ", ".join(PackedStringArray(_names(family)))]
		schema = family_thing_schema(family)
		said += "\nSketch: " + sketch
	var chat := [{"role": "system", "content": rules}, {"role": "user", "content": said}]
	var best := {}
	var wrong := []
	var tries := 0
	for attempt in ATTEMPTS:
		tries = attempt + 1
		tell.call(("its parts" if family not in Families.PARAMS else "its numbers as a " + family) + ("" if attempt == 0 else ", again: " + "; ".join(PackedStringArray(wrong))))
		var answer: Dictionary = await backend.ask_json(chat, schema)
		took += answer.get("ms", 0) / 1000.0
		var made = JSON.parse_string(str(answer.get("text", ""))) if answer.get("ok", false) else null
		if not made is Dictionary:
			continue
		if family in Families.PARAMS:
			made["family"] = family
			made["sketch"] = sketch
			_bare_if_dead(made, "%s %s %s %s" % [name, kind.get("looks_like", ""), sketch, _just_before(narration, name)])
		made["usual_size_m"] = usual
		made["aloft_m"] = aloft
		var problems := PartBuilder.problems(made, "%s %s" % [kind.get("looks_like", ""), narration])
		if best.is_empty() or problems.size() < wrong.size():
			best = made
			wrong = problems
		if problems.is_empty():
			break
		chat = chat + [{"role": "assistant", "content": str(answer["text"])},
			{"role": "user", "content": "Problems: %s. Give the whole design again, with these fixed." % "; ".join(PackedStringArray(problems))}]
	return {"design": best, "problems": wrong, "seconds": snappedf(took, 0.1), "tries": tries}


## A tree whose words say it's dead, bare or leafless gets the bare crown, whatever the model chose
## (the graveyard's "dead yew" came out green).
static func _bare_if_dead(made: Dictionary, words: String) -> void:
	if str(made.get("family", "")) != "tree" or not made.get("params", null) is Dictionary:
		return
	var lower := " " + words.to_lower() + " "
	if DEAD_WORDS.any(func(w): return lower.contains(" " + w)):
		made["params"]["crown"] = "bare"


## The two words just before any word of a thing's name in the narration ("yew tree" in "under
## a dead yew": "a dead"), or "".
static func _just_before(narration: String, name: String) -> String:
	var named := Array(name.to_lower().split(" ", false)).map(func(w): return w.trim_suffix("s"))
	var words := narration.to_lower().replace(",", " ").replace(".", " ").split(" ", false)
	var out := []
	for i in words.size():
		if named.has(words[i].trim_suffix("s")):
			out.append(" ".join(words.slice(maxi(0, i - 2), i)))
	return " ".join(PackedStringArray(out))


## A group (a graveyard): the scene step says what kinds of thing are in it, how many and how
## they're arranged; each kind (at most GROUP_KINDS) is designed as a thing. The design is
## {"family": "group", "sketch", "members": [{"name", "count", "arrangement", "size_m", "design"}]},
## built by PartBuilder as the members laid out over its size.
static func design_group(backend: Node, kind: Dictionary, sketch: String, narration: String, stage := Callable()) -> Dictionary:
	var name := str(kind.get("name", "thing"))
	if stage.is_valid():
		stage.call("a group: what's in it")
	var said := "%s: %s. About %s m across. (In: %s)" % [name, sketch, kind.get("size_m", ""), narration]
	var reply: Dictionary = await backend.ask_json([{"role": "system", "content": SCENE_RULES}, {"role": "user", "content": said}], scene_schema())
	var took: float = reply.get("ms", 0) / 1000.0
	var scene = JSON.parse_string(str(reply.get("text", ""))) if reply.get("ok", false) else null
	var kinds: Array = named_first(scene.get("things", []), narration + " " + sketch) if scene is Dictionary else []
	kinds = kinds.filter(func(k): return str(k.get("name", "")).to_lower() != name.to_lower()).slice(0, GROUP_KINDS)
	var members := []
	var problems := []
	var tries := 0
	for k in kinds.size():
		var each: Dictionary = kinds[k]
		var what := str(each.get("name", "thing"))
		var told := func(step: String) -> void:
			if stage.is_valid():
				stage.call("%s (%d of %d): %s" % [what, k + 1, kinds.size(), step])
		var one: Dictionary = await design_thing(backend, each, narration, told, false, false)
		took += float(one["seconds"])
		tries += int(one["tries"])
		problems += one["problems"].map(func(p): return "%s: %s" % [what, p])
		if str(one["design"].get("family", "")) == NOT_A_THING or PartBuilder.all_parts(one["design"]).is_empty():
			continue
		members.append({"name": what, "count": clampi(int(each.get("count", 1)), 1, PartBuilder.GROUP_MOST), "arrangement": str(each.get("arrangement", "scattered")),
			"size_m": clampf(float(each.get("size_m", 1.0)), 0.2, 60.0), "design": one["design"]})
	return {"design": {"family": GROUP, "sketch": sketch, "members": members}, "problems": problems, "seconds": snappedf(took, 0.1), "tries": tries}


## The family a thing's last word plainly names ("" if none): a gate is an arch, a windmill a
## tower. Kept to words that can't be anything else.
static func plain_family(name: String) -> String:
	var words := name.to_lower().strip_edges().split(" ", false)
	if words.is_empty():
		return ""
	var last := str(words[-1])
	for family in PLAIN_FAMILIES:
		if (PLAIN_FAMILIES[family] as Array).has(last) or (PLAIN_FAMILIES[family] as Array).has(last.trim_suffix("s")):
			return family
	return ""


## The scene's things, those the narration names first, and at most EXTRAS it doesn't (the model
## pads a scene with rocks and grass however it's asked not to).
static func named_first(things: Array, narration: String) -> Array:
	var said := " " + narration.to_lower() + " "
	var named := []
	var others := []
	for each in things:
		if not each is Dictionary:
			continue
		var words := Array(str(each.get("name", "")).to_lower().replace("-", " ").split(" ", false))
		var named_here := words.any(func(w): return w.length() > 3 and said.contains(" " + w.trim_suffix("s").left(maxi(3, w.length() - 2))))
		(named if named_here else others).append(each)
	return named + others.slice(0, EXTRAS)


static func _names(family: String) -> Array:
	var out := []
	for part in Families.parts(family, {}):
		if not out.has(part["name"]):
			out.append(part["name"])
	return out


static func family_schema() -> Dictionary:
	return {"type": "object", "title": "family", "properties": {"sketch": {"type": "string"},
		"usual_size_m": {"type": "number"}, "aloft_m": {"type": "number"},
		"family": {"type": "string", "enum": Families.PARAMS.keys() + ["none", GROUP, NOT_A_THING]}}, "required": ["sketch", "usual_size_m", "aloft_m", "family"]}


## The family's numbers (typed from their defaults), its own parts, and patterns on parts.
static func family_thing_schema(family: String) -> Dictionary:
	var params := {}
	for key in Families.PARAMS[family]:
		var given = Families.PARAMS[family][key][0]
		params[key] = {"type": "boolean" if given is bool else ("integer" if given is int else ("number" if given is float else "string"))}
	var parts: Dictionary = thing_schema()["properties"]["parts"].duplicate(true)
	parts["minItems"] = 0
	var pattern := {"type": "object", "properties": {"part": {"type": "string"}, "pattern": {"type": "string", "enum": ["stripes", "checks", "dots"]}, "colour2": {"type": "string"}},
		"required": ["part", "pattern", "colour2"]}
	return {"type": "object", "title": "thing", "properties": {
		"params": {"type": "object", "properties": params, "required": params.keys()},
		"parts": parts, "patterns": {"type": "array", "items": pattern}}, "required": ["params", "parts", "patterns"]}


static func scene_schema() -> Dictionary:
	var thing := {"type": "object", "properties": {
		"name": {"type": "string"}, "looks_like": {"type": "string"}, "count": {"type": "integer"},
		"arrangement": {"type": "string", "enum": ARRANGEMENTS}, "size_m": {"type": "number"}},
		"required": ["name", "looks_like", "count", "arrangement", "size_m"]}
	return {"type": "object", "title": "scene", "properties": {
		"ground": {"type": "string", "enum": GROUNDS}, "ground_colour": {"type": "string"},
		"water": {"type": "number"}, "water_colour": {"type": "string"},
		"time_of_day": {"type": "string", "enum": ["day", "dusk", "night"]},
		"weather": {"type": "string", "enum": ["clear", "cloudy", "rain", "storm", "fog"]},
		"things": {"type": "array", "items": thing}},
		"required": ["ground", "ground_colour", "water", "water_colour", "time_of_day", "weather", "things"]}


static func thing_schema() -> Dictionary:
	var vec := {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3}
	var part := {"type": "object", "properties": {
		"name": {"type": "string"}, "shape": {"type": "string", "enum": SHAPES}, "material": {"type": "string", "enum": MATERIALS},
		"colour": {"type": "string"}, "size": vec, "on": {"type": "string"}, "side": {"type": "string", "enum": PartBuilder.SIDES},
		"count": {"type": "integer"}, "rows": {"type": "integer"}, "facing": {"type": "string", "enum": PartBuilder.FACINGS}},
		"required": ["name", "shape", "material", "colour", "size", "on", "side", "count", "rows", "facing"]}
	return {"type": "object", "title": "thing", "properties": {"sketch": {"type": "string"}, "parts": {"type": "array", "minItems": 3, "items": part}}, "required": ["sketch", "parts"]}
