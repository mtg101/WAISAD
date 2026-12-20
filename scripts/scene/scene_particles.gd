extends RefCounted
## Particles as a still picture: little specks through the air (or rising from the thing they come
## from), streaked as fast as they fall. The drawer reads the answer; this only lays them out.


## A box of specks: over the whole scene round its middle, or a column over the thing they come from
## (source, else Vector3.INF), as many as per_m3 says (at most `most`).
static func still(colour: Color, fall: float, per_m3: float, source: Vector3, middle: Vector3, most: int, rng: RandomNumberGenerator) -> Node3D:
	var node := MultiMeshInstance3D.new()
	node.name = "Particles"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.06, clampf(0.06 + absf(fall) * 0.06, 0.06, 0.8), 0.06)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	var box := Vector3(120.0, 30.0, 120.0) if source == Vector3.INF else Vector3(8.0, 25.0, 8.0)
	var centre := middle + Vector3(0.0, 12.0, 0.0) if source == Vector3.INF else source + Vector3(0.0, 14.0, 0.0)
	var count := clampi(int(per_m3 * box.x * box.y * box.z), 0, most)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = count
	for k in count:
		var at := centre + Vector3(rng.randf_range(-0.5, 0.5) * box.x, rng.randf_range(-0.5, 0.5) * box.y, rng.randf_range(-0.5, 0.5) * box.z)
		multi.set_instance_transform(k, Transform3D(Basis(), at))
	node.multimesh = multi
	return node
