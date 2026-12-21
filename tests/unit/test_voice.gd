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
const RunLog = preload("res://scripts/util/run_log.gd")
const OptionsPanel = preload("res://scripts/game/options_panel.gd")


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
	Settings.save_to(settings)  # back where they came from
	assert_str(Settings.load_from(at).get_value("voice", "narration")).is_equal("push")
	# Loaded from nowhere (tests, --say, autoplay): never saved, so the player's options stay theirs.
	var player_had := Settings.load_from(at)
	player_had.set_value("scene", "storyteller_volume", 0.4)
	Settings.save_to(player_had)
	var nowhere := Settings.load_from("")
	nowhere.set_value("scene", "storyteller_volume", 2.0)
	Settings.save_to(nowhere)
	assert_float(float(Settings.load_from(at).get_value("scene", "storyteller_volume"))).is_equal(0.4)
	assert_bool(FileAccess.file_exists(Settings.path) and float(Settings.load_from().get_value("scene", "storyteller_volume")) == 2.0).is_false()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(at))


## The storyteller's voice choice: greyed until the speaker has the voices, then each said plainly,
## the kept one (or the server's own, "") picked, and picking one hands back its id; its volume slider set as kept and handing back each change.
func test_the_storytellers_voice_choice_fills_from_the_voices_found() -> void:
	var column := VBoxContainer.new()
	column.add_child(Label.new())
	var picked := []
	var pick := OptionsPanel.voice_row(column, func(id: String) -> void: picked.append(id))
	assert_bool(pick.disabled).is_true()
	OptionsPanel.fill_voices(pick, [], "")
	assert_bool(pick.disabled).is_true()
	OptionsPanel.fill_voices(pick, ["af_heart", "bf_emma", "bm_fable"], "")
	assert_bool(pick.disabled).is_false()
	assert_str(pick.get_item_text(0)).is_equal("Heart (American woman)")
	assert_str(pick.get_item_text(2)).is_equal("Fable (British man)")
	assert_int(pick.selected).is_equal(2)
	pick.item_selected.emit(1)
	assert_array(picked).is_equal(["bf_emma"])
	var heard := []
	var slider := OptionsPanel.volume_row(column, 0.6, func(loud: float) -> void: heard.append(loud))
	assert_float(slider.value).is_equal_approx(0.6, 0.001)
	slider.value_changed.emit(1.5)
	assert_float(heard[-1]).is_equal_approx(1.5, 0.001)
	column.free()
