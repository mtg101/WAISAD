extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The scene drawer: it turns the language's numbers into shapes, and never reads a word. A thing
## goes where its `at` says, at its size, as many as its count; the way turns as its stretches say;
## a design's parts are its shapes; and words it doesn't know change nothing.

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")

const ANSWER := {
	"ends": "still travelling",
	"stretches": [{"length_m": 40, "turn_deg": 90, "climb_m": 4, "way": {"what": "a track", "colour": "#806040", "water": false}, "way_width_m": 3}],
	"ground": [
		{"where": "left", "stretch": 0, "surface": {"what": "a meadow", "colour": "#40a040", "water": false}, "scatter": [{"what": "a stone", "per_100_m2": 1.0}]},
		{"where": "right", "stretch": 0, "surface": {"what": "a pond", "colour": "#2040a0", "water": true}, "scatter": []},
	],
	"things": [{"id": "t", "what": "a tall box", "count": 3, "size_m": [2, 2, 6], "arrangement": "in a line", "extent_m": 20, "facing_deg": 0, "hangs_on": "",
		"at": {"stretch": 0, "along_m": 20, "bearing_deg": 90, "distance_m": 10, "height_m": 0}, "path": {"kind": "still", "speed_m_s": 0}, "colour": "#ff0000"}],
	"particles": [{"what": "specks", "colour": "#ffffff", "per_m3": 0.001, "fall_m_s": 2, "where": "everywhere"}],
	"light": {"sun_height_deg": 30, "sky_colour": "#8090c0", "cloud": 0.5, "haze": 0.3},
}
const DESIGN := {"parts": [
	{"shape": "box", "size_m": [1, 3, 1], "at_m": [0, 0, 0], "turn_deg": [0, 0, 0], "colour": "#ff0000"},
	{"shape": "cone", "size_m": [1.2, 1, 1.2], "at_m": [0, 3, 0], "turn_deg": [0, 0, 0], "colour": "#00ff00"},
]}


func test_the_way_turns_and_climbs_as_its_stretches_say() -> void:
	var way := SceneDrawer.way_points(ANSWER["stretches"])
	var end: Vector3 = way["points"][-1]
	assert_float(way["headings"][-1]).is_equal_approx(90.0, 0.01)
	assert_float(end.y).is_equal_approx(4.0, 0.01)
	# A quarter circle of 40 m: it ends about 25.5 m ahead and 25.5 m to the right.
	assert_float(end.x).is_equal_approx(25.5, 0.5)
	assert_float(end.z).is_equal_approx(25.5, 0.5)


func test_a_thing_goes_where_its_at_says() -> void:
	var way := SceneDrawer.way_points([{"length_m": 100, "turn_deg": 0, "climb_m": 0}])
	var spot: Vector3 = SceneDrawer.place_of({"stretch": 0, "along_m": 50, "bearing_deg": 90, "distance_m": 10, "height_m": 5}, way)[0]
	assert_float(spot.x).is_equal_approx(50.0, 2.1)
	assert_float(spot.z).is_equal_approx(10.0, 0.01)  # right of the way
	assert_float(spot.y).is_equal_approx(5.0, 0.01)
	var left: Vector3 = SceneDrawer.place_of({"stretch": 0, "along_m": 50, "bearing_deg": -90, "distance_m": 10, "height_m": 0}, way)[0]
	assert_float(left.z).is_equal_approx(-10.0, 0.01)
	var at_end: Vector3 = SceneDrawer.place_of({"stretch": -1, "along_m": 0, "bearing_deg": 0, "distance_m": 0, "height_m": 0}, way)[0]
	assert_float(at_end.x).is_equal_approx(100.0, 0.01)


func test_a_design_is_built_from_its_shapes() -> void:
	var made: Node3D = auto_free(SceneDrawer.build_design(DESIGN))
	assert_int(made.get_child_count()).is_equal(2)
	assert_object((made.get_child(1) as MeshInstance3D).mesh).is_instanceof(CylinderMesh)
	assert_float(((made.get_child(1) as MeshInstance3D).mesh as CylinderMesh).top_radius).is_equal(0.0)
	assert_float(SceneDrawer.extent_of(made).size.y).is_equal_approx(4.0, 0.01)
	var plain: Node3D = auto_free(SceneDrawer.build_design({}))
	assert_int(plain.get_child_count()).is_equal(1)


