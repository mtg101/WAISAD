extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The word book: words the checks' lists don't know are asked about once, and the checks read the
## answers as they read their lists. Kept between sessions only where it's opened with a path.

const WordBook = preload("res://scripts/spec/word_book.gd")
const Coverage = preload("res://scripts/spec/coverage.gd")
const SpecRules = preload("res://scripts/spec/spec_rules.gd")
const Workshop = preload("res://scripts/mesh/workshop.gd")
const StandInDesigns = preload("res://scripts/make/stand_in_designs.gd")
const MadeShapes = preload("res://scripts/mesh/made_shapes.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const KEPT := "user://test_word_book.json"


func before_test() -> void:
	WordBook.open("")
	FakeBackend.word_kinds = {}


func after_test() -> void:
	WordBook.open("")
	FakeBackend.word_kinds = {}
	if FileAccess.file_exists(KEPT):
		DirAccess.remove_absolute(KEPT)


func test_words_are_learned_once_and_the_checks_read_them() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	FakeBackend.word_kinds = {"rustling": "not_thing", "warden": "person", "layby": "way", "priory": "place"}
	var narration := "A faint rustling by the layby, where a warden waits below the priory and a gallows stands."
	var learned := await WordBook.learn(backend, narration, ["rustling", "warden", "layby", "priory", "gallows", "dragon"])
	# What the narration doesn't have isn't kept (the dragon); a thing is kept as a thing.
	assert_dict(learned).is_equal({"rustling": "not_thing", "warden": "person", "layby": "way", "priory": "place", "gallows": "thing"})
	assert_bool(Coverage.not_thing_word("rustling")).is_true()
	assert_bool(Coverage.not_thing_word("layby")).is_true()
	assert_bool(Coverage.not_thing_word("gallows")).is_false()
	assert_bool(Coverage.is_person("warden")).is_true()
	assert_str(Workshop.worth("faint rustling")).is_empty()
	assert_str(Workshop.design_words("warden")).is_equal("warden")
	assert_bool(SpecRules.names_place("the priory")).is_true()
	assert_bool(SpecRules.stop_in("We stopped at the layby for a rest.")["on_the_way"]).is_true()
	assert_array(Coverage.unknown("We passed a rustling and a gallows.", {}, {})).not_contains(["rustling"])
	# Asked once: known words aren't asked again.
	FakeBackend.word_kinds = {"rustling": "thing"}
	assert_dict(await WordBook.learn(backend, narration, ["rustling"])).is_empty()
	assert_bool(WordBook.is_a("rustling", "not_thing")).is_true()
	# A word that names nothing (a describing word) is kept as not a thing.
	FakeBackend.word_kinds = {"golden": "not_a_noun"}
	assert_dict(await WordBook.learn(backend, "A golden bell hangs there.", ["golden"])).is_equal({"golden": "not_thing"})
	# Every word asked must be answered.
	assert_array(WordBook.schema(["golden", "bell"])["properties"]["words"]["required"]).contains_exactly(["golden", "bell"])


func test_the_book_is_kept_where_it_is_opened() -> void:
	WordBook.open(KEPT)
	WordBook.teach("mixture", "not_thing")
	WordBook.save()
	WordBook.open("")
	assert_bool(WordBook.is_a("mixture", "not_thing")).is_false()
	WordBook.open(KEPT)
	assert_bool(WordBook.is_a("mixture", "not_thing")).is_true()
	# A book learned with another question starts again, the old one kept beside it.
	var old := FileAccess.open(KEPT, FileAccess.WRITE)
	old.store_string(JSON.stringify({"question": "an older one", "words": {"golden": "thing"}}))
	old.close()
	WordBook.open(KEPT)
	assert_bool(WordBook.is_a("golden", "thing")).is_false()
	assert_bool(FileAccess.file_exists("user://test_word_book.before.json")).is_true()
	DirAccess.remove_absolute("user://test_word_book.before.json")
	# A kind it can't be isn't kept.
	assert_bool(WordBook.teach("gloop", "colour")).is_false()


func test_the_designer_saying_not_a_thing_has_the_book_ask() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	MadeShapes.designs = {}
	FakeBackend.word_kinds = {"mixture": "not_thing"}
	FakeBackend.scripted = [JSON.stringify({"sketch": "a mix of feelings", "family": "not_a_thing"})]
	await StandInDesigns.design_one(backend, MadeShapes.designs, "mixture", 1.5, "She eyes us with a mixture of curiosity and caution.")
	assert_bool(WordBook.is_a("mixture", "not_thing")).is_true()
	# The designer's "not here" isn't the book's "never": a sword heard being drawn is still a thing.
	FakeBackend.scripted = [JSON.stringify({"sketch": "a sound", "family": "not_a_thing"})]
	await StandInDesigns.design_one(backend, MadeShapes.designs, "sword", 1.0, "We hear the sound of a sword being unsheathed.")
	FakeBackend.scripted = []
	assert_bool(WordBook.is_a("sword", "thing")).is_true()
	MadeShapes.designs = {}
