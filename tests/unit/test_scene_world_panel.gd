extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The world, shown (SceneWorldPanel): what the storyteller's told next, word for word as the prompt
## says it, then the facts as the game holds them, from the newest said scene.

const SceneWorldPanel = preload("res://scripts/scene/scene_world_panel.gd")
const Language = preload("res://scripts/narration/language.gd")


class FakeVehicle extends Node:
	var words := "in a horse-drawn carriage"
	var span := Vector3(6.0, 2.4, 1.8)


class FakeWeather extends Node:
	var words := "a fine drizzle"
	var falling: Array = [{"what": "rain", "where": "everywhere"}]


class FakeRide extends Node:
	var scenes: Array = []
	var along := 420.0
	var stop_at := INF
	var vehicle := FakeVehicle.new()
	var weather := FakeWeather.new()

	func newest_said() -> int:
		for k in range(scenes.size() - 1, -1, -1):
			if not scenes[k]["filler"]:
				return k
		return -1


class FakeGame extends Node:
	var state := {"where": "Hartley", "riding": "in a horse-drawn carriage", "time_of_day": "a time when the sun is 30° above the horizon", "weather": "a fine drizzle", "clock": "about 9 in the morning", "heading": "north-east"}
	var ride := FakeRide.new()
	var designs := {"stone church": {"parts": [{}], "made": "user://made/stone_church_1.glb"}, "in a horse-drawn carriage": {"parts": [{}]}}
	var world = null


const ANSWER := {"stretches": [{"length_m": 300, "way": {"what": "a cobbled lane", "water": false}, "way_width_m": 4}],
	"ground": [{"where": "left", "surface": {"what": "a meadow"}, "lie": "level", "scatter": [{"what": "buttercups"}]}],
	"things": [{"what": "stone church", "count": 1, "size_m": [10, 20, 24], "at": {"distance_m": 40, "bearing_deg": 70}}, {"what": "sheep", "count": 12, "size_m": [0.6, 1.2, 0.9], "at": {"distance_m": 30, "bearing_deg": -80}}],
	"light": {"sun_height_deg": 30, "sun_going": "climbing", "sky_colour": "#8fb8e0", "cloud": 0.4, "haze": 0.1},
	"far_off": [{"what": "blue hills", "height_m": 300, "distance_m": 9000, "bearing_deg": 10, "colour": "#7a8aa0"}]}


func _game() -> FakeGame:
	var game: FakeGame = auto_free(FakeGame.new())
	game.ride.scenes = [{"filler": false, "answer": ANSWER}, {"filler": true, "answer": {}}]
	add_child(game)
	return game


func _section(parts: Array, heading: String) -> Array:
	for part in parts:
		if part["heading"] == heading:
			return part["lines"].map(func(line): return line["text"])
	return []


func test_the_storyteller_is_told_word_for_word_what_the_prompt_says() -> void:
	var game := _game()
	var told: String = _section(SceneWorldPanel.sections(game), "Told to the storyteller next")[0]
	var state := SceneWorldPanel.told(game, ANSWER)
	assert_str(Language.prompt("we ride on", state)).contains(told)
	assert_str(told).contains("Hartley").contains("north-east").contains("stone church on the right")


func test_the_facts_as_the_game_holds_them() -> void:
	var parts := SceneWorldPanel.sections(_game())
	assert_str(" ".join(_section(parts, "The sky"))).contains("about 9 in the morning").contains("30° up, climbing")
	assert_str(" ".join(_section(parts, "The weather"))).contains("a fine drizzle").contains("Falling: rain")
	assert_str(" ".join(_section(parts, "Where"))).contains("Hartley").contains("420 m ridden")
	assert_str(" ".join(_section(parts, "Riding"))).contains("in a horse-drawn carriage").contains("designed")
	assert_str(" ".join(_section(parts, "The way and the ground"))).contains("a cobbled lane, 4 m wide").contains("buttercups, scattered")
	var things := _section(parts, "Things here")
	assert_int(things.size()).is_equal(2)
	assert_str(things[0]).contains("stone church").contains("24.0 m tall").contains("on the right").contains("made from a picture")
	assert_str(things[1]).contains("sheep ×12").contains("on the left").contains("a block")
	assert_str(" ".join(_section(parts, "Far off"))).contains("blue hills").contains("9.0 km off")


func test_each_thing_line_keeps_its_words_for_doing_it_over() -> void:
	for part in SceneWorldPanel.sections(_game()):
		if part["heading"] == "Things here":
			assert_array(part["lines"].map(func(line): return line["thing"])).is_equal(["stone church", "sheep"])


func test_shown_safely_as_bbcode_and_before_any_scene() -> void:
	var game := _game()
	game.ride.scenes = []
	var text := SceneWorldPanel.bbcode(SceneWorldPanel.sections(game))
	assert_str(text).contains("Told to the storyteller next").contains("nothing")
	assert_str(SceneWorldPanel.bbcode([{"heading": "x", "lines": [{"text": "a [b]bold[/b] sign", "thing": ""}]}])).contains("[lb]b]")
