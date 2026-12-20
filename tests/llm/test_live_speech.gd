extends GdUnitTestSuite
# gdlint: disable=max-line-length
# (gdUnit4 reads do_skip and skip_reason by name, so they keep those names)
# gdlint: disable=unused-argument
## Against the real speech model (whisper.cpp's server, started if it isn't running). Skipped
## unless WAISAD_LLM=1 (tools/run_tests.py --llm sets it), so they never run on GitHub. The
## recording's a synthesised voice (Windows' own), saying SAID.

const WhisperBackend = preload("res://scripts/voice/whisper_backend.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

const RECORDING := "res://tests/data/voice/road_to_the_inn.wav"
const SAID := "We took the road over the hill, past an old shrine, and at dusk we came to an inn by the river."
## The longest hearing a 7-second sentence may take, once the model's loaded.
const HEAR_BUDGET_MS := 5000  # small.en on the processor: about 3.5 s (20 Dec)


@warning_ignore("unused_parameter")
func test_whisper_hears_a_sentence(do_skip = OS.get_environment("WAISAD_LLM") != "1", skip_reason = "live LLM tests: run with --llm") -> void:
	var speech: Node = auto_free(WhisperBackend.new())
	add_child(speech)
	var warm: Dictionary = await speech.warm_up()
	assert_bool(warm["ok"]).override_failure_message("whisper not ready: %s" % warm["error"]).is_true()
	var heard: Dictionary = await speech.transcribe(FileAccess.get_file_as_bytes(RECORDING))
	RunLog.write("live_test", {"test": "speech", "warm_ms": warm["ms"], "ms": heard["ms"], "text": heard["text"]})
	print("Heard in %d ms (start %d ms): %s" % [heard["ms"], warm["ms"], heard["text"]])
	assert_bool(heard["ok"]).override_failure_message(str(heard["error"])).is_true()
	var said := FakeBackend.word_set(SAID)
	var got := FakeBackend.word_set(heard["text"])
	var missed := said.keys().filter(func(w): return not got.has(w))
	assert_int(missed.size()).override_failure_message("missed %s in: %s" % [missed, heard["text"]]).is_less_equal(1)
	assert_int(heard["ms"]).is_less(HEAR_BUDGET_MS)
