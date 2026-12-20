extends GdUnitTestSuite
# gdlint: disable=max-line-length
## A like thing stands in (scene_stand_ins.gd), with the fake AI: a thing said and not yet made is
## drawn as a made thing near it in meaning (the fake embedder: shared words; the fake storyteller
## picks the first on its shortlist), kept through its design, till its own is made; nothing near,
## nothing asked.

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const SceneStandIns = preload("res://scripts/scene/scene_stand_ins.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const TestSceneGame = preload("res://tests/unit/test_scene_game.gd")

const SAID := "a post by the lane"
const LIKE := "a post by the road"
const SHAPE := "res://tests/data/made_post.glb"


func before_test() -> void:
	FakeBackend.language_answer = TestSceneGame.ANSWER
	SceneMaker.fake_folder = "user://test_scene_stand_ins_made"
	SceneMaker.fake_seconds = 30.0  # its own shape not made while the test looks
	DirAccess.make_dir_recursive_absolute(SceneMaker.fake_folder)
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_stand_ins_log")
	RunLog.new_file()


func after_test() -> void:
	for f in DirAccess.get_files_at(SceneMaker.fake_folder):
		DirAccess.remove_absolute(SceneMaker.fake_folder.path_join(f))
	SceneMaker.fake_folder = "user://made_fake"
	SceneMaker.fake_seconds = 0.2
	FakeBackend.language_answer = {}


func _game() -> SceneGame:
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	add_child(game)
	for i in 200:
		if game.service != null and not game.reading and game.ride.scenes.size() > 0:
			break
		await get_tree().process_frame
	return game


func _until(game: SceneGame, done: Callable) -> void:
	var until := Time.get_ticks_msec() + 5000
	while not done.call() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	assert_object(game).is_not_null()


func test_a_like_thing_made_stands_in_till_its_own_is_made() -> void:
	var game := await _game()
	game.maker.kept[LIKE] = SHAPE
	await game.narrate("We ride on past another post.")
	await _until(game, func(): return game.designs.get(SAID, {}).has("stand_in"))
	assert_str(str(game.designs[SAID]["stand_in"])).is_equal(SHAPE)
	await _until(game, func(): return game.designs[SAID].has("parts"))
	assert_str(str(game.designs[SAID].get("stand_in", ""))).is_equal(SHAPE)  # kept through its design
	var node: Node3D = game.ride.scenes[game.ride.newest_said()]["node"]
	var thing: Node3D = node.get_node("Made").get_meta("placed")[0]
	var mesh := (thing.get_child(0) as Node3D).find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	assert_bool(mesh.mesh is ArrayMesh).is_true()  # the made shape, not blocks or the design's parts
	var logged := FileAccess.get_file_as_string(RunLog.path())
	assert_str(logged).contains("\"event\":\"stand_in\"")
	assert_str(logged).contains("\"picked\":\"%s\"" % LIKE)


func test_nothing_near_nothing_stands_in() -> void:
	var game := await _game()
	game.maker.kept.clear()
	game.maker.kept["red barn"] = SHAPE
	game.stand_ins.want("a lantern")
	await _until(game, func(): return FileAccess.get_file_as_string(RunLog.path()).contains("\"words\":\"a lantern\""))
	assert_bool(game.designs.get("a lantern", {}).has("stand_in")).is_false()
	assert_str(FileAccess.get_file_as_string(RunLog.path())).contains("\"shortlist\":[]")


func test_the_pick_comes_from_the_shortlist() -> void:
	var asked: FakeBackend = auto_free(FakeBackend.new())
	add_child(asked)
	assert_str(await SceneStandIns.ask(asked, "a horse", ["a dog barking"])).is_equal("a dog barking")  # the fake picks the first on its list
	assert_float(SceneStandIns.cosine(PackedFloat32Array([1, 0]), PackedFloat32Array([1, 0]))).is_equal(1.0)
	assert_dict(SceneStandIns.shapes_of({"made": "a.glb", "parts": [], "stand_in": "b.glb"})).is_equal({"made": "a.glb", "stand_in": "b.glb"})
