extends SceneTree
# gdlint: disable=max-line-length
## The language's answers seen from above, for judging a whole scene (tools/scene_map.py draws the
## maps): each answer drawn by the game's own SceneDrawer with no designs (things as the blocks the
## game shows first, scatter as specks), headless, and every triangle written out as seen from above
## with its colour, and each thing's words where it stands. No window: nothing is rendered.
##
##   godot --headless --path . -s tools/scene_map.gd -- --answers=<json {id: answer}> --out=<json>
##
## Writes {id: {"tris": [[x1, z1, x2, z2, x3, z3, "#rrggbb", layer]], "labels": [[x, z, words]],
## "way": [[x, z]...]}}; layer is 0 ground, 1 the way, 2 scatter, 3 things, so things draw on top.

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const Bench = preload("res://scripts/bench/bench.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Bench._args()
	var answers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(args.get("answers", ""))))
	var out := {}
	for id in answers:
		var answer = answers[id]
		if not answer is Dictionary or answer.has("error"):
			continue
		var scene := SceneDrawer.draw(answer, {})
		root.add_child(scene)
		var tris := []
		_walk(scene, 0, tris)
		var labels := []
		var made := scene.get_node_or_null("Made")
		if made != null:
			for group in made.get_meta("placed", []):
				var c: Vector3 = (group as Node3D).get_meta("centre", (group as Node3D).global_position)
				var said := "?"
				for t in answer.get("things", []):
					if t is Dictionary and str(t.get("id", "")).validate_node_name() == String(group.name):
						said = "%s x%d, %s m" % [str(t.get("what", "")), int(float(t.get("count", 1))), " x ".join(PackedStringArray(Array(t.get("size_m", [])).map(func(v): return str(snappedf(float(v), 0.1)))))]
				labels.append([c.x, c.z, said])
		var way := []
		for p in scene.get_meta("way")["points"]:
			way.append([p.x, p.z])
		out[id] = {"tris": tris, "labels": labels, "way": way}
		root.remove_child(scene)
		scene.free()
	var file := FileAccess.open(str(args.get("out", "")), FileAccess.WRITE)
	file.store_string(JSON.stringify(out))
	file.close()
	print("mapped %d" % out.size())
	quit(0)


func _walk(node: Node, layer: int, tris: Array, things := []) -> void:
	var here := layer
	if node is GPUParticles3D or node is CPUParticles3D or node is Light3D or node is WorldEnvironment:
		return
	var called := String(node.name)
	if called == "Ground":
		here = 0
	elif called == "Way":
		here = 1
	elif called == "Made":
		things = node.get_meta("placed", [])
	elif node.get_parent() != null and String(node.get_parent().name) == "Made":
		here = 3 if things.has(node) else 2  # Made holds the scatterings, then the things, then particles
	if here == 2 and node.has_meta("places"):
		# Scatter: one dot for each piece, where the drawer laid it.
		for place in node.get_meta("places"):
			var o: Vector3 = (node as Node3D).global_transform * (place as Transform3D).origin
			tris.append([o.x, o.z, o.x, o.z, o.x, o.z, "#e8e8c0", 2])
		return
	if node is MultiMeshInstance3D:
		var multi: MultiMesh = (node as MultiMeshInstance3D).multimesh
		if multi != null and multi.mesh != null:
			var colour := _colour_of(node as GeometryInstance3D, multi.mesh)
			for i in multi.instance_count:
				_add(multi.mesh, (node as Node3D).global_transform * multi.get_instance_transform(i), colour, here, tris)
	elif node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		_add((node as MeshInstance3D).mesh, (node as Node3D).global_transform, _colour_of(node as GeometryInstance3D, (node as MeshInstance3D).mesh), here, tris)
	for child in node.get_children():
		_walk(child, here, tris, things)


## A single colour for a mesh: its material's, or "" to take each corner's own (the ground's).
func _colour_of(node: GeometryInstance3D, mesh: Mesh) -> String:
	var mat: Material = node.material_override
	if mat == null and mesh.get_surface_count() > 0:
		mat = mesh.surface_get_material(0)
	if mat is StandardMaterial3D and not (mat as StandardMaterial3D).vertex_color_use_as_albedo:
		return "#" + (mat as StandardMaterial3D).albedo_color.to_html(false)
	return ""


func _add(mesh: Mesh, xform: Transform3D, colour: String, layer: int, tris: Array) -> void:
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var cols = arrays[Mesh.ARRAY_COLOR]
		var idx = arrays[Mesh.ARRAY_INDEX]
		var order: Array = Array(idx) if idx != null and idx.size() > 0 else range(verts.size())
		for k in range(0, order.size() - 2, 3):
			var a: Vector3 = xform * verts[order[k]]
			var b: Vector3 = xform * verts[order[k + 1]]
			var c: Vector3 = xform * verts[order[k + 2]]
			var hue := colour
			if hue == "" and cols != null and cols.size() > order[k]:
				hue = "#" + (cols[order[k]] as Color).to_html(false)
			if hue == "":
				hue = "#888888"
			tris.append([a.x, a.z, b.x, b.z, c.x, c.z, hue, layer])
