extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The weather (SceneWeather, from draft 39), in the game with the fake AI: what falls everywhere
## falls round the camera wherever it goes, keeps falling while the weather's words stay the same,
## and stops when they change to weather with nothing falling; whatever else falls everywhere (leaves) falls too; the words are what the storyteller's
## told of the weather next.

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

const DRIZZLE := {
	"ends": "still travelling", "somewhere_new": false, "place": "", "riding": "in a cart", "weather": "a fine drizzle",
	"stretches": [{"length_m": 60, "turn_deg": 0, "climb_m": 0, "way": {"what": "a lane", "colour": "#806040", "water": false}, "way_width_m": 3, "hides_what_follows": false}],
	"ground": [{"where": "everywhere", "stretch": -1, "surface": {"what": "a field", "colour": "#50a040", "water": false}, "scatter": []}],
	"things": [], "particles": [{"what": "drizzle", "colour": "#c0c8d0", "per_m3": 0.02, "fall_m_s": 4, "where": "everywhere"}],
	"light": {"sun_height_deg": 20, "sky_colour": "#a0b0c0", "cloud": 0.9, "haze": 0.3}, "only_mentioned": [],
}


func before_test() -> void:
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_weather_log")
	RunLog.new_file()


func after_test() -> void:
	FakeBackend.language_answer = {}
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


func _game() -> SceneGame:
	FakeBackend.language_answer = DRIZZLE
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	add_child(game)
	for i in 200:
		if game.service != null and not game.reading and game.ride.scenes.size() > 0:
			break
		await get_tree().process_frame
	return game


func test_the_weather_falls_round_the_traveller_till_its_words_change() -> void:
	var game := await _game()
	var weather: Node3D = game.ride.weather
	assert_str(weather.words).is_equal("a fine drizzle")
	var falling := weather.get_node_or_null("Falling") as CPUParticles3D
	assert_object(falling).is_not_null()
	assert_float(falling.initial_velocity_min).is_equal_approx(4.0, 0.01)  # as fast as it falls
	assert_bool(falling.local_coords).is_false()  # left where it falls as the camera goes on
	game.ride.step(2.0)
	assert_vector(weather.position).is_equal_approx(game.ride.camera.position, Vector3(0.01, 0.01, 0.01))  # round the camera
	assert_str(game.state.get("weather", "")).is_equal("a fine drizzle")  # what the storyteller's told next
	# Said again without its drizzle: still drizzling.
	var on := DRIZZLE.duplicate(true)
	on["particles"] = []
	FakeBackend.language_answer = on
	await game.narrate("We roll on past a gate.")
	assert_object(weather.get_node_or_null("Falling")).is_not_null()
	# Cleared up: nothing falls.
	var clear := on.duplicate(true)
	clear["weather"] = "clear and bright"
	FakeBackend.language_answer = clear
	await game.narrate("The clouds break up.")
	assert_object(weather.get_node_or_null("Falling")).is_null()
	assert_str(FileAccess.get_file_as_string(RunLog.path())).contains('"event":"weather"')


func test_leaves_falling_everywhere_fall_though_the_weather_stays_the_same() -> void:
	var game := await _game()
	var weather: Node3D = game.ride.weather
	var leaves := DRIZZLE.duplicate(true)
	leaves["particles"] = [DRIZZLE["particles"][0], {"what": "golden leaves", "colour": "#d0a030", "per_m3": 0.005, "fall_m_s": 1, "where": "everywhere"}]
	FakeBackend.language_answer = leaves
	await game.narrate("Leaves come drifting down round us in the drizzle.")
	assert_str(weather.words).is_equal("a fine drizzle")
	assert_object(weather.get_node_or_null("Falling")).is_not_null()  # the drizzle
	assert_object(weather.get_node_or_null("Falling2")).is_not_null()  # and the leaves with it
