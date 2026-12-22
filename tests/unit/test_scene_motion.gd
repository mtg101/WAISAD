extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Things move as they're said (SceneMotion): fliers circle their spot, each its own way round and up
## in the air flapping; things passing go across and come round; following keeps beside the traveller;
## spinning turns the whole unless a part's said; still things stay put.

const SceneRide = preload("res://scripts/scene/scene_ride.gd")
const SceneMotion = preload("res://scripts/scene/scene_motion.gd")
const TestSceneGame = preload("res://tests/unit/test_scene_game.gd")


func _ride_with(things: Array) -> Array:
	var ride: SceneRide = auto_free(SceneRide.new())
	add_child(ride)
	var answer := TestSceneGame.ANSWER.duplicate(true)
	answer["things"] = things
	ride.add(answer)
	var motion: SceneMotion = auto_free(SceneMotion.new())
	motion.ride = ride
	add_child(motion)
	motion.set_process(false)
	return [ride, motion]


func _thing(id: String, kind: String, more := {}) -> Dictionary:
	var thing: Dictionary = (TestSceneGame.ANSWER["things"][0] as Dictionary).duplicate(true)
	thing["id"] = id
	thing["what"] = id
	thing["path"] = {"kind": kind, "speed_m_s": 4, "heading_deg": 90, "for_m": 0, "what_spins": ""}
	thing.merge(more, true)
	return thing


func _pieces(ride: SceneRide, i: int) -> Array:
	var group: Node3D = ride.scenes[0]["node"].get_node("Made").get_meta("placed")[i]
	return group.get_children().filter(func(c: Node) -> bool: return c is Node3D and not c is Label3D)


func test_fliers_circle_their_spot_each_their_own_way_and_still_things_stay() -> void:
	var gulls := _thing("gulls", SceneMotion.FLYING, {"count": 4, "arrangement": "scattered", "extent_m": 20,
		"at": {"stretch": 0, "along_m": 30, "bearing_deg": 90, "distance_m": 10, "height_m": 12}})
	var cat := _thing("cat", "still")
	var made := _ride_with([gulls, cat])
	var ride: SceneRide = made[0]
	var motion: SceneMotion = made[1]
	var birds := _pieces(ride, 0)
	var still: Node3D = _pieces(ride, 1)[0]
	var drawn_at := still.transform
	motion.step(0.0)
	var homes := birds.map(func(b: Node3D) -> Vector3: return (b.get_meta("home") as Transform3D).origin)
	var radii := []
	for t in 40:
		motion.step(0.25)
		for b in birds.size():
			var from_home: Vector3 = (birds[b] as Node3D).position - homes[b]
			assert_float(Vector2(from_home.x, from_home.z).length()).is_between(SceneMotion.LEAST_CIRCLE_M * 0.69, SceneMotion.MOST_CIRCLE_M * 1.31)  # round its own spot
			assert_float(absf(from_home.y)).is_less_equal(SceneMotion.FLAP_BOB_M + 0.001)  # at its height, bobbing
			if t == 0:
				radii.append(snappedf(Vector2(from_home.x, from_home.z).length(), 0.1))
	assert_bool((birds[0] as Node3D).position.distance_to(homes[0]) > 1.0).is_true()  # it's moved
	var phases := birds.map(func(b: Node3D) -> float: return float(b.get_meta("phase")))
	assert_int(radii.filter(func(r: float) -> bool: return r == radii[0]).size()).override_failure_message("radii %s phases %s homes %s" % [radii, phases, homes]).is_less(birds.size())  # not all in step
	assert_object(still.transform).is_equal(drawn_at)  # a cat sits still


func test_a_flier_faces_the_way_it_goes_and_flaps_up_in_the_air() -> void:
	var gull := _thing("gull", SceneMotion.FLYING, {"at": {"stretch": 0, "along_m": 30, "bearing_deg": 90, "distance_m": 10, "height_m": 12}})
	var home := Transform3D(Basis.from_scale(Vector3(0.5, 0.5, 0.5)), Vector3(0, 12, 0))
	var a := SceneMotion.moved(SceneMotion.FLYING, home, gull, 0.3, 1.0)
	var b := SceneMotion.moved(SceneMotion.FLYING, home, gull, 0.3, 1.05)
	var forward := (a.basis * Vector3.RIGHT).normalized()  # a made shape faces +x
	assert_float(forward.dot((b.origin - a.origin).normalized())).is_greater(0.95)
	var heights := []
	for t in 20:
		heights.append(SceneMotion.moved(SceneMotion.FLYING, home, gull, 0.3, t * 0.05).basis.get_scale().y)
	assert_float(heights.max() - heights.min()).is_greater(0.05)  # flapping
	var dog := gull.duplicate(true)
	dog["at"]["height_m"] = 0
	var on_ground := Transform3D(Basis.from_scale(Vector3(0.5, 0.5, 0.5)), Vector3.ZERO)
	assert_float(SceneMotion.moved(SceneMotion.FLYING, on_ground, dog, 0.3, 0.37).basis.get_scale().y).is_equal_approx(0.5, 0.001)  # round in circles on the ground: no flapping


