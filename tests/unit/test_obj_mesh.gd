extends GdUnitTestSuite
## Reading a shape written as text (OBJ), as LLaMA-Mesh writes them: corners and faces read,
## chatter skipped, faces pointing at missing corners dropped, four-cornered faces cut in two; and
## the mesh stood on the ground, centred, and scaled to the size asked.

const ObjMesh = preload("res://scripts/mesh/obj_mesh.gd")

# A box 2 wide, 4 high, 1 deep, sitting at y 10, with chatter, a quad, and a face out of range.
const BOX := """Here is a box:
v 0 10 0
v 2 10 0
v 2 14 0
v 0 14 0
v 0 10 1
v 2 10 1
v 2 14 1
v 0 14 1
f 1 2 3 4
f 5 6 7
f 5 7 8
f 1/1 5/2 8/3
f 1 2 99
Hope that helps!"""


func test_corners_and_faces_are_read_and_the_rest_skipped() -> void:
	var shape := ObjMesh.parse(BOX)
	assert_int((shape["vertices"] as PackedVector3Array).size()).is_equal(8)
	assert_int((shape["faces"] as Array).size()).is_equal(4)
	assert_int(shape["bad_faces"]).is_equal(1)
	assert_int(shape["skipped"]).is_equal(2)
	assert_array(Array(shape["faces"][3])).is_equal([0, 4, 7])


func test_the_mesh_stands_on_the_ground_centred_at_the_size_asked() -> void:
	var mesh := ObjMesh.to_mesh(ObjMesh.parse(BOX), 2.0)
	var box := mesh.get_aabb()
	assert_float(box.position.y).is_equal_approx(0.0, 0.001)
	assert_float(box.size.y).is_equal_approx(2.0, 0.001)
	assert_float(box.get_center().x).is_equal_approx(0.0, 0.001)
	assert_float(box.get_center().z).is_equal_approx(0.0, 0.001)
	# The quad is two triangles; with the other three faces, five, so fifteen corners drawn.
	assert_int(mesh.surface_get_array_len(0)).is_equal(15)


func test_nothing_readable_is_empty() -> void:
	var shape := ObjMesh.parse("I can't make that.")
	assert_array(shape["faces"]).is_empty()
