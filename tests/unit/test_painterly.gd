extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The painterly look: each kit material is swapped for the right shared shader (plants sway, glass
## glows, the rest is painted), keeping its texture and colour, and each is converted only once.

const Painterly = preload("res://scripts/look/painterly.gd")
const Builder = preload("res://scripts/build/builder.gd")
const KitTest = preload("res://tests/data/test_kit.gd")


func _material(label: String, scissor := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = label
	material.albedo_color = Color(0.5, 0.6, 0.7)
	material.albedo_texture = PlaceholderTexture2D.new()
	if scissor:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	return material


func test_a_material_is_painted_keeping_its_texture_and_colour() -> void:
	var original := _material("MI_Plaster")
	var painted := Painterly.painted(original) as ShaderMaterial
	assert_object(painted.shader).is_same(Painterly.OPAQUE)
	assert_object(painted.get_shader_parameter("albedo_texture")).is_same(original.albedo_texture)
	assert_bool(painted.get_shader_parameter("has_texture")).is_true()
	assert_bool((painted.get_shader_parameter("albedo_color") as Color).is_equal_approx(original.albedo_color)).is_true()


func test_plants_sway_and_glass_glows() -> void:
	var leaves := Painterly.painted(_material("Leaves_Pine", true)) as ShaderMaterial
	assert_object(leaves.shader).is_same(Painterly.FOLIAGE)
	assert_float(leaves.get_shader_parameter("sway")).is_equal(1.0)
	var vine := Painterly.painted(_material("MI_Vine", true)) as ShaderMaterial
	assert_object(vine.shader).is_same(Painterly.FOLIAGE)
	assert_float(vine.get_shader_parameter("sway")).is_equal(0.0)
	var glass := Painterly.painted(_material("MI_WindowGlass")) as ShaderMaterial
	assert_object(glass.shader).is_same(Painterly.GLASS)


func test_each_material_is_converted_once_and_shaders_are_left_alone() -> void:
	var original := _material("MI_Brick")
	assert_object(Painterly.painted(original)).is_same(Painterly.painted(original))
	var already := ShaderMaterial.new()
	assert_object(Painterly.painted(already)).is_same(already)
	assert_object(Painterly.painted(null)).is_null()


func test_paint_swaps_overrides_and_mesh_materials() -> void:
	var root: Node3D = auto_free(Node3D.new())
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.material_override = _material("Ground")
	root.add_child(ground)
	var box := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.material = _material("MI_WoodTrim")
	box.mesh = cube
	root.add_child(box)
	assert_int(Painterly.paint(root)).is_equal(2)
	assert_object(ground.material_override).is_instanceof(ShaderMaterial)
	assert_object(box.get_surface_override_material(0)).is_instanceof(ShaderMaterial)
	assert_int(Painterly.paint(root)).is_equal(0)


@warning_ignore("unused_parameter")
# gdlint: disable=unused-argument
func test_a_painted_tree_has_no_plain_materials_left(do_skip := not KitTest.have_models(), skip_reason := "kit models are Git LFS pointers here") -> void:
	var tree: Node3D = auto_free(Builder.piece("nature/CommonTree_1"))
	assert_int(Painterly.paint(tree)).is_greater(0)
	for each in tree.find_children("*", "MeshInstance3D", true, false):
		var mesh := each as MeshInstance3D
		for surface in mesh.mesh.get_surface_count():
			assert_object(mesh.get_surface_override_material(surface)).is_instanceof(ShaderMaterial)
