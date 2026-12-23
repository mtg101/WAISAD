extends GdUnitTestSuite
# gdlint: disable=max-line-length
## What's heard, played (SceneSound, from draft 39's heard), in the game with the fake AI: each layer
## the sound nearest its words by meaning from the list (the test's three sounds), none when nothing
## is near enough, and a layer fading out when its words go.

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const SceneSound = preload("res://scripts/scene/scene_sound.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

const HEARD := {
	"ends": "still travelling", "somewhere_new": false, "place": "", "riding": "aboard a boat", "weather": "clear and still",
	"heard": {"around": "wind in the reeds", "music": "a fiddler playing a jig"},
	"stretches": [{"length_m": 60, "turn_deg": 0, "climb_m": 0, "way": {"what": "a lane", "colour": "#806040", "water": false}, "way_width_m": 3, "hides_what_follows": false}],
	"ground": [{"where": "everywhere", "stretch": -1, "surface": {"what": "a field", "colour": "#50a040", "water": false}, "scatter": []}],
	"things": [], "particles": [], "light": {"sun_height_deg": 30, "sky_colour": "#a0b0c0", "cloud": 0.2, "haze": 0.1}, "only_mentioned": [],
}


func before_test() -> void:
	FakeBackend.think_seconds = 0.0  # each pick asked at once, whatever a test before left it at
	SceneSound.list_path = "res://tests/data/sounds/sounds.json"
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_sound_log")
	RunLog.new_file()


func after_test() -> void:
	SceneSound.list_path = "res://assets/sounds/sounds.json"
	FakeBackend.language_answer = {}
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


func _game(answer := HEARD) -> SceneGame:
	FakeBackend.language_answer = answer
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	add_child(game)
	for i in 200:
		if game.service != null and not game.reading and game.ride.scenes.size() > 0:
			break
		await get_tree().process_frame
	return game


func _sound(game: SceneGame) -> SceneSound:
	for child in game.get_children():
		if child is SceneSound:
			return child
	return null


func test_each_layer_plays_the_sound_nearest_its_words_and_fades_when_they_go() -> void:
	var game := await _game()
	var sound := _sound(game)
	assert_int(sound.sounds.size()).is_equal(4)
	for i in 900:
		if sound.picked.has("around") and sound.picked.has("music") and sound.picked.has("ride") and not sound.busy:
			break
		await get_tree().process_frame
	var state := ""
	if sound.picked.get("around", "") != "wind blowing in the reeds":  # (what it was doing, in the failure's report, as printing isn't shown on GitHub)
		state = "SOUND STATE: busy %s, reading %s, playing %s, wanted %s, picked %s, asker %s, stopped %s, think %s, nearest %s" % [
			sound.busy, game.reading, sound.playing, sound.wanted, sound.picked, sound.asker, sound.get("_stopped"), FakeBackend.think_seconds,
			await sound.nearest("wind in the reeds")]
	assert_str(sound.picked.get("around", "")).override_failure_message(state).is_equal("wind blowing in the reeds")
	assert_str(sound.picked.get("music", "")).is_equal("a fiddler playing a lively jig")
	assert_str(sound.picked.get("ride", "")).is_equal("")  # aboard a boat: nothing in the list near enough, so silence
	assert_object(sound.get_node_or_null("Sound_around")).is_not_null()
	assert_object(sound.get_node_or_null("Sound_ride")).is_null()
	# The fiddler stops: the music goes on as a backing tune for the moment, the one playing kept
	# (the fake storyteller picks the first on the shortlist, the tune playing now).
	var quiet := HEARD.duplicate(true)
	quiet["heard"]["music"] = ""
	FakeBackend.language_answer = quiet
	await game.narrate("The fiddler stops.")
	for i in 900:
		if str(sound.playing.get("music", "")).begins_with(SceneSound.BACKING) and not sound.busy:
			break
		await get_tree().process_frame
	assert_str(sound.picked.get("music", "")).is_equal("a fiddler playing a lively jig")
	assert_object(sound.get_node_or_null("Sound_music")).is_not_null()
	assert_str(FileAccess.get_file_as_string(RunLog.path())).contains('"backing":true')


func test_with_no_music_heard_a_backing_tune_always_plays() -> void:
	var quiet := HEARD.duplicate(true)
	quiet["heard"]["music"] = ""
	var game := await _game(quiet)
	var sound := _sound(game)
	for i in 900:
		if sound.picked.has("music") and not sound.busy:
			break
		await get_tree().process_frame
	assert_str(sound.playing.get("music", "")).starts_with(SceneSound.BACKING)
	assert_array(["a fiddler playing a lively jig", "a calm tune for travelling the road"]).contains([sound.picked.get("music", "")])  # one of the tunes, however far
	assert_object(sound.get_node_or_null("Sound_music")).is_not_null()


func test_each_layer_has_its_level_in_the_options() -> void:
	var game := await _game()
	var sound := _sound(game)
	var column: VBoxContainer = game._options["sound"]
	var sliders := {}
	for row in column.get_children():
		if row is HBoxContainer and row.get_child_count() > 1 and row.get_child(0) is Label and row.get_child(1) is HSlider:
			sliders[(row.get_child(0) as Label).text] = row.get_child(1)
	for called in SceneSound.CALLED.values():
		assert_bool(sliders.has(called)).is_true()
	var at_one := sound.loudness("music")
	(sliders[SceneSound.CALLED["music"]] as HSlider).value = 0.5
	assert_float(float(game.settings.get_value("scene", "sound_music"))).is_equal_approx(0.5, 0.001)  # kept for next time
	assert_float(sound.loudness("music")).is_equal_approx(at_one - 6.02, 0.05)  # half as loud
	assert_float(sound.loudness("around")).is_less(-12.0)  # under the storyteller


## The option to go quiet while the window's behind: the whole game silent when it loses the focus,
## heard again when it's back, and never silent with the option off.
func test_the_game_goes_quiet_while_its_window_is_behind() -> void:
	var game := await _game()
	var sound := _sound(game)
	var check: CheckButton = null
	for row in (game._options["sound"] as VBoxContainer).get_children():
		if row is HBoxContainer and row.get_child_count() > 1 and row.get_child(1) is CheckButton:
			check = row.get_child(1)
	assert_object(check).is_not_null()
	assert_bool(check.button_pressed).is_true()  # on unless turned off
	sound._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_bool(AudioServer.is_bus_mute(0)).is_true()
	sound._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_bool(AudioServer.is_bus_mute(0)).is_false()
	check.button_pressed = false
	assert_bool(bool(game.settings.get_value("scene", "quiet_behind"))).is_false()  # kept for next time
	sound._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_bool(AudioServer.is_bus_mute(0)).is_false()
	sound.muted = true  # (--mute: silent whatever the window)
	sound._hush()
	assert_bool(AudioServer.is_bus_mute(0)).is_true()
	sound.muted = false
	sound._hush()


## A long way with nothing more said (GitHub's slow run was long enough): the said scene is let go
## behind, and what's heard goes on with the way, not fading out.
func test_what_is_heard_goes_on_after_the_said_scene_is_let_go() -> void:
	var game := await _game()
	var sound := _sound(game)
	for i in 120:
		game.ride.step(1.0)  # 1.2 km at the ride's speed: fillers on fillers
	assert_int(game.ride.newest_said()).is_equal(-1)  # let go behind
	assert_str(sound.words_now()["around"]).is_equal("wind in the reeds")
	assert_str(sound.words_now()["music"]).is_equal("a fiddler playing a jig")


## What's ridden is heard keeping time with its speed (22 Dec): slower and quieter stopped, as it is at full speed.
func test_the_ride_sounds_as_fast_as_it_goes() -> void:
	var game := await _game()
	var sound := _sound(game)
	game.ride._speed = 0.0
	assert_float(sound.pace()).is_equal(0.0)
	assert_float(sound._pace_db()).is_equal(SceneSound.RIDE_STILL_DB)
	game.ride._speed = game.ride.SPEED
	assert_float(sound.pace()).is_equal(1.0)
	assert_float(sound._pace_db()).is_equal(0.0)


## Placed sounds: each thing near asked which sound it makes itself (the fake picks the nearest by
## meaning), heard from where it stands; a thing with nothing like its sound silent.
func test_a_thing_is_heard_from_where_it_stands() -> void:
	var with_things := HEARD.duplicate(true)
	with_things["heard"] = {"around": "", "music": ""}
	var thing := {"id": "cart", "what": "carriage wheels", "count": 1, "size_m": [2, 3, 2], "arrangement": "just one", "extent_m": 0, "facing_deg": 0, "facing_spread_deg": 0, "hangs_on": "",
		"at": {"stretch": 0, "along_m": 20, "bearing_deg": 90, "distance_m": 5, "height_m": 0}, "path": {"kind": "still", "speed_m_s": 0}, "colour": "#806040", "own_ground": {}}
	var silent := thing.duplicate(true)
	silent["id"] = "stone"
	silent["what"] = "a heap of grey stones"
	with_things["things"] = [thing, silent]
	var game := await _game(with_things)
	var sound := _sound(game)
	for i in 1500:
		if sound.made_sound.has("carriage wheels") and sound.made_sound.has("a heap of grey stones") and sound.placed.has("carriage wheels"):
			break
		await get_tree().process_frame
	var state := "made_sound %s, placed %s, near %s, busy %s, reading %s, playing %s, along %s, scenes %d, things %s" % [sound.made_sound, sound.placed, sound.things_near().keys(), sound.busy, game.reading, sound.playing, game.ride.along,
		game.ride.scenes.size(), game.ride.scenes.map(func(sc: Dictionary) -> int: return sc["answer"].get("things", []).size())]
	assert_str(str(sound.made_sound.get("carriage wheels", "?"))).override_failure_message(state).is_equal("carriage wheels rolling on a road")
	assert_str(str(sound.made_sound.get("a heap of grey stones", "?"))).is_equal("")
	assert_bool(sound.placed.has("carriage wheels")).is_true()
	assert_bool(sound.placed.has("a heap of grey stones")).is_false()
	var player: AudioStreamPlayer3D = sound.placed["carriage wheels"]
	var near: Node3D = sound.things_near()["carriage wheels"]
	assert_float(player.global_position.distance_to(near.global_position)).is_less(0.01)  # where the thing stands
	assert_str(FileAccess.get_file_as_string(RunLog.path())).contains('"event":"sound_placed"')
