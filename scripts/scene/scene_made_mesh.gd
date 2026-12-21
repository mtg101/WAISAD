extends RefCounted
## A made shape's mesh (a design's "made": a .glb made from a picture, tools/made), by its file:
## loaded once, with Godot's own lower-detail copies (drawn as it gets further away) and a light one
## for scattering. Made shapes are about 26,000 triangles (up to 74,000); a field of scattered grass
## tufts drawn at that took the frame rate to 23 at 349 million triangles a frame (the trials, 21 Dec).
##
##   SceneMadeMesh.mesh(path)                 # the mesh, or null; mesh.get_meta("light", mesh) to scatter

## The most triangles one scattered copy is drawn with (its light copy, meta "light").
const SCATTER_TRIANGLES := 1500

static var _loaded := {}


## The mesh in a made shape's file, or null if there's no file or it can't be read. With its own
## lower-detail copies (Godot's, made as it loads, about 30 ms), drawn as it gets further away; and
## a light one for scattering (meta "light", at most SCATTER_TRIANGLES), as a field of copies is
## drawn as one and never further away as a whole.
static func mesh(path: String) -> Mesh:
	if path == "" or not FileAccess.file_exists(path):
		return null  # not kept, so a shape that comes later is found
	if not _loaded.has(path):
		var loaded: Mesh = null
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(path, state) == OK:
			var light: ArrayMesh = null
			for gltf in state.get_meshes():
				var importer: ImporterMesh = (gltf as GLTFMesh).mesh
				importer.generate_lods(25.0, 60.0, [])
				light = _light_copy(importer) if light == null else light
			var scene := doc.generate_scene(state)
			for found in scene.find_children("*", "MeshInstance3D", true, false):
				loaded = (found as MeshInstance3D).mesh
				break
			scene.free()
			if loaded != null and light != null:
				loaded.set_meta("light", light)
		_loaded[path] = loaded
	return _loaded[path]


## The made shape at its first lower detail of at most SCATTER_TRIANGLES (its coarsest if none is),
## each surface its own; or null if it's light already (or too small to have lower details).
static func _light_copy(importer: ImporterMesh) -> ArrayMesh:
	var triangles := 0
	for s in importer.get_surface_count():
		triangles += int((importer.get_surface_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3.0)
	if triangles <= SCATTER_TRIANGLES:
		return null
	var light := ArrayMesh.new()
	for s in importer.get_surface_count():
		var arrays := importer.get_surface_arrays(s).duplicate()  # its own: the importer's are the full shape's
		var lods := importer.get_surface_lod_count(s)
		if lods == 0:
			return null
		var chosen := lods - 1
		for l in lods:
			if importer.get_surface_lod_indices(s, l).size() <= SCATTER_TRIANGLES * 3:
				chosen = l
				break
		arrays[Mesh.ARRAY_INDEX] = importer.get_surface_lod_indices(s, chosen)
		light.add_surface_from_arrays(importer.get_surface_primitive_type(s), arrays)
		light.surface_set_material(s, importer.get_surface_material(s))
	return light
