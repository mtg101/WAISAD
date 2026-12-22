extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Inspecting a thing at a place (SceneInspect): stopped, a thing is picked, the view circles it (the
## left stick across, nearer and further up and down), hops to the next, and goes back to what's
## ridden on B or on setting off. Travelling, nothing can be picked.

const SceneRide = preload("res://scripts/scene/scene_ride.gd")
const SceneInspect = preload("res://scripts/scene/scene_inspect.gd")
const SceneNames = preload("res://scripts/scene/scene_names.gd")
const TestSceneGame = preload("res://tests/unit/test_scene_game.gd")
const SceneControls = preload("res://scripts/scene/scene_controls.gd")


class FakeGame extends Node:
	var ride: SceneRide
	var menu_shown := false

	func keys_free() -> bool:
		return false

	func _show_options(on: bool) -> void:
		menu_shown = on


func _inspecting(stops: bool) -> SceneInspect:
	var game: FakeGame = auto_free(FakeGame.new())
	game.ride = SceneRide.new()
	game.add_child(game.ride)
	add_child(game)
	var answer := TestSceneGame.ANSWER.duplicate(true)
	if stops:
		answer["ends"] = "stopped or staying"
	game.ride.add(answer)
	if stops:
		game.ride.be_there()
	else:
		game.ride.step(0.1)
	var inspect := SceneInspect.new()
	game.add_child(inspect)
	return inspect


func test_stopped_a_thing_is_circled_and_let_go() -> void:
	var inspect := _inspecting(true)
	var ride := inspect.ride
	var posts := inspect.pieces()
	assert_int(posts.size()).is_equal(2)  # the two posts by the lane
	var centre := SceneNames._box(posts[0]).get_center()
	ride.camera.look_at_from_position(centre + Vector3(10, 4, 0), centre)  # seen, in the middle
	assert_object(inspect.under(ride.camera.unproject_position(centre))).is_same(posts[0])  # picked where it's seen
	ride.camera.look_at_from_position(centre - Vector3(10, -4, 0), centre - Vector3(20, 0, 0))  # looking away from it
	assert_object(inspect.under(Vector2(-500, -500))).is_null()  # nothing there
	assert_object(inspect.dot_colour()).is_equal(SceneInspect.DOT_FREE)  # nothing under the dot: white
	ride.camera.look_at_from_position(centre + Vector3(10, 4, 0), centre)
	assert_object(inspect.dot_colour()).is_equal(SceneInspect.DOT_ON)  # a post under the dot: green
	inspect.hold(posts[0])
	assert_str(inspect.held_words).is_equal("a post by the lane")
	for i in 60:
		ride.step(0.05)
	var from := ride.camera.global_position - centre
	assert_float(Vector2(from.x, from.z).length()).is_equal_approx(ride.orbit_distance, 0.5)  # circling it
	var angle := ride.orbit_angle
	ride.orbit_turn = 1.0
	ride.step(0.5)
	assert_float(ride.orbit_angle).is_not_equal(angle)  # round it
	var far := ride.orbit_distance
	ride.move_view(5.0)
	assert_float(ride.orbit_distance).is_equal(far + 5.0)  # further off
	assert_bool(inspect.hop(1)).is_true()
	assert_object(inspect.held).is_not_same(posts[0])  # the other post
	inspect.let_go()
	assert_bool(ride.orbiting).is_false()
	for i in 30:
		ride.step(0.05)
	assert_float(ride.camera.global_position.distance_to(ride.vehicle.global_position)).is_less(15.0)  # back by what's ridden


func test_travelling_nothing_is_picked() -> void:
	var inspect := _inspecting(false)
	var centre := SceneNames._box(inspect.pieces()[0]).get_center() if not inspect.pieces().is_empty() else Vector3.ZERO
	assert_bool(inspect.pick_at(inspect.ride.camera.unproject_position(centre))).is_false()
	assert_bool(inspect.ride.orbiting).is_false()


## The controls on screen: only what works now, the pad's or the keys'.
func test_the_controls_shown_are_only_what_works_now() -> void:
	var travelling := "\n".join(SceneControls.lines(true, false, false, true))
	assert_str(travelling).contains("Right stick: look round").contains("Hold Y: talk").not_contains("inspect").not_contains("LB / RB")
	var stopped := "\n".join(SceneControls.lines(true, true, false, false))
	assert_str(stopped).contains("A: inspect the thing under the dot").not_contains("talk")
	var inspecting := "\n".join(SceneControls.lines(true, true, true, true))
	assert_str(inspecting).contains("Left stick: round it").contains("LB / RB").contains("back to the carriage").contains("under the dot instead")
	var keys := "\n".join(SceneControls.lines(false, true, false, true))
	assert_str(keys).contains("Click a thing: inspect it").contains("Hold Alt: talk").contains("Tab: the map").not_contains("stick")


## The menu has a button on screen too, for the mouse (Russell, 22 Dec).
func test_the_menu_button_opens_the_menu() -> void:
	var game: FakeGame = auto_free(FakeGame.new())
	add_child(game)
	var controls := SceneControls.new()
	game.add_child(controls)
	controls.menu_button.pressed.emit()
	assert_bool(game.menu_shown).is_true()


## The window kept inside the screen's room (22 Dec: the typing box under the taskbar): as it is if it
## fits, else shrunk and centred; nothing said of the room (headless), left alone.
func test_the_window_is_kept_inside_the_screen() -> void:
	var room := Rect2i(0, 0, 1920, 1032)  # a 1080 screen less its taskbar
	assert_object(SceneControls.fit_window(Vector2i(1600, 900), Vector2i(100, 50), room)).is_equal(Rect2i(100, 50, 1600, 900))
	var fitted := SceneControls.fit_window(Vector2i(1922, 1112), Vector2i(0, 0), room)
	assert_int(fitted.size.y + SceneControls.TITLE_PX).is_less_equal(room.size.y)
	assert_int(fitted.size.x).is_less_equal(room.size.x)
	assert_bool(room.encloses(Rect2i(fitted.position - Vector2i(0, SceneControls.TITLE_PX), fitted.size + Vector2i(0, SceneControls.TITLE_PX)))).is_true()
	assert_object(SceneControls.fit_window(Vector2i(3000, 2000), Vector2i(5, 5), Rect2i())).is_equal(Rect2i(5, 5, 3000, 2000))
