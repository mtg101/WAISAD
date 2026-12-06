extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Voice narration (M8): push to talk by Alt or the controller's top button (and not by Alt with
## another key, or a tap), the recording as whisper wants it, what whisper hears cleaned up, the
## options kept, and in the game: what was heard shows, then it's narrated, unless it's changed.

const PushToTalk = preload("res://scripts/voice/push_to_talk.gd")
const Recorder = preload("res://scripts/voice/recorder.gd")
const SpeechBackend = preload("res://scripts/voice/speech_backend.gd")
const FakeSpeech = preload("res://scripts/voice/fake_speech.gd")
const Settings = preload("res://scripts/game/settings.gd")
const Game = preload("res://scripts/game/game.gd")
const RunLog = preload("res://scripts/util/run_log.gd")


static func _key(keycode: Key, pressed: bool, ctrl := false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = pressed
	event.ctrl_pressed = ctrl
	return event


static func _pad(button: JoyButton, pressed: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	return event


func test_alt_held_and_let_go_sends() -> void:
	var ptt := PushToTalk.new()
	assert_str(ptt.handle(_key(KEY_ALT, true), 1000)).is_equal("start")
	assert_str(ptt.handle(_key(KEY_ALT, false), 3000)).is_equal("send")
	assert_str(ptt.handle(_key(KEY_SPACE, true), 3100)).is_equal("")
	assert_str(ptt.handle(_key(KEY_CTRL, true), 3200)).is_equal("")


func test_the_controllers_top_button_sends() -> void:
	var ptt := PushToTalk.new()
	assert_str(ptt.handle(_pad(JOY_BUTTON_Y, true), 0)).is_equal("start")
	assert_str(ptt.handle(_key(KEY_ALT, true), 100)).is_equal("")
	assert_str(ptt.handle(_pad(JOY_BUTTON_Y, false), 2000)).is_equal("send")
	assert_str(ptt.handle(_pad(JOY_BUTTON_A, true), 2100)).is_equal("")


func test_alt_with_another_key_or_a_tap_is_dropped() -> void:
	var ptt := PushToTalk.new()
	# Alt+Tab: dropped as Tab goes down, and letting go sends nothing.
	ptt.handle(_key(KEY_ALT, true), 0)
	assert_str(ptt.handle(_key(KEY_TAB, true), 500)).is_equal("drop")
	assert_str(ptt.handle(_key(KEY_TAB, true), 600)).is_equal("")
	assert_str(ptt.handle(_key(KEY_ALT, false), 2000)).is_equal("")
	# AltGr (Ctrl with Alt): not talking at all.
	assert_str(ptt.handle(_key(KEY_ALT, true, true), 3000)).is_equal("")
	assert_str(ptt.handle(_key(KEY_ALT, false), 4000)).is_equal("")
	# A tap.
	ptt.handle(_key(KEY_ALT, true), 5000)
	assert_str(ptt.handle(_key(KEY_ALT, false), 5000 + PushToTalk.SHORTEST_MS - 50)).is_equal("drop")
	# Losing the window while holding it.
	ptt.handle(_key(KEY_ALT, true), 6000)
	assert_str(ptt.reset()).is_equal("drop")
	assert_str(ptt.reset()).is_equal("")


func test_a_recording_is_16_khz_mono_wav() -> void:
	var frames := PackedVector2Array()
	for i in 48000:
		var v := sin(i * TAU * 440.0 / 48000.0) * 0.5
		frames.append(Vector2(v, v))
	var samples := Recorder.to_mono(frames, 48000.0, Recorder.RATE)
	assert_int(samples.size()).is_equal(16000)
	var loudest := 0.0
	for s in samples:
		loudest = maxf(loudest, absf(s))
	assert_float(loudest).is_between(0.4, 0.51)
	var wav := Recorder.wav(samples, Recorder.RATE)
	assert_str(wav.slice(0, 4).get_string_from_ascii()).is_equal("RIFF")
	assert_str(wav.slice(8, 12).get_string_from_ascii()).is_equal("WAVE")
	assert_int(wav.decode_u16(22)).is_equal(1)
	assert_int(wav.decode_u32(24)).is_equal(16000)
	assert_int(wav.decode_u32(40)).is_equal(32000)
	assert_int(wav.size()).is_equal(44 + 32000)
	# 44.1 kHz comes down too.
	assert_int(Recorder.to_mono(frames.slice(0, 44100), 44100.0, Recorder.RATE).size()).is_equal(16000)


func test_what_whisper_hears_is_cleaned_up() -> void:
	assert_str(SpeechBackend.clean(" We took the road over the hill.\n")).is_equal("We took the road over the hill.")
	assert_str(SpeechBackend.clean("[BLANK_AUDIO]")).is_equal("")
	assert_str(SpeechBackend.clean(" (wind blowing) We came to an inn. *coughs*")).is_equal("We came to an inn.")


func test_the_options_are_kept() -> void:
	var at := "user://test_settings.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(at))
	var settings := Settings.load_from(at)
	assert_str(settings.get_value("voice", "narration")).is_equal("push")
	settings.set_value("voice", "narration", "off")
	Settings.save_to(settings, at)
	assert_str(Settings.load_from(at).get_value("voice", "narration")).is_equal("off")
	settings.set_value("voice", "narration", "shouting")
	Settings.save_to(settings, at)
	assert_str(Settings.load_from(at).get_value("voice", "narration")).is_equal("push")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(at))


func _start() -> Node3D:
	RunLog.folder = ProjectSettings.globalize_path("user://test_game_log")
	RunLog.new_file()
	Game.start_fake = true
	Game.world_path = ""
	Game.heard_seconds = 0.2
	Settings.path = ""
	var game: Node3D = auto_free(load("res://scenes/game.tscn").instantiate())
	add_child(game)
	while game.service == null or not game._entry.editable or game.speech_state != "ready":
		await get_tree().process_frame
	game.journey.threaded = false
	return game


func after() -> void:
	Settings.path = "user://settings.cfg"
	Game.heard_seconds = 1.5
	FakeSpeech.heard = []
	FakeSpeech.up = true
	FakeSpeech.started = false


func test_whisper_makes_room_for_a_shape_and_alt_brings_it_back() -> void:
	# Started by the game: it's let go of while a shape's made, and started again after.
	FakeSpeech.up = false
	var game := await _start()
	assert_bool(game.speech.started_here()).is_true()
	game.workshop.queue = ["signpost"]
	await game.workshop.work_now()
	for i in 10:
		await get_tree().process_frame
	assert_bool(game.workshop.has_shape("signpost")).is_true()
	assert_str(game.speech_state).is_equal("ready")
	assert_bool(FakeSpeech.up).is_true()
	# Resting (as while shaping): Alt stops the shape and brings whisper back instead of listening.
	await game._rest_speech()
	assert_str(game.speech_state).is_equal("resting")
	assert_bool(FakeSpeech.up).is_false()
	assert_str(game._hint.text).contains("Alt")
	game._input(_key(KEY_ALT, true))
	assert_bool(game.recorder.is_listening()).is_false()
	assert_str(game._status.text).contains("starting again")
	for i in 10:
		await get_tree().process_frame
	assert_str(game.speech_state).is_equal("ready")
	game._input(_key(KEY_ALT, false))
	# Whisper someone else started is left alone.
	FakeSpeech.started = false
	await game._rest_speech()
	assert_str(game.speech_state).is_equal("ready")
	FakeSpeech.started = false


func test_what_was_heard_shows_then_is_narrated() -> void:
	# Started by the game, through the models' manager (this crashed the game once: it read the
	# warm-up's time under the wrong name).
	FakeSpeech.up = false
	var game := await _start()
	assert_str(game.speech_state).is_equal("ready")
	FakeSpeech.up = true
	FakeSpeech.heard = ["We took the road over the hill, past a shrine"]
	await game.hear(PackedByteArray(), 2.0)
	assert_str(game._entry.text).is_equal("We took the road over the hill, past a shrine")
	assert_str(game._status.text).contains("Heard")
	for i in 120:
		await get_tree().process_frame
		if not game.last_result.is_empty():
			break
	assert_bool(game.last_result.is_empty()).override_failure_message("never narrated").is_false()
	assert_str(game._entry.text).is_equal("")


func test_changing_what_was_heard_holds_it_back() -> void:
	var game := await _start()
	FakeSpeech.heard = ["At dusk we came to an in by the river"]
	await game.hear(PackedByteArray())
	# (as typing does: setting it from code doesn't say it's changed)
	game._entry.insert_text_at_caret("n")
	game._entry.text_changed.emit(game._entry.text)
	for i in 30:
		await get_tree().process_frame
	assert_bool(game.last_result.is_empty()).is_true()
	assert_str(game._status.text).contains("Enter")
	# Nothing heard: nothing's put in the box.
	FakeSpeech.heard = ["[BLANK_AUDIO]"]
	game._entry.text = ""
	await game.hear(PackedByteArray())
	assert_str(game._entry.text).is_equal("")


func test_push_to_talk_listens_and_the_options_turn_it_off() -> void:
	var game := await _start()
	game._input(_key(KEY_ALT, true))
	assert_bool(game.recorder.is_listening()).is_true()
	assert_str(game._status.text).contains("Listening")
	game._input(_key(KEY_TAB, true))
	assert_bool(game.recorder.is_listening()).is_false()
	game._input(_key(KEY_ALT, false))
	# Esc opens the options; "always on" can't be chosen yet; off means Alt does nothing.
	game._input(_key(KEY_ESCAPE, true))
	assert_bool(game._options.visible).is_true()
	assert_bool(game._voice_choice.is_item_disabled(2)).is_true()
	game._voice_choice.select(0)
	game._voice_choice.item_selected.emit(0)
	assert_str(game.voice()).is_equal("off")
	game._input(_key(KEY_ESCAPE, true))
	assert_bool(game._options.visible).is_false()
	game._input(_key(KEY_ALT, true))
	assert_bool(game.recorder.is_listening()).is_false()