func test_a_design_made_from_a_picture_is_that_shape() -> void:
	# A 1 x 3 x 1 m post (tests/data/made_post.glb), as tools/made/shape.py writes them: y up, its colours on its corners.
	var design := DESIGN.duplicate(true)
	design["made"] = ProjectSettings.globalize_path("res://tests/data/made_post.glb")
	var made: Node3D = auto_free(SceneDrawer.build_design(design))
	assert_int(made.get_child_count()).is_equal(1)
	assert_float(SceneDrawer.extent_of(made).size.y).is_equal_approx(3.0, 0.01)
	assert_float(SceneDrawer.extent_of(made).position.y).is_equal_approx(0.0, 0.01)
	assert_bool(((made.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).vertex_color_use_as_albedo).is_true()
	# No file there: its parts, as before.
	design["made"] = "C:/nowhere/missing.glb"
	var parts: Node3D = auto_free(SceneDrawer.build_design(design))
	assert_int(parts.get_child_count()).is_equal(2)


func test_a_thing_is_as_many_and_about_as_big_as_said() -> void:
	var scene: Node3D = auto_free(SceneDrawer.draw(ANSWER, {"a tall box": DESIGN}))
	var group: Node3D = scene.find_child("t", true, false)
	assert_int(group.get_child_count()).is_equal(3)
	var one: Node3D = group.get_child(0)
	assert_float(SceneDrawer.extent_of(one).size.y * one.scale.y).is_equal_approx(6.0, 0.01)  # the height said, whatever its design's shape
	# In a line 20 m long, beside a way turning towards it: bent as the way bends, so its ends nearer than 20 m.
	assert_float((group.get_child(0) as Node3D).position.distance_to((group.get_child(2) as Node3D).position)).is_between(8.0, 19.0)


func test_a_long_thing_is_as_long_as_said_and_a_line_runs_along_the_way() -> void:
	# Judged maps: an 80 m hedge came out a small square, and houses in a line facing the road ran across it.
	var answer := {"stretches": [{"length_m": 200, "turn_deg": 0, "climb_m": 0, "way_width_m": 4}], "things": [
		{"id": "h", "what": "h", "count": 1, "size_m": [1, 80, 2], "arrangement": "just one", "extent_m": 0, "facing_deg": 0,
			"at": {"stretch": 0, "along_m": 100, "bearing_deg": 90, "distance_m": 6, "height_m": 0}},
		{"id": "r", "what": "r", "count": 4, "size_m": [8, 6, 5], "arrangement": "in a line", "extent_m": 60, "facing_deg": 90,
			"at": {"stretch": 0, "along_m": 100, "bearing_deg": -90, "distance_m": 6, "height_m": 0}}]}
	var scene: Node3D = auto_free(SceneDrawer.draw(answer, {}))
	var length := 0.0
	for piece in scene.find_child("h", true, false).get_children():
		var box := (piece as Node3D).transform * SceneDrawer.extent_of(piece)
		length += box.size.x  # along the way, as it faces
		assert_float(box.size.y).is_equal_approx(2.0, 0.01)
		assert_float((piece as Node3D).position.z).is_equal_approx(6.5, 0.01)  # its near side 6 m out
	assert_float(length).is_equal_approx(80.0, 0.01)
	# On a bending way, the hedge bends with it: every piece as far from the way.
	answer["stretches"] = [{"length_m": 200, "turn_deg": 90, "climb_m": 0, "way_width_m": 4}]
	var bent: Node3D = auto_free(SceneDrawer.draw(answer, {}))
	var way: Array = bent.get_meta("way")["points"]
	for piece in bent.find_child("h", true, false).get_children():
		var p := (piece as Node3D).position
		var nearest: float = way.map(func(w: Vector3) -> float: return Vector2(w.x - p.x, w.z - p.z).length()).min()
		assert_float(nearest).is_between(5.5, 7.5)
	var row: Node3D = scene.find_child("r", true, false)
	var first: Vector3 = (row.get_child(0) as Node3D).position
	var last: Vector3 = (row.get_child(3) as Node3D).position
	assert_float(absf(last.x - first.x)).is_equal_approx(60.0, 0.01)
	assert_float(last.z).is_equal_approx(first.z, 0.01)


func test_what_is_beside_the_way_is_off_it_and_what_is_ahead_stays_on_it() -> void:
	# Judged maps: a 30 m cliff said to be 5 m to the right straddled the way; a scattering spilled across it.
	var answer := {"stretches": [{"length_m": 200, "turn_deg": 0, "climb_m": 0, "way_width_m": 6}], "things": [
		{"id": "c", "what": "c", "count": 1, "size_m": [30, 20, 15], "arrangement": "just one", "extent_m": 0, "facing_deg": 0,
			"at": {"stretch": 0, "along_m": 100, "bearing_deg": 90, "distance_m": 5, "height_m": 0}},
		{"id": "s", "what": "s", "count": 30, "size_m": [1, 1, 1], "arrangement": "scattered", "extent_m": 40, "facing_deg": 0,
			"at": {"stretch": 0, "along_m": 100, "bearing_deg": -90, "distance_m": 1, "height_m": 0}},
		{"id": "a", "what": "a", "count": 1, "size_m": [8, 2, 6], "arrangement": "just one", "extent_m": 0, "facing_deg": 0,
			"at": {"stretch": 0, "along_m": 150, "bearing_deg": 0, "distance_m": 0, "height_m": 0}}]}
	var scene: Node3D = auto_free(SceneDrawer.draw(answer, {}))
	var cliff: Node3D = scene.find_child("c", true, false).get_child(0)
	var box := cliff.transform * SceneDrawer.extent_of(cliff)
	assert_float(box.position.z).is_equal_approx(5.0, 0.01)  # its near side 5 m from the way, as said
	for one in scene.find_child("s", true, false).get_children():
		assert_float((one as Node3D).position.z).is_less(-3.0)  # all of it on the left, none on the way
	assert_float((scene.find_child("a", true, false).get_child(0) as Node3D).position.z).is_equal_approx(0.0, 0.01)


func test_one_thing_ringing_round_goes_all_the_way_round() -> void:
	# Judged maps: a town's wall, one thing in a ring 30 m round, was a single small block.
	var answer := {"stretches": [{"length_m": 100, "turn_deg": 0, "climb_m": 0, "way_width_m": 4}], "things": [
		{"id": "w", "what": "w", "count": 1, "size_m": [2, 2, 8], "arrangement": "ring round", "extent_m": 30, "facing_deg": 0,
			"at": {"stretch": -1, "along_m": 0, "bearing_deg": 0, "distance_m": 0, "height_m": 0}}]}
	var scene: Node3D = auto_free(SceneDrawer.draw(answer, {}))
	var wall: Node3D = scene.find_child("w", true, false)
	assert_int(wall.get_child_count()).is_greater_equal(8)
	var all_round := 0.0
	for piece in wall.get_children():
		var p := (piece as Node3D).position
		assert_float(Vector2(p.x - 100.0, p.z).length()).is_equal_approx(30.0, 0.01)
		all_round += (piece as Node3D).scale.x * SceneDrawer.extent_of(piece).size.x
	assert_float(all_round).is_equal_approx(TAU * 30.0, 0.5)  # the pieces' lengths make up the ring


func test_a_cluster_spreads_as_wide_as_said() -> void:
	# A playtest's forest: twelve trees in a cluster 15 m wide were drawn in half that, as one tree.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var widest := 0.0
	for arrangement in ["cluster", "scattered"]:
		for k in 40:
			var v := SceneDrawer._arranged(arrangement, k, 40, 30.0, rng)
			assert_float(v.length()).is_less_equal(15.0)
			widest = maxf(widest, v.length())
	assert_float(widest).is_greater(12.0)
	# Each its own way (draft 42): a group with a spread faces every which way within it, the same each
	# time it's drawn; with none, all one way (22 Dec: a town's horses, pigeons and cats all faced one way).
	var flock := (ANSWER["things"][0] as Dictionary).merged({"id": "geese", "count": 8, "arrangement": "scattered", "facing_spread_deg": 180}, true)
	var turns := {}
	var geese: Node3D = auto_free(SceneDrawer._thing(flock, {}, SceneDrawer.way_points(ANSWER["stretches"]), rng))
	for one in geese.get_children():
		turns[snappedf((one as Node3D).rotation_degrees.y, 1.0)] = true
	assert_int(turns.size()).is_greater(5)
	assert_float(SceneDrawer._own_turn(flock, 3, 180.0)).is_equal(SceneDrawer._own_turn(flock, 3, 180.0))
	assert_float(absf(SceneDrawer._own_turn(flock, 3, 30.0))).is_less_equal(30.0)
	assert_float(SceneDrawer._own_turn(flock, 3, 0.0)).is_equal(0.0)  # no spread: the group's own facing


func test_the_ground_is_what_each_side_says() -> void:
	var way := SceneDrawer.way_points([{"length_m": 100, "turn_deg": 0, "climb_m": 0}])
	var grounds: Array = ANSWER["ground"]
	assert_str(SceneDrawer.ground_at(Vector3(50, 0, -20), grounds, way)["surface"]["what"]).is_equal("a meadow")
	assert_str(SceneDrawer.ground_at(Vector3(50, 0, 20), grounds, way)["surface"]["what"]).is_equal("a pond")


func test_the_whole_scene_is_drawn_with_a_view() -> void:
	var scene: Node3D = auto_free(SceneDrawer.draw(ANSWER, {"a tall box": DESIGN, "a stone": DESIGN}))
	assert_object(scene.find_child("Ground", false, false)).is_not_null()
	assert_object(scene.find_child("Way", false, false)).is_not_null()
	assert_object(scene.find_child("Particles", true, false)).is_null()  # falling everywhere is the weather's, round the traveller (SceneWeather)
	var smoke := ANSWER.duplicate(true)
	smoke["particles"][0]["where"] = "t"
	assert_object(auto_free(SceneDrawer.draw(smoke, {})).find_child("Particles", true, false)).is_not_null()  # rising from a thing: the scene's
	assert_bool(scene.has_meta("camera_at") and scene.has_meta("look_at")).is_true()
	assert_int(scene.find_child("Scatter", true, false).get_meta("spots").size()).is_greater(0)


func test_words_change_nothing() -> void:
	# The same numbers with other words draw the same shapes: the drawer never reads them.
	var other: Dictionary = ANSWER.duplicate(true)
	other["things"][0]["what"] = "something else entirely"
	other["ground"][0]["surface"]["what"] = "anything"
	var a: Node3D = auto_free(SceneDrawer.draw(ANSWER, {"a tall box": DESIGN}))
	var b: Node3D = auto_free(SceneDrawer.draw(other, {"something else entirely": DESIGN}))
	var pa: Vector3 = (a.find_child("t", true, false).get_child(1) as Node3D).position
	var pb: Vector3 = (b.find_child("t", true, false).get_child(1) as Node3D).position
	assert_vector(pa).is_equal_approx(pb, Vector3.ONE * 0.001)


func test_the_ground_runs_along_the_way_and_on_past_both_ends() -> void:
	var scene: Node3D = auto_free(SceneDrawer.draw(ANSWER, {}))
	var ground: Node3D = scene.find_child("Ground", false, false)
	for part in ["Along", "Ahead", "Behind"]:
		assert_object((ground.find_child(part, false, false) as MeshInstance3D).mesh).is_not_null()
	# Ahead runs on past the way's end, the way it heads.
	var end: Vector3 = SceneDrawer.way_points(ANSWER["stretches"])["points"][-1]
	var box: AABB = (ground.find_child("Ahead", false, false) as MeshInstance3D).mesh.get_aabb()
	assert_float(box.end.z).is_greater(end.z + SceneDrawer.MARGIN * 0.9)


func test_every_corner_of_the_ground_is_the_ground_said_there() -> void:
	# The ground's quick way (a row's side worked out once) gives just what asking each corner does,
	# the place's own ground only round where the traveller ends.
	var answer := {"stretches": [{"length_m": 120, "turn_deg": 40, "climb_m": 0, "way": {"colour": "#806040"}, "way_width_m": 4}],
		"ground": [{"where": "left", "stretch": -1, "surface": {"colour": "#205020"}}, {"where": "right", "stretch": -1, "surface": {"colour": "#a0a040"}},
			{"where": "around the place", "stretch": -1, "surface": {"colour": "#c0c0c0"}}, {"where": "ahead", "stretch": -1, "surface": {"colour": "#4040c0"}}]}
	var way := SceneDrawer.way_points(answer["stretches"])
	var ground := SceneDrawer._ground(answer["ground"], way)
	var columns := int(SceneDrawer.MARGIN / SceneDrawer.CELL) * 2 + 1
	var points: Array = way["points"]
	var placed := 0
	for part in ["Along", "Ahead", "Behind"]:
		var arrays: Array = (ground.find_child(part, false, false) as MeshInstance3D).mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in verts.size():
			var near := int(i / float(columns)) if part == "Along" else (points.size() - 1 if part == "Ahead" else 0)
			var said := SceneDrawer.ground_at(verts[i], answer["ground"], way, near)
			var colour := Color(str(said["surface"]["colour"])) if not said.is_empty() else SceneDrawer.UNSAID
			assert_bool(colours[i].is_equal_approx(colour)).is_true()
			if str(said.get("where", "")) == "around the place":
				placed += 1
	ground.free()
	assert_int(placed).is_greater(0)


func test_made_things_are_drawn_again_as_designs_come() -> void:
	var scene: Node3D = auto_free(SceneDrawer.draw(ANSWER, {}))
	var was_at: Vector3 = (scene.find_child("t", true, false).get_child(1) as Node3D).position
	assert_int(SceneDrawer.wanted_designs(ANSWER).keys().size()).is_equal(2)  # the box, and the scattered stone
	SceneDrawer.redraw_made(scene, ANSWER, {"a tall box": DESIGN})
	await get_tree().process_frame
	var group: Node3D = scene.find_child("t", true, false)
	assert_int(group.get_child(1).get_child_count()).is_equal(2)  # now its two shapes
	assert_vector((group.get_child(1) as Node3D).position).is_equal_approx(was_at, Vector3.ONE * 0.001)  # where it was


func test_nothing_at_all_still_draws() -> void:
	var scene: Node3D = auto_free(SceneDrawer.draw({}, {}))
	assert_object(scene.find_child("Ground", false, false)).is_not_null()
	assert_bool(scene.has_meta("camera_at")).is_true()


func test_a_design_of_other_proportions_still_comes_out_about_the_size_said() -> void:
	# A long low design (8 x 1 x 2) asked to be 2 wide, 8 deep, 1 high: it fits as it is.
	var long_low := {"parts": [{"shape": "box", "size_m": [8, 1, 2], "at_m": [0, 0, 0], "turn_deg": [0, 0, 0], "colour": "#ffffff"}]}
	var answer := {"things": [{"id": "l", "what": "x", "count": 1, "size_m": [2, 8, 1], "arrangement": "just one", "extent_m": 0, "facing_deg": 0,
		"at": {"stretch": -1, "along_m": 0, "bearing_deg": 0, "distance_m": 0, "height_m": 0}}]}
	var scene: Node3D = auto_free(SceneDrawer.draw(answer, {"x": long_low}))
	var one: Node3D = scene.find_child("l", true, false).get_child(0)
	assert_float(one.scale.x).is_equal_approx(1.0, 0.001)


## Scatter beside the way only, on its own ground; a speck till it's designed; once made, its made shape at its design's size; at the answer's height when it gives one.
func test_scatter_keeps_off_a_wide_way_and_off_other_ground() -> void:
	var answer := {
		"stretches": [{"length_m": 60, "turn_deg": 0, "climb_m": 0, "way_width_m": 20}],
		"ground": [
			{"where": "everywhere", "stretch": -1, "surface": {"colour": "#00ff00"}, "scatter": [{"what": "s", "per_100_m2": 5.0}]},
			{"where": "left", "stretch": 0, "surface": {"colour": "#0000ff"}, "scatter": []},
		],
	}
	var undesigned: Node3D = auto_free(SceneDrawer.draw(answer, {}))
	var specks: Node3D = undesigned.find_child("Scatter", true, false)
	assert_int(specks.get_meta("spots").size()).is_greater(0)  # something there at once
	var speck: MultiMeshInstance3D = specks.get_child(0)
	assert_float(speck.multimesh.get_aabb().size.y).is_less(0.3)  # a low speck till it's designed, not a block
	var scene: Node3D = auto_free(SceneDrawer.draw(answer, {"s": DESIGN}))
	var scatter: Node3D = scene.find_child("Scatter", true, false)
	assert_int(scatter.get_meta("spots").size()).is_greater(0)
	for p: Vector3 in scatter.get_meta("spots"):
		assert_float(p.x).is_between(-SceneDrawer.STEP, 60.0 + SceneDrawer.STEP)  # beside the way, not past its ends
		assert_float(p.z).is_greater(10.0)  # right of the way and off it: the left is the other ground's
	# Made from a picture: drawn as its made shape, at its design's size (the longest side).
	var made := DESIGN.duplicate(true)
	made["made"] = ProjectSettings.globalize_path("res://tests/data/made_post.glb")
	var drawn: Node3D = auto_free(SceneDrawer.draw(answer, {"s": made}))
	var pieces: Node3D = drawn.find_child("Scatter", true, false)
	assert_int(pieces.get_child_count()).is_equal(1)  # the made shape, not the design's parts
	var multi: MultiMesh = (pieces.get_child(0) as MultiMeshInstance3D).multimesh
	var own := multi.mesh.get_aabb().size * float(pieces.get_meta("scale", 1.0))
	var parts: Node3D = auto_free(SceneDrawer.build_design(DESIGN))
	var sized := SceneDrawer.extent_of(parts).size
	assert_float(maxf(own.x, maxf(own.y, own.z))).is_equal_approx(maxf(sized.x, maxf(sized.y, sized.z)), 0.05)
	# A like thing standing in: the same, at its design's size, not the metre or so it was made at.
	var standing := DESIGN.duplicate(true)
	standing["stand_in"] = ProjectSettings.globalize_path("res://tests/data/made_post.glb")
	var stood: Node3D = auto_free(SceneDrawer.draw(answer, {"s": standing})).find_child("Scatter", true, false)
	var its := (stood.get_child(0) as MultiMeshInstance3D).multimesh.mesh.get_aabb().size * float(stood.get_meta("scale", 1.0))
	assert_float(maxf(its.x, maxf(its.y, its.z))).is_equal_approx(maxf(sized.x, maxf(sized.y, sized.z)), 0.05)
	# The answer says how tall one is: drawn that tall, designed or made.
	var told := answer.duplicate(true)
	told["ground"][0]["scatter"][0]["height_m"] = 0.5
	var low: Node3D = auto_free(SceneDrawer.draw(told, {"s": DESIGN})).find_child("Scatter", true, false)
	assert_float(sized.y * float(low.get_meta("scale", 1.0))).is_equal_approx(0.5, 0.01)
	var low_made: Node3D = auto_free(SceneDrawer.draw(told, {"s": made})).find_child("Scatter", true, false)
	var tall_made := (low_made.get_child(0) as MultiMeshInstance3D).multimesh.mesh.get_aabb().size.y * float(low_made.get_meta("scale", 1.0))
	assert_float(tall_made).is_equal_approx(0.5, 0.01)


func test_an_answer_of_the_wrong_shape_still_draws() -> void:
	var scene: Node3D = auto_free(SceneDrawer.draw({"stretches": ["x", {"way": "y"}], "ground": [{"surface": 3, "scatter": "z"}],
		"things": [7, {"at": "here", "size_m": "big"}], "particles": [null], "light": "bright"}, {}))
	assert_object(scene.find_child("Ground", false, false)).is_not_null()


func test_a_long_journey_shows_its_last_part() -> void:
	var said := {
		"stretches": [{"length_m": 500000, "turn_deg": -45, "climb_m": -1000}, {"length_m": 100, "turn_deg": 90, "climb_m": 0}],
		"ground": [{"where": "left", "stretch": 1, "surface": {"colour": "#00ff00"}, "scatter": []}],
		"things": [
			{"id": "passed", "what": "a market", "at": {"stretch": 0, "along_m": 1000}},
			{"id": "sign", "what": "a sign", "hangs_on": "passed", "at": {"stretch": 0, "along_m": 1000}},
			{"id": "near", "what": "a milestone", "at": {"stretch": 0, "along_m": 499900}},
			{"id": "inn", "what": "an inn", "at": {"stretch": -1}},
		],
	}
	var shown := SceneDrawer.in_sight(said)
	var lengths: Array = shown["stretches"].map(func(s): return float(s["length_m"]))
	assert_array(lengths).is_equal([SceneDrawer.SHOWN - 100.0, 100.0])
	assert_float(shown["stretches"][0]["climb_m"]).is_equal_approx(-1000.0 * 300.0 / 500000.0, 0.001)  # the same slope
	assert_float(float(shown["stretches"][1]["turn_deg"])).is_equal(90.0)  # the last stretch whole
	var ids: Array = shown["things"].map(func(t): return t["id"])
	assert_array(ids).is_equal(["near", "inn"])  # what was passed days before isn't drawn, nor its parts
	assert_float(float(shown["things"][0]["at"]["along_m"])).is_equal_approx(200.0, 0.001)
	assert_int(shown["ground"][0]["stretch"]).is_equal(1)
	assert_int(said["stretches"][0]["length_m"]).is_equal(500000)  # what was said is unchanged
	assert_dict(SceneDrawer.in_sight(ANSWER)).is_equal(ANSWER)  # a short way is drawn as said
