extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The world ahead (scene_ride.gd, grow.gd): more of the same is drawn far ahead so the world doesn't
## end in sight, what's said takes the place of what's beyond about 120 m (seen at once, with time to make it), and
## what's newly drawn grows up out of the ground; drawn again as a design comes, only that thing grows.

const SceneRide = preload("res://scripts/scene/scene_ride.gd")
const TestSceneGame = preload("res://tests/unit/test_scene_game.gd")


func _ride() -> SceneRide:
	var ride: SceneRide = auto_free(SceneRide.new())
	add_child(ride)
	return ride


func test_more_of_the_same_far_ahead_gives_way_to_what_is_said() -> void:
	var ride := _ride()
	ride.add(TestSceneGame.ANSWER)
	for i in 20:
		ride.step(0.0)
	assert_float(ride._way_left()).is_greater_equal(SceneRide.LEFT)  # drawn far ahead, a piece a frame
	assert_bool(ride.scenes[-1]["filler"]).is_true()
	ride.along = float(ride.scenes[1]["start"]) + 5.0  # into the first piece of more of the same
	var said := ride.add(TestSceneGame._windmill())
	var at: float = ride.scenes[ride.newest_said()]["start"]
	assert_object(ride.scenes[-1]["node"]).is_same(said)  # what wasn't reached gave way
	assert_float(at - ride.along).is_between(SceneRide.SAID_AHEAD - SceneRide.GOES_ON, SceneRide.SAID_AHEAD)  # seen at once, time to make its things


func test_what_is_drawn_grows_in_and_only_what_changed_grows_again() -> void:
	var ride := _ride()
	var node := ride.add(TestSceneGame.ANSWER)
	var post: Node3D = node.get_node("Made").get_child(0)
	assert_float(post.scale.y).is_less(0.5)  # growing up out of the ground
	await get_tree().create_timer(1.7).timeout
	assert_float(post.scale.y).is_equal_approx(1.0, 0.01)
	ride.redraw(node, "something else")
	assert_float((node.get_node("Made").get_child(0) as Node3D).scale.y).is_equal_approx(1.0, 0.01)  # not what changed
	ride.redraw(node, "a post by the lane")
	assert_float((node.get_node("Made").get_child(0) as Node3D).scale.y).is_less(0.5)
