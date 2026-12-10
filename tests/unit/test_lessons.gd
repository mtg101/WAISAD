extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Lessons from retries: a narration the retry got right is kept, and put before a narration like
## it as a worked example when shown (the bench's --lessons; the game keeps them without showing
## them, since the third night); none are kept or used where nothing's opened (tests, the bench).

const Lessons = preload("res://scripts/narration/lessons.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const Prompts = preload("res://scripts/narration/prompts.gd")
const KEPT := "user://test_lessons.json"

## A journey that misses the bridge it names (the first reply), then gets it (the second).
const NARRATION := "We take the road over the old stone bridge and on past the mill."
const STATE := {"time_of_day": "day", "weather": "clear", "travel_mode": "road"}


func before_test() -> void:
	Lessons.open("")


func after_test() -> void:
	Lessons.open("")
	FakeBackend.scripted = []
	if FileAccess.file_exists(KEPT):
		DirAccess.remove_absolute(KEPT)


func _reply(segments: Array) -> String:
	return JSON.stringify({"meant": NARRATION, "ends": "past the mill", "kind": "travel", "time_of_day": {"from": "day", "to": "day"},
		"weather": {"from": "clear", "to": "clear"}, "narration_echo": ["over the old stone bridge", "past the mill"],
		"travel": {"mode": "road", "segments": segments}, "substitutions": []})


func _narrate(backend: Node) -> Dictionary:
	var service := NarrationService.new(backend)
	# A first reply that doesn't fit the schema (no such side): code can't mend that, so it's asked
	# again. (A bridge named and not built it now mends itself: Mends.)
	FakeBackend.scripted = [_reply([{"feature": "straight", "side": "nowhere", "scenery": ["meadow"], "passing": ["building_mill"]}]),
		_reply([{"feature": "bridge", "side": "either", "scenery": ["meadow"], "passing": ["bridge_stone"]},
			{"feature": "straight", "side": "either", "scenery": ["meadow"], "passing": ["building_mill"]}])]
	return await service.narrate(NARRATION, STATE)


func test_a_retry_got_right_is_kept_and_used_for_one_like_it() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	Lessons.open(KEPT)
	var result := await _narrate(backend)
	assert_int(result["attempts"]).is_equal(2)
	assert_int(Lessons.kept.size()).is_equal(1)
	assert_array(Lessons.kept[0]["problems"]).is_not_empty()
	assert_str(Lessons.kept[0]["told"]).contains(NARRATION)
	assert_str(Lessons.kept[0]["reply"]).contains("bridge_stone")
	# Kept in the file, but as the game opens it, not shown.
	Lessons.open(KEPT)
	assert_int(Lessons.kept.size()).is_equal(1)
	assert_array(await Lessons.examples(backend, "We take the road over the old stone bridge and past the mill.", false)).is_empty()
	# Shown, it's found for a narration like it, before it in the chat.
	Lessons.open(KEPT, true, true)
	var examples: Array = await Lessons.examples(backend, "We take the road over the old stone bridge and past the mill.", false)
	assert_int(examples.size()).is_equal(2)
	assert_str(examples[1]["content"]).contains("bridge_stone")
	var chat := Lessons.before(Prompts.messages("We take the road over the old stone bridge.", STATE, {}), examples)
	assert_array(chat.map(func(m): return m["role"])).is_equal(["system", "user", "assistant", "user"])
	# Not for one unlike it, or at a place.
	assert_array(await Lessons.examples(backend, "A storm breaks over the moor at midnight.", false)).is_empty()
	assert_array(await Lessons.examples(backend, NARRATION, true)).is_empty()
	# The same narration again replaces it.
	await _narrate(backend)
	assert_int(Lessons.kept.size()).is_equal(1)


func test_none_are_kept_where_nothing_is_opened_or_only_read() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	await _narrate(backend)
	assert_int(Lessons.kept.size()).is_equal(0)
	Lessons.open(KEPT, false)
	await _narrate(backend)
	assert_int(Lessons.kept.size()).is_equal(0)
	assert_bool(FileAccess.file_exists(KEPT)).is_false()


## When the checks change, a lesson is judged again before it's used: kept if still right, dropped
## if its first reply passes now (a check changed its mind) or its reply fails now.
func test_a_lesson_kept_under_other_checks_is_judged_again() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	Lessons.open(KEPT, true, true)
	await _narrate(backend)
	var service := NarrationService.new(backend)
	var lesson: Dictionary = Lessons.kept[0]
	assert_str(lesson["first"]).contains("building_mill").not_contains("bridge_stone")
	assert_str(lesson["checks"]).is_equal(Lessons.checks_now())
	# Still right: used, and marked as judged by the checks now.
	lesson["checks"] = "older checks"
	assert_int((await Lessons.examples(backend, NARRATION, false, service.still_right)).size()).is_equal(2)
	assert_str(lesson["checks"]).is_equal(Lessons.checks_now())
	# Its first reply passes now: the check that caught it has changed, so it goes.
	var first: String = lesson["first"]
	lesson["first"] = lesson["reply"]
	lesson["checks"] = "older checks"
	assert_array(await Lessons.examples(backend, NARRATION, false, service.still_right)).is_empty()
	assert_int(Lessons.kept.size()).is_equal(0)
	# Its reply fails now: it goes too. Without checks to ask (the bench's tools), nothing's judged.
	Lessons.kept = [lesson.merged({"reply": first, "first": "", "checks": "older checks"}, true)]
	assert_int((await Lessons.examples(backend, NARRATION, false)).size()).is_equal(2)
	assert_array(await Lessons.examples(backend, NARRATION, false, service.still_right)).is_empty()
	assert_int(Lessons.kept.size()).is_equal(0)
