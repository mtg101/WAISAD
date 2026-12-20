extends GdUnitTestSuite
# gdlint: disable=max-line-length
## What the traveller rides in (SceneVehicle), in the game with the fake AI: seen from behind and
## above, designed and made as any thing is, at the answer's size, and changed when something else
## is boarded.

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const SceneVehicle = preload("res://scripts/scene/scene_vehicle.gd")
const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")

const ANSWER := {
	"ends": "still travelling", "somewhere_new": false, "place": "", "riding": "in a cart",
	"stretches": [{"length_m": 60, "turn_deg": 30, "climb_m": 2, "way": {"what": "a lane", "colour": "#806040", "water": false}, "way_width_m": 3, "hides_what_follows": false}],
	"ground": [{"where": "everywhere", "stretch": -1, "surface": {"what": "a field", "colour": "#50a040", "water": false}, "scatter": []}],
	"things": [{"id": "post", "what": "a post by the lane", "count": 2, "size_m": [0.5, 0.5, 2], "arrangement": "in a line", "extent_m": 10, "facing_deg": 0, "hangs_on": "",
		"at": {"stretch": 0, "along_m": 30, "bearing_deg": 90, "distance_m": 4, "height_m": 0}, "path": {"kind": "still", "speed_m_s": 0}, "colour": "#806040"}],
	"particles": [], "light": {"sun_height_deg": 20, "sky_colour": "#a0b0d0", "cloud": 0.2, "haze": 0.1}, "only_mentioned": [],
}


func before_test() -> void:
	FakeBackend.language_answer = ANSWER
	SceneMaker.fake_folder = "user://test_scene_vehicle_made"
	SceneMaker.fake_seconds = 0.2
	_clear_made()
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_vehicle_log")
	RunLog.new_file()


func after_test() -> void:
	_clear_made()
	SceneMaker.fake_folder = "user://made_fake"
	FakeBackend.language_answer = {}
	FakeBackend.language_ends = ""
	FakeBackend.think_seconds = 0.0
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


func _clear_made() -> void:
	for f in DirAccess.get_files_at(SceneMaker.fake_folder):
		DirAccess.remove_absolute(SceneMaker.fake_folder.path_join(f))


func _game() -> SceneGame:
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	add_child(game)
	for i in 200:
		if game.service != null and not game.reading and game.ride.scenes.size() > 0:
			break
		await get_tree().process_frame
	return game


## What's ridden: a block under the camera at once, behind and below it; then its design and its
## made shape, as any thing's; and boarding something else changes it.
func test_what_is_ridden_is_seen_from_behind_and_changes_when_boarded() -> void:
	SceneMaker.fake_seconds = 60.0  # not made from a picture yet: its design shows
	var game := await _game()
	var vehicle: Node3D = game.ride.vehicle
	assert_str(vehicle.words).is_equal("in a cart")
	assert_int(vehicle.get_node("Ride").get_child_count()).is_equal(1)  # a block, at once
	game.ride.step(1.0)
	var eye := game.ride.camera.global_position
	var forward := -game.ride.camera.global_transform.basis.z
	assert_float(eye.y).is_greater(vehicle.global_position.y + vehicle.span.y)  # above it
	assert_float(Vector2(forward.x, forward.z).dot(Vector2(vehicle.global_position.x - eye.x, vehicle.global_position.z - eye.z))).is_greater(0.0)  # it's in front
	assert_float(Vector2(eye.x, eye.z).distance_to(Vector2(vehicle.global_position.x, vehicle.global_position.z))).is_greater(vehicle.span.x * 0.5)  # behind it, not in it
	for i in 300:
		if game.designs.get("in a cart", {}).has("parts"):
			break
		await get_tree().process_frame
	await get_tree().process_frame
	assert_int(vehicle.get_node("Ride").get_child_count()).is_equal(2)  # the fake design's post and ball
	var boarded := ANSWER.duplicate(true)
	boarded["riding"] = "aboard a barge"
	boarded["riding_size_m"] = [5, 20, 3]
	FakeBackend.language_answer = boarded
	await game.narrate("We board a barge.")
	assert_str(vehicle.words).is_equal("aboard a barge")
	assert_vector(vehicle.span).is_equal_approx(Vector3(20, 3, 5), Vector3(0.05, 0.05, 0.05))  # the answer's size: 20 m long, 3 high, 5 wide
	assert_str(FileAccess.get_file_as_string(RunLog.path())).contains('"riding":"aboard a barge"')


func test_a_shape_made_crossways_is_turned_to_run_along_the_way() -> void:
	var shape := Node3D.new()
	var hull := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.5, 0.8, 4.0)  # made from a picture of its side: long across the way
	hull.mesh = box
	shape.add_child(hull)
	SceneVehicle.lengthwise(shape, Vector3(4.0, 0.8, 1.6))  # a boat 4 m long, 1.6 wide
	var turned := SceneDrawer.extent_of(shape).size
	assert_float(turned.x).is_equal_approx(4.0, 0.01)
	assert_float(turned.z).is_equal_approx(1.5, 0.01)
	SceneVehicle.lengthwise(shape, Vector3(4.0, 0.8, 1.6))  # already lengthwise: left as it is
	assert_float(SceneDrawer.extent_of(shape).size.x).is_equal_approx(4.0, 0.01)
	shape.free()
