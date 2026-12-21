extends GdUnitTestSuite
## A made shape's mesh (SceneMadeMesh): loaded with its lower-detail copies, and scattered from a
## light one, so a field of them doesn't take the frame rate down (23 fps at 349 million triangles, 21 Dec).

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const SceneMadeMesh = preload("res://scripts/scene/scene_made_mesh.gd")
const DESIGN := {"parts": [
	{"shape": "box", "size_m": [1, 3, 1], "at_m": [0, 0, 0], "turn_deg": [0, 0, 0], "colour": "#ff0000"},
	{"shape": "cone", "size_m": [1.2, 1, 1.2], "at_m": [0, 3, 0], "turn_deg": [0, 0, 0], "colour": "#00ff00"},
]}


func test_a_made_shape_scattered_is_drawn_light() -> void:
	# Made shapes are about 26,000 triangles; a field of them at that took the frame rate to 23 (21 Dec).
	var ball := SphereMesh.new()
	ball.radial_segments = 128
	ball.rings = 64
	var holder: Node3D = auto_free(Node3D.new())
	var inst := MeshInstance3D.new()
	inst.mesh = ball
	holder.add_child(inst)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	assert_int(doc.append_from_scene(holder, state)).is_equal(OK)
	var path := ProjectSettings.globalize_path("user://test_dense_ball.glb")
	assert_int(doc.write_to_filesystem(state, path)).is_equal(OK)
	var mesh := SceneMadeMesh.mesh(path)
	var full := int((mesh as ArrayMesh).surface_get_array_index_len(0) / 3.0)
	assert_int(full).is_greater(SceneMadeMesh.SCATTER_TRIANGLES * 4)
	var light: ArrayMesh = mesh.get_meta("light", null)
	assert_object(light).is_not_null()
	assert_int(int(light.surface_get_array_index_len(0) / 3.0)).is_less_equal(SceneMadeMesh.SCATTER_TRIANGLES)
	assert_vector(light.get_aabb().size).is_equal_approx(mesh.get_aabb().size, Vector3.ONE * 0.01)  # the same size, fewer triangles
	# Scattered: drawn from the light copy; a small one (the 12-triangle post) has none and is drawn as it is.
	var design := DESIGN.duplicate(true)
	design["made"] = path
	var answer := {"stretches": [{"length_m": 100, "turn_deg": 0, "climb_m": 0, "way_width_m": 4}],
		"ground": [{"where": "everywhere", "stretch": -1, "surface": {"colour": "#557733"}, "scatter": [{"what": "s", "per_100_m2": 5.0}]}]}
	var pieces: Node3D = auto_free(SceneDrawer.draw(answer, {"s": design})).find_child("Scatter", true, false)
	assert_object((pieces.get_child(0) as MultiMeshInstance3D).multimesh.mesh).is_same(light)
	assert_object(SceneMadeMesh.mesh(ProjectSettings.globalize_path("res://tests/data/made_post.glb")).get_meta("light", null)).is_null()
	DirAccess.remove_absolute(path)
