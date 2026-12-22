extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The world ahead (scene_ride.gd, grow.gd): more of the same is drawn far ahead so the world doesn't
## end in sight, what's said takes the place of what's beyond about 120 m (seen at once, with time to make it), and
## what's newly drawn grows up out of the ground; drawn again as a design comes, only that thing grows.
## And a set-off read again as staying: back where it stopped, under the new sky.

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


## Stopped at a place, set off, and read again as staying: back where it stopped, under the new sky.
func test_read_again_as_staying_it_never_left() -> void:
	var ride := _ride()
	var there := TestSceneGame.ANSWER.duplicate(true)
	there.merge({"ends": "stopped or staying", "place": "Hartley's"}, true)
	ride.add(there)
	ride.be_there()
	var at := ride.along
	var leaving := TestSceneGame.ANSWER.duplicate(true)
	leaving["light"] = {"sun_height_deg": -1.0, "sun_going": "going down", "sky_colour": "#1a2a40"}
	ride.add(leaving)
	for i in 20:
		ride.step(0.5)
	assert_float(ride.along).is_greater(at)  # set off down the road
	var staying := leaving.duplicate(true)
	staying["ends"] = "stopped or staying"
	var lantern: Dictionary = (staying["things"][0] as Dictionary).duplicate(true)
	lantern.merge({"id": "lantern", "what": "a lantern brought out", "gives_light": "now"}, true)
	staying["things"] = [lantern]
	var said := ride.correct(ride.scenes[1]["node"], staying)
	assert_str(said["how"]).is_equal("back where it stopped")
	assert_int(ride.scenes.size()).is_equal(1)  # the road out gone
	assert_float(ride.along).is_equal_approx(at, 0.01)
	assert_bool(ride.stopped()).is_true()
	assert_str(str(ride.scenes[0]["answer"]["place"])).is_equal("Hartley's")
	assert_float(float(ride.scenes[0]["answer"]["light"]["sun_height_deg"])).is_equal(-1.0)  # night fell there
	var ids: Array = ride.scenes[0]["answer"]["things"].map(func(t): return t["id"])
	assert_bool(ids.has("lantern")).is_true()  # what the reading adds, there too
	assert_int(ids.size()).is_equal(there["things"].size() + 1)  # and the place's own kept
