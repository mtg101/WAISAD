extends RefCounted
# gdlint: disable=max-line-length
## Puts everything in a scene into the painterly look: each mesh's materials are swapped for one of
## the shared shaders (shaders/), keeping the original's texture, colour and normal map. Plants get
## the foliage shader (cut-out leaves, swaying), window glass the glass that glows at night, and
## everything else the plain painterly one. The kit shares about 30 materials between 338 models,
## so each is converted once and the result reused.
## Call paint(root) once a scene's been built; anything added later needs painting too.

const OPAQUE := preload("res://shaders/painterly.gdshader")
const FOLIAGE := preload("res://shaders/painterly_foliage.gdshader")
const GLASS := preload("res://shaders/painterly_glass.gdshader")

## Material names (the kit's) that are plants, and how much each sways.
const PLANTS := {"Leaves": 1.0, "Bark": 1.0, "Grass": 1.0, "Flowers": 1.0, "MI_Vine": 0.0}
const GLASS_NAMES := ["MI_WindowGlass"]

static var _painted := {}


## Paints every mesh under root (and root itself). Returns how many surfaces were changed.
static func paint(root: Node) -> int:
	var count := 0
	var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for each in meshes:
		var instance := each as MeshInstance3D
		if instance.material_override != null:
			var swapped := painted(instance.material_override)
			if swapped != instance.material_override:
				instance.material_override = swapped
				count += 1
			continue
		if instance.mesh == null:
			continue
		for surface in instance.mesh.get_surface_count():
			var original := instance.get_surface_override_material(surface)
			if original == null:
				original = instance.mesh.surface_get_material(surface)
			var swapped := painted(original)
			if swapped != original:
				instance.set_surface_override_material(surface, swapped)
				count += 1
	return count


## The painted version of a material (the same one each time), or the material itself if it isn't
## a StandardMaterial3D (already painted, or something special).
static func painted(original: Material) -> Material:
	if not original is BaseMaterial3D:
		return original
	if _painted.has(original):
		return _painted[original]
	var from := original as BaseMaterial3D
	var label := from.resource_name
	var out := ShaderMaterial.new()
	out.resource_name = label + " (painted)"
	if GLASS_NAMES.has(label):
		out.shader = GLASS
		_painted[original] = out
		return out
	var sway := _plant_sway(label)
	var plant := sway >= 0.0 or from.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	out.shader = FOLIAGE if plant else OPAQUE
	out.set_shader_parameter("albedo_color", from.albedo_color)
	if from.albedo_texture != null:
		out.set_shader_parameter("albedo_texture", from.albedo_texture)
		out.set_shader_parameter("has_texture", true)
	if from.normal_enabled and from.normal_texture != null:
		out.set_shader_parameter("normal_texture", from.normal_texture)
		out.set_shader_parameter("has_normal", true)
	out.set_shader_parameter("uv_scale", from.uv1_scale)
	out.set_shader_parameter("uv_offset", from.uv1_offset)
	if plant:
		out.set_shader_parameter("sway", maxf(sway, 0.0))
		out.set_shader_parameter("alpha_cut", from.alpha_scissor_threshold)
		out.set_shader_parameter("wrap", 0.7)
	else:
		# The plants' vertex colours aren't paint (Quaternius uses them for other things): leave them out.
		out.set_shader_parameter("use_vertex_color", from.vertex_color_use_as_albedo)
	_painted[original] = out
	return out


## How much a kit material sways, by its name (-1.0 if it isn't a plant).
static func _plant_sway(label: String) -> float:
	for prefix in PLANTS:
		if label.begins_with(prefix):
			return PLANTS[prefix]
	return -1.0
