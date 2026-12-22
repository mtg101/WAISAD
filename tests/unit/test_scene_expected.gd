extends GdUnitTestSuite
# gdlint: disable=max-line-length
## What's expected filled in (SceneExpected): asked once the newest scene's settled, with the
## narration and what was drawn; what it says is added to the scene where it is (other things, scatter
## on the ground on its side, side ways drawn off the way), and it's asked once a scene.

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const SceneExpected = preload("res://scripts/scene/scene_expected.gd")
const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")

## A crossroads with an inn and elms (the answer the paper prompt is written for: tools/expected_try.py --paper).
const FIXED := "res://tests/data/expected_answer.json"
const PAPER := "res://tests/data/expected_prompt_e10.txt"

const EXPECTED := {
	"things": [{"id": "cottages", "what": "a thatched cottage", "count": 3, "size_m": [6, 5, 5], "arrangement": "in a line", "extent_m": 30, "facing_deg": 90, "hangs_on": "",
		"at": {"stretch": 0, "along_m": 60, "bearing_deg": -80, "distance_m": 10, "height_m": 0}, "colour": "#c0a080"}],
	"scatter": [{"where": "left", "what": "a daisy", "per_100_m2": 20, "height_m": 0.1}],
	"side_ways": [{"stretch": 0, "along_m": 30, "side": "right", "angle_deg": 90, "length_m": 40, "width_m": 2.5, "what": "a farm track", "colour": "#907050"}],
}


var village: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXED))["answer"]


func before_test() -> void:
	FakeBackend.think_seconds = 0.0
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_expected_log")
	RunLog.new_file()


func after_test() -> void:
	FakeBackend.language_answer = {}
	FakeBackend.expected = {}
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


func test_the_ask_is_the_measured_drafts_word_for_word() -> void:
	var fixed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXED))
	var told := SceneExpected.drawn(village)
	assert_str(told).contains("an inn at 40m along stretch 0, right, 12m off")
	assert_str(told).contains("a meadow (left), with buttercups scattered")
	assert_str(SceneExpected.prompt(str(fixed["narration"]), village)).is_equal(FileAccess.get_file_as_string(PAPER))


func test_what_is_expected_is_added_to_the_scene_and_drawn() -> void:
	var better := SceneExpected.merged(village, EXPECTED)
	assert_int(better["things"].size()).is_equal(3)
	assert_array(better["ground"][0]["scatter"]).has_size(2)  # the daisies on the left only, with its buttercups
	assert_array(better["ground"][1]["scatter"]).is_empty()
	assert_array(better["expected"]["side_ways"]).contains_exactly(["a farm track"])
	var scene := SceneDrawer.draw(better, {})
	var side := scene.get_node_or_null("SideWay") as MeshInstance3D
	assert_object(side).is_not_null()
	assert_float(side.position.z).is_greater(5.0)  # off to the right of a way heading along x
	assert_float((side.mesh as BoxMesh).size.x).is_equal_approx(40.0, 0.01)
	scene.free()


func test_the_game_asks_once_the_scene_is_settled_and_adds_it() -> void:
	FakeBackend.language_answer = village
	FakeBackend.expected = EXPECTED
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	add_child(game)
	var answer := {}
	for i in 300:
		await get_tree().process_frame
		var last: int = game.ride.newest_said() if game.ride != null else -1
		answer = game.ride.scenes[last]["answer"] if last >= 0 else {}
		if answer.has("expected"):
			break
	assert_array(answer.get("expected", {}).get("things", [])).contains_exactly(["a thatched cottage"])
	assert_bool(game.wanted_order.has("a thatched cottage")).is_true()  # designed and made like any other
	var node: Node3D = game.ride.scenes[game.ride.newest_said()]["node"]
	assert_object(node.get_node_or_null("SideWay")).is_not_null()
	FakeBackend.expected = {"things": [{"what": "a well"}]}
	for i in 30:
		await get_tree().process_frame
	assert_array(game.ride.scenes[game.ride.newest_said()]["answer"]["expected"]["things"]).contains_exactly(["a thatched cottage"])  # asked once


