extends GdUnitTestSuite
## The fake AI: canned replies picked by shared words, and deterministic embeddings where texts
## that share words come out closer.

const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const Prompts = preload("res://scripts/narration/prompts.gd")
const Vectors = preload("res://scripts/util/vectors.gd")

var backend: Node


func before_test() -> void:
	FakeBackend.scripted = []
	backend = auto_free(FakeBackend.new())
	add_child(backend)


func after_test() -> void:
	FakeBackend.scripted = []


func test_the_closest_fixture_answers() -> void:
	var chat := Prompts.messages("The carriage pulls into an inn as the rain starts.", {}, {})
	var reply: Dictionary = await backend.ask_json(chat, {})
	assert_bool(reply["ok"]).is_true()
	var spec = JSON.parse_string(reply["text"])
	assert_str(spec["place"]["type"]).is_equal("inn")


func test_narration_sharing_no_words_has_no_reply() -> void:
	var chat := Prompts.messages("Zzz qqq.", {}, {})
	var reply: Dictionary = await backend.ask_json(chat, {})
	assert_bool(reply["ok"]).is_false()
	assert_str(reply["error"]).contains("no canned reply")


func test_scripted_replies_come_first() -> void:
	FakeBackend.scripted = ["not json"]
	var reply: Dictionary = await backend.ask_json(Prompts.messages("an inn", {}, {}), {})
	assert_str(reply["text"]).is_equal("not json")
	assert_array(FakeBackend.scripted).is_empty()


func test_embeddings_are_deterministic_and_similar_for_shared_words() -> void:
	var vectors: Array = await backend.embed(["a wooden market stall", "a market stall with a canvas roof", "a stone well"])
	var again: Array = await backend.embed(["a wooden market stall"])
	assert_array(Array(vectors[0])).is_equal(Array(again[0]))
	assert_float(Vectors.cosine(vectors[0], vectors[1])).is_greater(Vectors.cosine(vectors[0], vectors[2]))
	assert_float(Vectors.cosine(vectors[0], vectors[0])).is_equal_approx(1.0, 0.0001)
