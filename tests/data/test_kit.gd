extends GdUnitTestSuite
## The 3D kit (assets/kit): every model loads as a scene with something to see, and every pack
## carries its licence and is credited in LICENSE-ASSETS.md.
## Needs the models themselves, which are in Git LFS: skipped where they're only LFS pointers.

const KIT := "res://assets/kit"


## Every .gltf under the kit, as res:// paths.
static func models(folder: String = KIT) -> Array:
	var out := []
	var dir := DirAccess.open(folder)
	if dir == null:
		return out
	for sub in dir.get_directories():
		out.append_array(models(folder.path_join(sub)))
	for file in dir.get_files():
		if file.get_extension() == "gltf":
			out.append(folder.path_join(file))
	return out


## The pack folders: the ones holding models directly.
static func packs() -> Array:
	var out := []
	for model in models():
		if not out.has(model.get_base_dir()):
			out.append(model.get_base_dir())
	return out


## Whether the models are really here, not Git LFS pointers (a checkout without LFS).
static func have_models() -> bool:
	for model in models():
		var bin: String = model.get_basename() + ".bin"
		if FileAccess.file_exists(bin):
			return not FileAccess.get_file_as_string(bin).begins_with("version https://git-lfs")
	return false


func test_the_kit_has_models() -> void:
	assert_int(models().size()).is_greater(300)


@warning_ignore("unused_parameter")
# gdlint: disable=unused-argument
func test_every_model_loads_with_a_mesh(do_skip := not have_models(), skip_reason := "kit models are Git LFS pointers here") -> void:
	var broken := []
	for path in models():
		var scene = load(path)
		if not (scene is PackedScene):
			broken.append(path + " (doesn't load)")
			continue
		var node: Node = scene.instantiate()
		if node.find_children("*", "MeshInstance3D", true, false).is_empty() and not (node is MeshInstance3D):
			broken.append(path + " (no mesh)")
		node.free()
	assert_array(broken).is_empty()


func test_every_pack_has_its_licence_and_is_credited() -> void:
	var credits := FileAccess.get_file_as_string("res://LICENSE-ASSETS.md")
	for pack in packs():
		assert_bool(FileAccess.file_exists(pack.path_join("LICENSE.txt"))).override_failure_message("%s has no LICENSE.txt" % pack).is_true()
		var folder: String = pack.trim_prefix("res://")
		assert_str(credits).override_failure_message("LICENSE-ASSETS.md doesn't list %s" % folder).contains(folder)
