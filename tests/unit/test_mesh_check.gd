extends GdUnitTestSuite
## The shape checks, held to the eye: over the 46 shapes from M9's two try-outs
## (tests/data/shapes, verdicts.json), they never turn down one judged good, and they catch the
## broken bad ones (hanging bits, a flat sheet, the model looping). Sound shapes of the wrong thing
## pass: that's beyond geometry, and these tests say so rather than pretend. And small made-up
## shapes for each check.

const ObjMesh = preload("res://scripts/mesh/obj_mesh.gd")
const MeshCheck = preload("res://scripts/mesh/mesh_check.gd")
const SHAPES := "res://tests/data/shapes"

# A post (a tall box) with an arm touching its top, and a box hanging well clear of both.
const POST := "v 0 0 0\nv 1 0 0\nv 1 0 1\nv 0 0 1\nv 0 6 0\nv 1 6 0\nv 1 6 1\nv 0 6 1\n" \
	+ "f 1 2 3 4\nf 5 6 7 8\nf 1 2 6 5\nf 2 3 7 6\nf 3 4 8 7\nf 4 1 5 8\n"
const ARM := "v 1 5 0\nv 4 5 0\nv 4 5.5 0\nv 1 5.5 0\nv 1 5 1\nv 4 5 1\nv 4 5.5 1\nv 1 5.5 1\n" \
	+ "f 9 10 11 12\nf 13 14 15 16\nf 9 10 14 13\nf 10 11 15 14\nf 11 12 16 15\nf 12 9 13 16\n"
const HANGING := "v -5 4 -5\nv -4 4 -5\nv -4 5 -5\nv -5 5 -5\nv -5 4 -4\nv -4 4 -4\nv -4 5 -4\nv -5 5 -4\n" \
	+ "f 17 18 19 20\nf 21 22 23 24\nf 17 18 22 21\nf 18 19 23 22\nf 19 20 24 23\nf 20 17 21 24\n"


func _verdicts() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(SHAPES.path_join("verdicts.json")))["verdicts"]


func _problems(shape: String) -> Array:
	return MeshCheck.problems(MeshCheck.measure(ObjMesh.parse(FileAccess.get_file_as_string(SHAPES.path_join(shape + ".obj")))))


func test_no_shape_judged_good_is_turned_down() -> void:
	var verdicts := _verdicts()
	for shape in verdicts:
		if verdicts[shape] == "good":
			assert_array(_problems(shape)).override_failure_message("%s was judged good but: %s" % [shape, _problems(shape)]).is_empty()


func test_the_broken_bad_ones_are_caught() -> void:
	assert_str(" ".join(_problems("scarecrow_2"))).contains("floats")
	assert_str(" ".join(_problems("gallows_1"))).contains("floats")
	assert_str(" ".join(_problems("lantern_2"))).contains("flat")
	assert_str(" ".join(_problems("hay_cart_2"))).contains("repeats")


func test_the_checks_agree_with_the_eye_as_often_as_they_did() -> void:
	# What the checks managed when last set (5 Dec 2026, both runs): 8 of the 26 bad caught, 1 of the 17
	# far turned down. Better is welcome; worse means a check got looser or stricter by mistake.
	var verdicts := _verdicts()
	var caught := 0
	var far_turned_down := 0
	for shape in verdicts:
		var failed := not _problems(shape).is_empty()
		caught += int(failed and verdicts[shape] == "bad")
		far_turned_down += int(failed and verdicts[shape] == "far")
	assert_int(caught).is_greater_equal(8)
	assert_int(far_turned_down).is_less_equal(1)


func test_an_arm_touching_its_post_stands_but_a_box_in_the_air_floats() -> void:
	var found := MeshCheck.measure(ObjMesh.parse(POST + ARM))
	assert_int(found["pieces"]).is_equal(2)
	assert_float(found["floating"]).is_equal(0.0)
	assert_str(" ".join(MeshCheck.problems(found))).not_contains("floats")
	found = MeshCheck.measure(ObjMesh.parse(POST + ARM + HANGING))
	assert_float(found["floating"]).is_equal_approx(1.0 / 3.0, 0.01)
	assert_str(" ".join(MeshCheck.problems(found))).contains("floats")


func test_a_flat_sheet_a_loop_and_nothing_are_turned_down() -> void:
	var sheet := ""
	for i in 30:
		sheet += "v %d 0 0\nv %d 0 1\n" % [i, i]
	for i in 29:
		sheet += "f %d %d %d\nf %d %d %d\n" % [i * 2 + 1, i * 2 + 3, i * 2 + 2, i * 2 + 2, i * 2 + 3, i * 2 + 4]
	assert_str(" ".join(MeshCheck.problems(MeshCheck.measure(ObjMesh.parse(sheet))))).contains("flat")
	var loop := POST
	for i in 4:
		loop += "f 1 2 3 4\nf 5 6 7 8\nf 1 2 6 5\n"
	assert_str(" ".join(MeshCheck.problems(MeshCheck.measure(ObjMesh.parse(loop))))).contains("repeats")
	assert_str(" ".join(MeshCheck.problems(MeshCheck.measure(ObjMesh.parse("Sorry."))))).contains("too few")