func test_side_ways_move_with_a_long_way_shown_only_at_its_end() -> void:
	var long := village.duplicate(true)
	long["stretches"] = [{"length_m": 1000, "turn_deg": 0, "climb_m": 0, "way": {"what": "a road", "colour": "#806040", "water": false}, "way_width_m": 4, "hides_what_follows": false},
		{"length_m": 100, "turn_deg": 0, "climb_m": 0, "way": {"what": "a lane", "colour": "#806040", "water": false}, "way_width_m": 3, "hides_what_follows": false}]
	long["side_ways"] = [{"stretch": 0, "along_m": 100, "what": "passed long ago"}, {"stretch": 0, "along_m": 900, "what": "near the end"}, {"stretch": 1, "along_m": 50, "what": "on the lane"}]
	var shown := SceneDrawer.in_sight(long)
	var whats: Array = shown["side_ways"].map(func(s: Dictionary) -> String: return s["what"])
	assert_array(whats).contains_exactly(["near the end", "on the lane"])
	assert_int(int(shown["side_ways"][0]["stretch"])).is_equal(0)
	assert_float(float(shown["side_ways"][0]["along_m"])).is_equal_approx(900.0 - (1100.0 - SceneDrawer.SHOWN), 0.01)
	assert_int(int(shown["side_ways"][1]["stretch"])).is_equal(1)


func test_a_way_crossing_on_both_sides_is_one_line_through_the_way() -> void:
	var crossing := village.duplicate(true)
	crossing["side_ways"] = [{"stretch": 0, "along_m": 40, "side": "both", "angle_deg": 60, "length_m": 30, "width_m": 3, "what": "a railway line", "colour": "#505050", "water": false}]
	var scene := SceneDrawer.draw(crossing, {})
	var strips: Array = scene.find_children("SideWay*", "MeshInstance3D", false, false)
	assert_int(strips.size()).is_equal(2)
	var a: Vector3 = (strips[0] as Node3D).position
	var b: Vector3 = (strips[1] as Node3D).position
	var junction := Vector3(40.0, 0.0, 0.0)
	var ja := Vector2(a.x - junction.x, a.z - junction.z).normalized()
	var jb := Vector2(b.x - junction.x, b.z - junction.z).normalized()
	assert_float(ja.dot(jb)).is_equal_approx(-1.0, 0.01)  # out either side in one straight line
	scene.free()


## A thing the expected question adds that was shaped in an earlier play is drawn shaped at once, not
## as a block (22 Dec: after a restart the horses, cats and well stayed blocks, nothing queued).
func test_an_added_thing_shaped_before_comes_shaped() -> void:
	SceneMaker.fake_folder = "user://test_scene_expected_made"
	DirAccess.make_dir_recursive_absolute(SceneMaker.fake_folder)
	var box := {"shape": "box", "size_m": [1, 1, 1], "at_m": [0, 0, 0], "turn_deg": [0, 0, 0], "colour": "#806040"}
	var kept := FileAccess.open(SceneMaker.fake_folder.path_join("designs.json"), FileAccess.WRITE)
	kept.store_string(JSON.stringify({"a thatched cottage": {"looks": "", "parts": [box, box.merged({"at_m": [0, 1, 0]}, true)]}}))
	kept.close()
	FakeBackend.language_answer = village
	FakeBackend.expected = EXPECTED
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	add_child(game)
	var answer := {}
	for i in 300:
		await get_tree().process_frame
		var last: int = game.ride.newest_said() if game.ride != null else -1
		answer = game.ride.scenes[last]["answer"] if last >= 0 else {}
		if answer.has("expected"):
			break
	var cottages: Node3D = game.ride.scenes[game.ride.newest_said()]["node"].find_child("cottages", true, false)
	var drawn := cottages.get_child(0)
	for f in DirAccess.get_files_at(SceneMaker.fake_folder):
		DirAccess.remove_absolute(SceneMaker.fake_folder.path_join(f))
	SceneMaker.fake_folder = "user://made_fake"
	assert_int(drawn.get_child_count()).is_equal(2)  # its two kept parts, not one block
