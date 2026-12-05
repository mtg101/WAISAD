extends RefCounted
## A shape written as text (OBJ: "v x y z" corners, "f a b c" faces, counted from 1), as
## LLaMA-Mesh writes them (M9), read into a Godot mesh. Only corners and faces are read; anything
## else (normals, texture coordinates, chatter round the shape) is skipped. A face with more than
## three corners is cut into triangles.
##
##   var shape := ObjMesh.parse(text)        # {"vertices", "faces", "skipped"}
##   var mesh := ObjMesh.to_mesh(shape, 2.0)  # stood on the ground, centred, 2 m at its biggest

## Read: {"vertices": PackedVector3Array, "faces": Array of PackedInt32Array (0-based), "skipped":
## lines that were neither, "bad_faces": faces pointing at corners that aren't there}.
static func parse(text: String) -> Dictionary:
	var vertices := PackedVector3Array()
	var faces: Array = []
	var skipped := 0
	var bad := 0
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		var bits := line.split(" ", false)
		if bits.size() >= 4 and bits[0] == "v":
			vertices.append(Vector3(bits[1].to_float(), bits[2].to_float(), bits[3].to_float()))
		elif bits.size() >= 4 and bits[0] == "f":
			var face := PackedInt32Array()
			for k in range(1, bits.size()):
				face.append(bits[k].get_slice("/", 0).to_int() - 1)
			faces.append(face)
		elif line != "":
			skipped += 1
	var kept: Array = []
	for face in faces:
		if (face as PackedInt32Array).size() >= 3 and Array(face).all(func(i): return i >= 0 and i < vertices.size()):
			kept.append(face)
		else:
			bad += 1
	return {"vertices": vertices, "faces": kept, "skipped": skipped, "bad_faces": bad}


## The size of a read shape: its bounds (AABB) over the corners its faces use.
static func bounds(shape: Dictionary) -> AABB:
	var vertices: PackedVector3Array = shape["vertices"]
	var out := AABB()
	var first := true
	for face in shape["faces"]:
		for i in face:
			if first:
				out = AABB(vertices[i], Vector3.ZERO)
				first = false
			else:
				out = out.expand(vertices[i])
	return out


## A mesh of the shape, flat-shaded (each face its own facets, as the kit's are), stood on the
## ground (its lowest point at y 0), centred, and scaled so its biggest side is `size` metres.
## Faces are drawn from both sides: the model doesn't always wind them the same way.
static func to_mesh(shape: Dictionary, size := 2.0, colour := Color(0.62, 0.55, 0.45)) -> ArrayMesh:
	var box := bounds(shape)
	var scale := size / maxf(maxf(box.size.x, box.size.y), maxf(box.size.z, 0.0001))
	var centre := box.get_center()
	var offset := Vector3(-centre.x, -box.position.y, -centre.z)
	var vertices: PackedVector3Array = shape["vertices"]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(colour)
	for face in shape["faces"]:
		for k in range(1, (face as PackedInt32Array).size() - 1):
			for i in [face[0], face[k], face[k + 1]]:
				tool.add_vertex((vertices[i] + offset) * scale)
	tool.generate_normals()
	var mesh := tool.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, material)
	return mesh
