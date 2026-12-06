extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Shapes made while the game's idle (M9), with the fake shape-maker: what's worth a shape is
## queued (not colours, the scene, people or ground); the first try that passes the checks is
## kept in the world, once; bad tries are tried again, and after three it gives up for the
## session; a narration stops it, and the thing stays queued.

const Workshop = preload("res://scripts/mesh/workshop.gd")
const FakeShapeMaker = preload("res://scripts/mesh/fake_shape_maker.gd")
const Models = preload("res://scripts/llm/models.gd")
const WorldStore = preload("res://scripts/world/world_store.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const ModelsTest = preload("res://tests/unit/test_models.gd")

var workshop: Workshop
var maker: FakeShapeMaker
var said := []
var made := []


func before_test() -> void:
	maker = auto_free(FakeShapeMaker.new())
	add_child(maker)
	var models: Models = auto_free(Models.new())
	add_child(models)
	workshop = auto_free(Workshop.new())
	add_child(workshop)
	workshop.maker = maker
	workshop.models = models
	workshop.store = WorldStore.open("", 1)
	workshop.catalogue = Catalogue.load_from()
	said = []
	made = []
	workshop.shaping.connect(func(text): said.append(text))
	workshop.shaped.connect(func(word): made.append(word))


func test_what_is_worth_a_shape_is_queued() -> void:
	workshop.want_from([
		{"asked": "ruined tower", "used": "nothing"},
		{"asked": "tents", "used": "market_stall"},
		{"asked": "dull grey", "used": "nothing"},
		{"asked": "platform", "used": "ground_square"},
		{"asked": "innkeeper", "used": "nothing"},
		{"asked": "the main building", "used": "building_inn"},
	])
	assert_array(workshop.queue).is_equal(["ruined tower", "tent"])
	# No more than three from one narration.
	workshop.queue.clear()
	workshop.want_from([{"asked": "a", "used": "nothing"}, {"asked": "beehive", "used": "nothing"}, {"asked": "gallows", "used": "nothing"},
		{"asked": "scarecrow", "used": "nothing"}, {"asked": "windmill", "used": "nothing"}])
	assert_array(workshop.queue).is_equal(["beehive", "gallows", "scarecrow"])


func test_a_shape_is_made_kept_in_the_world_and_not_made_again() -> void:
	workshop.want_from([{"asked": "signpost", "used": "nothing"}])
	await workshop.work()
	assert_array(made).is_equal(["signpost"])
	assert_bool(workshop.has_shape("signpost")).is_true()
	assert_str(workshop.shape("signpost")["obj"]).starts_with("v ")
	assert_str(said[0]).contains("shaping a signpost")
	assert_str(Workshop._a("elephant")).is_equal("an elephant")
	assert_str(said[-1]).is_equal("")
	assert_array(workshop.queue).is_empty()
	workshop.want_from([{"asked": "signposts", "used": "nothing"}])
	assert_array(workshop.queue).is_empty()


func test_room_is_made_before_shaping_and_given_back_after() -> void:
	# (whisper, in the game): let go of before the shape-maker loads, back after, made or not.
	var steps := []
	workshop.before_shaping = func(): steps.append("before")
	workshop.after_shaping = func(): steps.append("after %d" % maker.asked.size())
	workshop.want_from([{"asked": "signpost", "used": "nothing"}])
	await workshop.work()
	assert_array(steps).is_equal(["before", "after 1"])
	maker.replies = {"a beehive": ["I cannot create images."]}
	workshop.want_from([{"asked": "beehive", "used": "nothing"}])
	await workshop.work()
	assert_array(steps).is_equal(["before", "after 1", "before", "after 4"])


func test_a_bad_try_is_tried_again_and_three_bad_give_up() -> void:
	maker.replies = {"a lantern": ["Sorry, I can't make that.", "v 0 0 0\nv 1 0 0\nv 0 1 0\nf 1 2 3", FakeShapeMaker.box()],
		"a beehive": ["I cannot create images."]}
	workshop.want_from([{"asked": "lantern", "used": "nothing"}, {"asked": "beehive", "used": "nothing"}])
	await workshop.work()
	assert_int(workshop.shape("lantern")["tries"]).is_equal(3)
	await workshop.work()
	assert_bool(workshop.has_shape("beehive")).is_false()
	assert_array(workshop.queue).is_empty()
	assert_int(maker.asked.count("a beehive")).is_equal(3)
	# Given up for the session: not queued again.
	workshop.want_from([{"asked": "beehive", "used": "nothing"}])
	assert_array(workshop.queue).is_empty()


func test_a_narration_stops_it_and_the_thing_stays_queued() -> void:
	maker.seconds = 0.3
	workshop.want_from([{"asked": "windmill", "used": "nothing"}])
	var working := workshop.work
	working.call()
	await get_tree().create_timer(0.1).timeout
	assert_bool(workshop.working).is_true()
	workshop.stop()
	await get_tree().create_timer(0.4).timeout
	assert_bool(workshop.working).is_false()
	assert_bool(workshop.has_shape("windmill")).is_false()
	assert_array(workshop.queue).is_equal(["windmill"])
	assert_str(said[-1]).is_equal("")


func test_a_full_card_leaves_it_queued_for_later_saying_nothing() -> void:
	var card: Node = auto_free(ModelsTest.FakeCard.new())
	add_child(card)
	card.used_mb = 9000  # the shape-maker needs 6.5 GB
	workshop.models.card = card
	workshop.want_from([{"asked": "windmill", "used": "nothing"}])
	await workshop.work()
	assert_bool(workshop.has_shape("windmill")).is_false()
	assert_array(workshop.queue).is_equal(["windmill"])
	assert_array(maker.asked).is_empty()
	assert_bool(workshop.has_work()).is_false()  # resting
	assert_bool(said.any(func(t): return str(t).contains("Close something"))).is_false()
