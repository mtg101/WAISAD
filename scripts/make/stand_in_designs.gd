extends RefCounted
## Things the kit hasn't got, designed by the storyteller (M11, "make anything"): when a narration
## names something there's no asset for, it gets a stand-in (stand_ins.gd), and here the
## storyteller designs it straight away (Designer.design_thing). The design is kept in the world
## (WorldStore's "designs", by its words), so each thing is designed once, and a place's stand-in
## is built as it (MadeShapes, place_builder.gd). The game waits for the designs before going on,
## while the road carries on: a place isn't laid out until its things are designed.
##
##   await StandInDesigns.make(backend, store, result["substitutions"], text, stage)

const Designer = preload("res://scripts/make/designer.gd")
const PartBuilder = preload("res://scripts/make/part_builder.gd")
const StandIns = preload("res://scripts/spec/stand_ins.gd")
const Workshop = preload("res://scripts/mesh/workshop.gd")
const MadeShapes = preload("res://scripts/mesh/made_shapes.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## How big each kind of stand-in is asked to be, in metres at its biggest.
const SIZES := {"building": 9.0, "structure": 5.0, "prop": 1.5}


## Designs each stood-in thing not designed before; stage(words) is told which one's being done.
## Returns how many were designed and kept.
static func make(backend: Node, store: RefCounted, substitutions: Array, narration: String, stage := Callable()) -> int:
	if not store.data.has("designs"):
		store.data["designs"] = {}
	var designs: Dictionary = store.data["designs"]
	MadeShapes.designs = designs
	var kept := 0
	for sub in substitutions:
		if not sub.get("stand_in", false):
			continue
		var words := Workshop.worth(str(sub.get("asked", "")))
		if words == "" or designs.has(words):
			continue
		if stage.is_valid():
			stage.call(words)
		var kind := {"name": words, "looks_like": words, "size_m": SIZES[StandIns.size_of(words)]}
		var made: Dictionary = await Designer.design_thing(backend, kind, narration)
		var design: Dictionary = made["design"]
		var parts := PartBuilder.all_parts(design)
		RunLog.write("designed", {"words": words, "family": design.get("family", "none"), "parts": parts.size(),
			"problems": made["problems"], "seconds": made["seconds"], "tries": made["tries"]})
		# Nothing to build from: the stand-in stays.
		if parts.is_empty():
			continue
		designs[words] = design
		kept += 1
	if kept > 0:
		store.save()
	return kept
