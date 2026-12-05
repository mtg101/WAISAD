extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The F1 trail: each run log event in plain words, with its time; problems and mends shown; road
## nobody narrated told apart from narrated road; the spec's parts; nothing for events said twice.

const Trail = preload("res://scripts/game/trail.gd")


func test_each_step_is_told_in_plain_words_with_its_time() -> void:
	var sent := Trail.lines({"t": "2026-12-05 19:40:12", "event": "sent", "said": "We pass a shrine."})
	assert_int(sent.size()).is_equal(1)
	assert_str(sent[0]).contains("19:40:12").contains("Sent to the storyteller").contains("We pass a shrine.")
	assert_str(Trail.lines({"event": "ask", "attempt": 1, "backend": "ollama llama3.1:8b"})[0]).contains("Asking ollama llama3.1:8b")
	assert_str(Trail.lines({"event": "ask", "attempt": 2, "why": "it left out the well"})[0]).contains("Asking again").contains("it left out the well")


func test_a_reply_shows_its_problems_and_what_was_mended() -> void:
	var reply := Trail.lines({"event": "reply", "attempt": 1, "ms": 4800, "ok": true, "problems": ["the well isn't built"], "repairs": ["kept the weather at clear"]})
	assert_int(reply.size()).is_equal(3)
	assert_str(reply[0]).contains("4.8 s").contains("1 problem")
	assert_str(reply[1]).contains("the well isn't built")
	assert_str(reply[2]).contains("Mended").contains("kept the weather")
	assert_str(Trail.lines({"event": "reply", "ok": false, "error": "timed out"})[0]).contains("timed out")


func test_road_nobody_narrated_is_told_apart() -> void:
	var filler: String = Trail.lines({"event": "road", "said": -1, "feature": "bend", "mode": "road", "scenery": ["woods"], "passing": []})[0]
	var narrated: String = Trail.lines({"event": "road", "said": 2, "feature": "hill_crest", "mode": "road", "scenery": ["hills"], "passing": ["shrine"]})[0]
	assert_str(filler).contains("nobody narrated it")
	assert_str(narrated).contains("hill crest").contains("passing shrine").contains("(narrated)")


func test_the_spec_is_laid_out() -> void:
	var spec := {"kind": "arrive", "time_of_day": {"from": "dusk", "to": "night"}, "weather": {"from": "clear", "to": "clear"},
		"place": {"type": "hamlet", "features": [{"id": "well", "asset": "well"}, {"id": "cottage", "asset": "building_cottage", "implied": true}]}, "twist": "The well is dry."}
	var out := "\n".join(PackedStringArray(Trail.lines({"event": "narration", "backend": "fake", "source": "llm", "attempts": 1, "ms": 0, "ok": true, "spec": spec, "substitutions": [{"asked": "hovel", "used": "building_hut"}], "missing": ["goat"]})))
	assert_str(out).contains("Spec").contains("time of day dusk to night").contains("cottage = building_cottage (implied)").contains("The well is dry.").contains("asked for hovel, used building_hut").contains("goat")
	assert_bool(out.contains("weather clear")).is_false()


func test_events_said_twice_are_not_shown() -> void:
	assert_array(Trail.lines({"event": "game_narration"})).is_empty()