func test_passing_goes_across_and_comes_round_and_spinning_turns_unless_a_part_is_said() -> void:
	var heron := _thing("heron", SceneMotion.PASSING, {"path": {"kind": SceneMotion.PASSING, "speed_m_s": 10, "heading_deg": 0, "for_m": 50}})
	var home := Transform3D(Basis(), Vector3(5, 3, 7))
	var gone := []
	for t in 12:
		var at := SceneMotion.moved(SceneMotion.PASSING, home, heron, 0.0, t * 0.5)
		gone.append(at.origin.x - home.origin.x)
		assert_float(absf(at.origin.z - home.origin.z)).is_less(0.001)  # along the way's heading (0 here): across x
		assert_float(absf(at.origin.x - home.origin.x)).is_less_equal(25.001)  # within for_m, centred on where it was drawn
	assert_float(gone[1] - gone[0]).is_equal_approx(5.0, 0.001)  # 10 m/s
	assert_bool(gone.max() > 15.0 and gone.min() < -20.0).is_true()  # across and round again
	var wheel := _thing("wheel", SceneMotion.SPINNING)
	assert_object(SceneMotion.moved(SceneMotion.SPINNING, home, wheel, 0.0, 1.0).basis).is_not_equal(home.basis)
	assert_object(SceneMotion.moved(SceneMotion.SPINNING, home, wheel, 0.0, 1.0).origin).is_equal(home.origin)
	var mill := _thing("mill", SceneMotion.SPINNING, {"path": {"kind": SceneMotion.SPINNING, "speed_m_s": 2, "what_spins": "its sails"}})
	assert_object(SceneMotion.moved(SceneMotion.SPINNING, home, mill, 0.0, 1.0)).is_equal(home)  # a part can't turn alone yet: still


func test_following_keeps_beside_the_traveller() -> void:
	var dog := _thing("dog", SceneMotion.FOLLOWING, {"path": {"kind": SceneMotion.FOLLOWING, "speed_m_s": 0, "for_m": 0},
		"at": {"stretch": 0, "along_m": 4, "bearing_deg": 90, "distance_m": 3, "height_m": 0}})
	var made := _ride_with([dog])
	var ride: SceneRide = made[0]
	var motion: SceneMotion = made[1]
	var piece: Node3D = _pieces(ride, 0)[0]
	for i in 30:
		ride.step(0.1)
		motion.step(0.1)
	assert_float(ride.along).is_greater(5.0)
	assert_bool(piece.has_meta("following_from")).is_true()
	assert_float(piece.global_position.distance_to(ride.vehicle.global_position)).is_less_equal(SceneMotion.FOLLOW_BESIDE_M + 0.01)


## Particles move (the world going on): smoke rises from the top of what it comes from, bent
## downwind and fading; leaves fall from it; dust from nothing drawn drifts round the scene (what's
## everywhere is the weather's, round the traveller).
func test_particles_rise_from_the_top_of_their_thing_fall_or_drift() -> void:
	var SceneDrawer = load("res://scripts/scene/scene_drawer.gd")
	var answer := TestSceneGame.ANSWER.duplicate(true)
	answer["things"][0]["size_m"] = [4, 6, 7]
	answer["particles"] = [{"what": "smoke", "colour": "#808080", "per_m3": 0.01, "fall_m_s": -1, "where": "post"},
		{"what": "leaves", "colour": "#a06020", "per_m3": 0.01, "fall_m_s": 0.5, "where": "post"},
		{"what": "dust", "colour": "#c0b090", "per_m3": 0.0001, "fall_m_s": 0, "where": "the old mill"}]  # (nothing drawn by that id: round the scene's middle)
	var scene: Node3D = auto_free(SceneDrawer.draw(answer, {}, 1))
	var specks := scene.find_children("*", "CPUParticles3D", true, false)
	assert_int(specks.size()).is_equal(3)
	var smoke: CPUParticles3D = specks[0]
	var post: Node3D = scene.get_node("Made").get_meta("placed")[0]
	assert_float(smoke.position.y).is_equal_approx((post.get_meta("centre") as Vector3).y + 7.0, 0.01)  # from its top
	assert_object(smoke.direction).is_equal(Vector3.UP)
	assert_float(Vector2(smoke.gravity.x, smoke.gravity.z).length()).is_greater(0.0)  # downwind
	assert_float(smoke.color_ramp.get_color(1).a).is_equal(0.0)  # fading as it goes
	assert_object((specks[1] as CPUParticles3D).direction).is_equal(Vector3.DOWN)
	assert_float((specks[2] as CPUParticles3D).spread).is_equal(180.0)  # drifting, not falling
