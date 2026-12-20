extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Journeys (SceneJourneys): each its own file; listed newest first by their last place; a new one;
## one found by its last place, or the newest; deleted only on a second press; the one save of
## before moved in as the first.

const SceneJourneys = preload("res://scripts/scene/scene_journeys.gd")
const SceneWorld = preload("res://scripts/scene/scene_world.gd")

const FOLDER := "user://test_journeys"
const OLD := "user://test_journeys_old_save.json"


func before_test() -> void:
	SceneJourneys.folder = FOLDER
	SceneJourneys.old_save = OLD
	_clear()


func after_test() -> void:
	_clear()
	SceneJourneys.folder = "user://journeys"
	SceneJourneys.old_save = "user://scene_world.json"


func _clear() -> void:
	if DirAccess.dir_exists_absolute(FOLDER):
		for f in DirAccess.get_files_at(FOLDER):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(FOLDER.path_join(f)))
	if FileAccess.file_exists(OLD):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OLD))


func _kept(file: String, last: String) -> void:
	var world: RefCounted = SceneWorld.open(file)
	world.data["last"] = last
	world.data["story"] = ["We set off.", "We arrive at %s." % last]
	world.save()


func test_journeys_are_listed_found_and_deleted() -> void:
	var old_world: RefCounted = SceneWorld.open(OLD)
	old_world.data["last"] = "the mill"
	old_world.data["story"] = ["We reach the mill."]
	old_world.save()
	var listed := SceneJourneys.journeys()  # the one save of before: the first journey
	assert_int(listed.size()).is_equal(1)
	assert_str(listed[0]["last"]).is_equal("the mill")
	assert_bool(FileAccess.file_exists(OLD)).is_false()
	var second := FOLDER.path_join("journey_b.json")
	_kept(second, "Kettlewick")
	assert_str(SceneJourneys.by_name("kettlewick")).is_equal(second)  # by its last place
	assert_str(SceneJourneys.by_name("the Mill")).is_equal(listed[0]["file"])
	assert_str(SceneJourneys.by_name("new")).starts_with(FOLDER.path_join("journey_"))
	assert_bool(FileAccess.file_exists(SceneJourneys.by_name("new"))).is_false()  # saved once something's told
	var picker: Control = auto_free(SceneJourneys.new())
	add_child(picker)
	picker._delete_pressed(second)  # asked again first
	assert_bool(FileAccess.file_exists(second)).is_true()
	picker._delete_pressed(second)
	assert_bool(FileAccess.file_exists(second)).is_false()
	assert_int(SceneJourneys.journeys().size()).is_equal(1)


## A stand-in for the game: only what choosing a journey asks of it (a storyteller to warm up).
class Game:
	extends Node

	func _ollama() -> Node:
		return Warm.new()


class Warm:
	extends Node

	func warm_up() -> Dictionary:
		return {}


func test_the_game_waits_while_a_journey_is_chosen() -> void:
	var game: Node = auto_free(Game.new())
	add_child(game)
	var chosen := [""]
	var choosing := func() -> void: chosen[0] = await SceneJourneys.choose(game, true)
	choosing.call()  # waits on the picker: the game isn't built yet, so its frames and keys mustn't run (F5 stopped on the missing ride)
	assert_bool(game.is_processing()).is_false()
	assert_bool(game.is_processing_input()).is_false()
	var layer: CanvasLayer = game.get_children().filter(func(c: Node) -> bool: return c is CanvasLayer)[0]
	layer.get_child(0).picked.emit("user://test_journeys/journey_x.json")
	assert_str(chosen[0]).is_equal("user://test_journeys/journey_x.json")
	assert_bool(game.is_processing()).is_true()
	assert_bool(game.is_processing_input()).is_true()


func _pad(picker: Control, button: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = button
	press.pressed = true
	picker._input(press)


func test_the_pad_moves_through_the_list_and_presses() -> void:
	var kept := FOLDER.path_join("journey_k.json")
	_kept(kept, "Kettlewick")
	var picker: Control = auto_free(SceneJourneys.new())
	add_child(picker)
	var got := [""]
	picker.picked.connect(func(file: String) -> void: got[0] = file)
	_pad(picker, JOY_BUTTON_DPAD_DOWN)  # to the kept journey
	_pad(picker, JOY_BUTTON_DPAD_RIGHT)  # to its Delete
	_pad(picker, JOY_BUTTON_A)
	assert_bool(FileAccess.file_exists(kept)).is_true()  # asked again first, and still on Delete
	_pad(picker, JOY_BUTTON_A)
	assert_bool(FileAccess.file_exists(kept)).is_false()
	_pad(picker, JOY_BUTTON_DPAD_UP)
	_pad(picker, JOY_BUTTON_A)  # begin a new journey
	assert_str(got[0]).starts_with(FOLDER.path_join("journey_"))
