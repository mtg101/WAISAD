extends RefCounted
## Things the kit hasn't got, designed by the storyteller (M11, "make anything"): when a narration
## names something there's no asset for, it gets a stand-in (stand_ins.gd), and here the
## storyteller designs it straight away (Designer.design_thing). The design is kept in the world
## (WorldStore's "designs", by its words), so each thing is designed once, and a place's stand-in
## is built as it (MadeShapes, place_builder.gd). The game waits for the designs before going on,
## while the road carries on: a place isn't laid out until its things are designed.
##
## On a journey, what's seen on the way is designed too (sightings.gd).
##
##   await StandInDesigns.after(backend, store, catalogue, result, text, stage)

const Designer = preload("res://scripts/make/designer.gd")
const PartBuilder = preload("res://scripts/make/part_builder.gd")
const StandIns = preload("res://scripts/spec/stand_ins.gd")
const Workshop = preload("res://scripts/mesh/workshop.gd")
const MadeShapes = preload("res://scripts/mesh/made_shapes.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Sightings = preload("res://scripts/make/sightings.gd")

## How big each kind of stand-in is asked to be, in metres at its biggest.
const SIZES := {"building": 9.0, "structure": 5.0, "prop": 1.5}
## How far off a thing's usual size the storyteller's may be (times, either way), and the words
## that say it's meant to be (a giant tortoise).
const SIZE_OFF := 4.0
const SIZE_WORDS := ["giant", "giants", "gigantic", "huge", "enormous", "colossal", "vast", "massive", "towering", "great",
	"tiny", "little", "miniature", "wee", "small"]
## Where a thing seen on the way is, for the story list.
const PLACES := {"in_the_air": " overhead", "beside_the_road": " by the way", "on_the_water": " on the water", "far_off": " far off"}


## Everything a narration names that the kit hasn't got, designed: a place's stand-ins, and on a
## journey what's seen on the way (Sightings, which puts it in the segments' "passing" and
## "made"). stage(what, detail) is told each step: ("designing", "gallows"), ("seeing", "").
## Returns what was made of them, in words for the story list ("gallows", "crow ×12 overhead",
## "the kit's chapel").
static func after(backend: Node, store: RefCounted, catalogue: Dictionary, result: Dictionary, narration: String, stage := Callable()) -> Array:
	await make(backend, store, result.get("substitutions", []), narration, stage)
	var out := []
	var place = result.get("spec", {}).get("place", null)
	for sub in result.get("substitutions", []):
		var words := Workshop.worth(str(sub.get("asked", "")))
		if not sub.get("stand_in", false) or not MadeShapes.designs.has(words):
			continue
		if not nothing(MadeShapes.designs[words]):
			out.append(words)
		elif place is Dictionary:
			# Nothing to stand in for: the stand-in goes.
			place["features"] = place.get("features", []).filter(func(f): return Workshop.worth(str(f.get("id", "")).replace("_", " ")) != words)
			sub["used"] = "nothing"
			sub["stand_in"] = false
			RunLog.write("stand_in_dropped", {"words": words})
	var travel = result.get("spec", {}).get("travel", null)
	if not travel is Dictionary:
		return out
	var before := MadeShapes.designs.size()
	var design := func(words: String, size_m: float) -> float:
		if not await design_one(backend, MadeShapes.designs, words, size_m, narration, stage):
			return 0.0
		return sized(size_m, float(MadeShapes.designs[words].get("usual_size_m", 0.0)), narration)
	var there: Array = place.get("features", []).map(func(f): return Workshop.worth(str(f.get("id", "")).replace("_", " "))) if place is Dictionary else []
	var last_words := there.map(func(w): return w.get_slice(" ", w.get_slice_count(" ") - 1))
	if stage.is_valid():
		stage.call("seeing", "")
	for each in await Sightings.add(backend, catalogue, narration, travel.get("segments", []), design, there + last_words):
		if each.get("as", "") == "designed":
			out.append("%s%s%s" % [each["words"], " ×%d" % each["count"] if each["count"] > 1 else "", PLACES.get(each["where"], "")])
		elif each.get("as", "") == "kit":
			out.append("the kit's %s" % each["words"])
	if MadeShapes.designs.size() > before and store != null:
		store.save()
	return out


## Designs each stood-in thing not designed before. Returns how many were designed and kept. With
## no store (a sketch), they're kept for the session.
static func make(backend: Node, store: RefCounted, substitutions: Array, narration: String, stage := Callable()) -> int:
	var designs: Dictionary = MadeShapes.designs if store == null else store.data.get_or_add("designs", {})
	MadeShapes.designs = designs
	var kept := 0
	for sub in substitutions:
		if not sub.get("stand_in", false):
			continue
		var words := Workshop.worth(str(sub.get("asked", "")))
		if words == "" or designs.has(words):
			continue
		if await design_one(backend, designs, words, SIZES[StandIns.size_of(words)], narration, stage):
			kept += 1
	if kept > 0 and store != null:
		store.save()
	return kept


## The size to build a thing seen on the way: as the storyteller said, unless that's more than
## SIZE_OFF times what one usually is (the designer's usual_size_m) either way, and the narration
## doesn't say it's giant or tiny: then its usual size. The storyteller gave a deer 0.2 m and a
## swan 60.
static func sized(said_m: float, usual_m: float, narration: String) -> float:
	if usual_m <= 0.0 or said_m <= 0.0:
		return maxf(said_m, usual_m)
	var lower := " " + narration.to_lower().replace(",", " ").replace(".", " ") + " "
	if SIZE_WORDS.any(func(w): return lower.contains(" " + w + " ")):
		return said_m
	var ratio := said_m / usual_m
	return usual_m if ratio > SIZE_OFF or ratio < 1.0 / SIZE_OFF else said_m


## Whether a design says its words name nothing to build (Designer.NOT_A_THING).
static func nothing(design: Dictionary) -> bool:
	return str(design.get("family", "")) == Designer.NOT_A_THING


## One thing designed and kept in designs (by its words), unless it's there already. Returns
## whether there's a design for it now (one with no parts isn't kept).
static func design_one(backend: Node, designs: Dictionary, words: String, size_m: float, narration: String, stage := Callable()) -> bool:
	if designs.has(words):
		return not nothing(designs[words])
	if stage.is_valid():
		stage.call("designing", words)
	var made: Dictionary = await Designer.design_thing(backend, {"name": words, "looks_like": words, "size_m": size_m}, narration)
	var design: Dictionary = made["design"]
	var parts := PartBuilder.all_parts(design)
	RunLog.write("designed", {"words": words, "family": design.get("family", "none"), "parts": parts.size(),
		"problems": made["problems"], "seconds": made["seconds"], "tries": made["tries"]})
	# Not a thing at all ("a fine supper"): remembered, so it isn't asked about again.
	if str(design.get("family", "")) == Designer.NOT_A_THING:
		designs[words] = design
	if parts.is_empty():
		return false
	designs[words] = design
	return true
