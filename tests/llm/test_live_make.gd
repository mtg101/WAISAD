extends GdUnitTestSuite
# gdlint: disable=max-line-length
# (gdUnit4 reads do_skip and skip_reason by name, so they keep those names)
# gdlint: disable=unused-argument
## M9 and M11, live: the game's workshop makes one shape on the real shape-maker (LLaMA-Mesh), the
## card checked first, and keeps it; the real storyteller designs something the kit hasn't got (a
## gallows) into parts that build; and finds what's seen on a journey ("we go over a hill and then
## we see birds": birds, in the air). Skipped unless WAISAD_LLM=1 (tools/run_tests.py --llm).

const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const ShapeMaker = preload("res://scripts/mesh/shape_maker.gd")
const Workshop = preload("res://scripts/mesh/workshop.gd")
const Card = preload("res://scripts/llm/card.gd")
const Models = preload("res://scripts/llm/models.gd")
const Designer = preload("res://scripts/make/designer.gd")
const PartBuilder = preload("res://scripts/make/part_builder.gd")
const Sightings = preload("res://scripts/make/sightings.gd")


## A world that keeps what it's given.
class Kept:
	extends RefCounted
	var data := {}

	func save() -> void:
		pass


@warning_ignore("unused_parameter")
func test_the_workshop_makes_and_keeps_a_shape(do_skip = OS.get_environment("WAISAD_LLM") != "1", skip_reason = "live LLM tests: run with --llm") -> void:
	var card: Node = auto_free(Card.new())
	add_child(card)
	var models: Node = auto_free(Models.new())
	add_child(models)
	models.card = card
	var maker: Node = auto_free(ShapeMaker.new())
	add_child(maker)
	models.names["shape_maker"] = maker.model
	var workshop: Node = auto_free(Workshop.new())
	add_child(workshop)
	workshop.maker = maker
	workshop.models = models
	workshop.store = Kept.new()
	workshop.queue = ["barrel"]
	await workshop.work()
	var why: String = "it rested: no room on the card for the shape-maker" if workshop._rest_until > 0 else workshop.out_of_order
	assert_bool(workshop.has_shape("barrel")).override_failure_message("no shape kept (%s; failed: %s)" % [why, workshop._failed.keys()]).is_true()
	assert_int(int(workshop.shape("barrel")["faces"])).is_greater(10)
	# The shape-maker's let go after: the card's left as it was.
	assert_bool(models.ours.has(maker.model)).is_false()


@warning_ignore("unused_parameter")
func test_the_storyteller_designs_a_gallows_that_builds(do_skip = OS.get_environment("WAISAD_LLM") != "1", skip_reason = "live LLM tests: run with --llm") -> void:
	var backend: Node = auto_free(OllamaBackend.new())
	add_child(backend)
	await backend.warm_up()
	var made: Dictionary = await Designer.design_thing(backend, {"name": "gallows", "looks_like": "gallows", "size_m": 5.0}, "A gallows stands at the crossroads.")
	print("gallows: ", JSON.stringify(made, "", false).left(600))
	var parts := PartBuilder.all_parts(made["design"])
	assert_int(parts.size()).is_greater_equal(2)
	var thing := PartBuilder.build(made["design"], 5.0)
	assert_float(PartBuilder.extent(thing).size.y).is_greater(1.0)
	thing.free()
	assert_float(float(made["seconds"])).is_less(60.0)


@warning_ignore("unused_parameter")
func test_a_graveyard_is_designed_as_a_group(do_skip = OS.get_environment("WAISAD_LLM") != "1", skip_reason = "live LLM tests: run with --llm") -> void:
	var backend: Node = auto_free(OllamaBackend.new())
	add_child(backend)
	await backend.warm_up()
	var made: Dictionary = await Designer.design_thing(backend, {"name": "graveyard", "looks_like": "graveyard", "size_m": 20.0},
		"We pass a creepy graveyard, its crooked headstones leaning under a dead yew.")
	print("graveyard: ", JSON.stringify(made, "", false).left(1500))
	assert_str(made["design"].get("family", "")).is_equal("group")
	var members: Array = made["design"]["members"].map(func(m): return str(m["name"]).to_lower())
	assert_bool(members.any(func(m): return m.contains("stone") or m.contains("grave"))).override_failure_message("no headstones: %s" % [members]).is_true()
	var thing := PartBuilder.build(made["design"], 20.0)
	assert_int(thing.get_meta("counts").values().reduce(func(a, b): return a + b, 0)).is_greater(3)
	thing.free()
	assert_float(float(made["seconds"])).is_less(90.0)


@warning_ignore("unused_parameter")
func test_birds_seen_after_a_hill_are_in_the_air(do_skip = OS.get_environment("WAISAD_LLM") != "1", skip_reason = "live LLM tests: run with --llm") -> void:
	var backend: Node = auto_free(OllamaBackend.new())
	add_child(backend)
	await backend.warm_up()
	var segments := [{"feature": "hill_crest", "side": "either", "scenery": ["hills"], "passing": []}]
	var seen := await Sightings.find(backend, "We go over a hill and then we see birds.", segments)
	print("seen: ", seen)
	assert_array(seen.map(func(s): return s["words"])).contains(["bird"])
	assert_str(seen.filter(func(s): return s["words"] == "bird")[0]["where"]).is_equal("in_the_air")
