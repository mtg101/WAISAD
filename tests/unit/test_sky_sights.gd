extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Sights in the sky (M11): found in the narration's words; they stay while the time and weather
## do; each is shown only when it could be seen (a rainbow by day, out of the fog; the northern
## lights and shooting stars at night); and in the game, on the fake AI, a rainbow said is a
## rainbow in the sky, ahead of the traveller, that stays as the road goes on.

const SkySights = preload("res://scripts/look/sky_sights.gd")
const Atmosphere = preload("res://scripts/look/atmosphere.gd")
const Game = preload("res://scripts/game/game.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")


func test_sights_are_found_in_the_words() -> void:
	assert_array(SkySights.named("A rainbow arched over the valley.")).is_equal(["rainbow"])
	assert_array(SkySights.named("The Northern Lights rippled while a shooting star fell")).is_equal(["aurora", "shooting_stars"])
	assert_array(SkySights.named("Under a full moon the sky turned red")).is_equal(["full_moon", "red_sky"])
	# Not a word inside another word, and nothing in an ordinary narration.
	assert_array(SkySights.named("We rode past the paurora inn and on through the woods")).is_empty()


func test_sights_stay_while_the_time_and_weather_do() -> void:
	var earlier := {"time_of_day": "day", "weather": "clear", "sky": ["rainbow"]}
	assert_array(SkySights.after(earlier, {"time_of_day": "day", "weather": "clear"}, "On down the lane.")).is_equal(["rainbow"])
	assert_array(SkySights.after(earlier, {"time_of_day": "dusk", "weather": "clear"}, "The sun sank.")).is_empty()
	assert_array(SkySights.after(earlier, {"time_of_day": "day", "weather": "rain"}, "A rainbow over the rain")).is_equal(["rainbow"])
	assert_array(SkySights.after(earlier, {"time_of_day": "day", "weather": "clear"}, "and a comet")).is_equal(["rainbow", "shooting_stars"])


func test_a_mood_is_found_kept_and_replaced() -> void:
	assert_array(SkySights.named("We pass a creepy graveyard under a full moon")).is_equal(["full_moon", "eerie"])
	assert_str(SkySights.mood_in("The bridge creaks ominously")).is_equal("eerie")
	assert_str(SkySights.mood_in("A cheerful inn, after the bleak moor")).is_equal("cheerful")
	assert_str(SkySights.mood_in("We rode on through the woods")).is_equal("")
	var earlier := {"time_of_day": "dusk", "weather": "clear", "sky": ["red_sky", "eerie"]}
	var same := {"time_of_day": "dusk", "weather": "clear"}
	assert_array(SkySights.after(earlier, same, "On down the lane.")).is_equal(["red_sky", "eerie"])
	assert_array(SkySights.after(earlier, same, "We came to a jolly little inn.")).is_equal(["red_sky", "cheerful"])
	# The look: eerie is drained, dim and misty; cheerful bright; night stays night.
	var plain := Atmosphere.settings("dusk", "clear")
	var eerie := Atmosphere.settings("dusk", "clear", ["eerie"])
	assert_float(eerie["saturation"]).is_less(plain["saturation"])
	assert_float(eerie["mist"]).is_greater(plain["mist"])
	assert_float(eerie["fog_density"]).is_greater(plain["fog_density"])
	assert_float(Atmosphere.settings("dusk", "clear", ["cheerful"])["sun_energy"]).is_greater(plain["sun_energy"])
	assert_float(Atmosphere.settings("night", "clear", ["cheerful"])["sun_energy"]).is_less(plain["sun_energy"])
	assert_array(eerie.keys()).contains_exactly_in_any_order(plain.keys())


func test_each_sight_shows_only_when_it_could_be_seen() -> void:
	assert_float(Atmosphere.settings("day", "rain", ["rainbow"])["rainbow"]).is_equal(1.0)
	assert_float(Atmosphere.settings("night", "clear", ["rainbow"])["rainbow"]).is_equal(0.0)
	assert_float(Atmosphere.settings("day", "fog", ["rainbow"])["rainbow"]).is_equal(0.0)
	assert_float(Atmosphere.settings("night", "clear", ["aurora"])["aurora"]).is_greater(0.8)
	assert_float(Atmosphere.settings("day", "clear", ["aurora"])["aurora"]).is_equal(0.0)
	assert_float(Atmosphere.settings("night", "cloudy", ["shooting_stars"])["shooting"]).is_less(Atmosphere.settings("night", "clear", ["shooting_stars"])["shooting"])
	assert_float(Atmosphere.settings("dusk", "clear", ["red_sky"])["red_sky"]).is_equal(1.0)
	assert_float(Atmosphere.settings("night", "clear", ["full_moon"])["sun_size"]).is_greater(Atmosphere.settings("night", "clear")["sun_size"])
	# Nothing named, nothing there; and every look still has the same settings.
	for key in ["rainbow", "aurora", "shooting", "red_sky"]:
		assert_float(Atmosphere.settings("day", "clear")[key]).is_equal(0.0)
	assert_array(Atmosphere.settings("day", "clear", ["rainbow"]).keys()).contains_exactly_in_any_order(Atmosphere.settings("day", "clear").keys())


func test_the_sky_shows_a_sight_it_is_given() -> void:
	var atmosphere: Atmosphere = auto_free(Atmosphere.new())
	atmosphere.time_of_day = "day"
	add_child(atmosphere)
	atmosphere.rainbow_toward = Vector3(1, 0, 0)
	atmosphere.set_state("day", "rain", 0.0, ["rainbow"])
	atmosphere._process(0.1)
	assert_float(float(atmosphere.sky_material.get_shader_parameter("rainbow"))).is_equal(1.0)
	var centre: Vector3 = atmosphere.sky_material.get_shader_parameter("rainbow_centre")
	assert_float(centre.x).is_greater(0.9)
	assert_float(centre.y).is_less(0.0)


func test_in_the_game_a_rainbow_said_is_in_the_sky_and_stays() -> void:
	RunLog.folder = ProjectSettings.globalize_path("user://test_game_log")
	RunLog.new_file()
	Game.start_fake = true
	Game.world_path = "user://test_sky_world.json"
	var game: Node3D = auto_free(load("res://scenes/game.tscn").instantiate())
	add_child(game)
	while game.service == null or not game._entry.editable:
		await get_tree().process_frame
	game.journey.threaded = false
	# Scripted replies: a road at dusk under a clear sky, twice, then the fog coming down.
	var canned := func(file: String) -> String: return JSON.stringify(JSON.parse_string(FileAccess.get_file_as_string("res://data/canned/%s.json" % file))["spec"])
	FakeBackend.scripted = [canned.call("a_road_by_a_river"), canned.call("a_road_by_a_river"), canned.call("road_into_fog")]
	game.state["time_of_day"] = "dusk"
	game.state["weather"] = "clear"
	await game.narrate("We rode on down the lane and a rainbow arched over the fields")
	assert_array(game.state["sky"]).is_equal(["rainbow"])
	assert_array(game.atmosphere.sights).is_equal(["rainbow"])
	assert_float(float(game.atmosphere._to["rainbow"])).is_equal(1.0)
	await game.narrate("We kept on along the lane between the hedges")
	assert_array(game.state["sky"]).is_equal(["rainbow"])
	await game.narrate("On we went, and the fog came down")
	assert_array(game.state["sky"]).is_empty()
	FakeBackend.scripted = []
	Game.start_fake = false
	Game.world_path = "user://world.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_sky_world.json"))
