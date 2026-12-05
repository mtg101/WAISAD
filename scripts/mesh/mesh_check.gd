extends RefCounted
## Measures a shape the model wrote (read by obj_mesh.gd), to turn down what's broken before it's
## shown (M9). Each measure is a simple sum, chosen by setting it against shapes judged by eye
## (tests/data/shapes/verdicts.json): what made the bad ones bad, in numbers. It catches broken
## shapes (bits hanging in the air, a flat sheet, the model looping), not whether a whole shape
## looks like the thing: most of the bad ones are sound shapes of the wrong thing. Being in pieces is
## measured but isn't a fault: the good signpost is a post and arms.
##
##   var found := MeshCheck.measure(ObjMesh.parse(text))   # the measures
##   var problems := MeshCheck.problems(found)             # [] if it passes

## How much of a shape may be the same face again (the model looping).
const MOST_REPEATED := 0.2
## How thin a shape may be: its thinnest side over its biggest. Only a true sheet is thinner: a
## signpost (a post and arms in one plane) is about 0.02, and was judged good.
const THINNEST := 0.01
## How many faces a shape may have, at least and at most.
const FEWEST_FACES := 24
const MOST_FACES := 1500
## How much of the shape may hang in the air: faces in pieces that touch nothing standing on the ground.
const MOST_FLOATING := 0.25


## {"faces", "corners" (used), "pieces", "biggest_piece" (share of faces in it), "floating" (share
## of faces in pieces held up by nothing: not on the ground, and not touching a piece that is), "thinnest"
## (thinnest side over biggest), "repeats" (share of faces that are a copy of another), "tiny"
## (share of faces with no area), "fill" (the shape's volume over its box's: a solid lump is near 1,
## a frame near 0)}.
static func measure(shape: Dictionary) -> Dictionary:
	var vertices: PackedVector3Array = shape["vertices"]
	var faces: Array = shape["faces"]
	var out := {"faces": faces.size(), "corners": 0, "pieces": 0, "biggest_piece": 0.0, "floating": 0.0,
		"thinnest": 0.0, "repeats": 0.0, "tiny": 0.0, "fill": 0.0}
	if faces.is_empty():
		return out
	# Pieces: faces joined by shared corners (union-find over corners).
	var parent := {}
	var used := {}
	for face in faces:
		for i in face:
			used[i] = true
			if not parent.has(i):
				parent[i] = i
		for k in range(1, (face as PackedInt32Array).size()):
			_join(parent, face[0], face[k])
	out["corners"] = used.size()
	var piece_faces := {}
	var piece_box := {}
	for face in faces:
		var root: int = _root(parent, face[0])
		piece_faces[root] = int(piece_faces.get(root, 0)) + 1
		for i in face:
			piece_box[root] = (piece_box[root] as AABB).expand(vertices[i]) if piece_box.has(root) else AABB(vertices[i], Vector3.ZERO)
	out["pieces"] = piece_faces.size()
	out["biggest_piece"] = float(piece_faces.values().max()) / faces.size()
	var box := _bounds(vertices, used)
	out["floating"] = float(_unsupported(piece_faces, piece_box, box)) / faces.size()
	var sides := [box.size.x, box.size.y, box.size.z]
	out["thinnest"] = sides.min() / maxf(sides.max(), 0.0001)
	# Repeats (the model looping) and faces with no area.
	var seen := {}
	var repeats := 0
	var tiny := 0
	var volume := 0.0
	for face in faces:
		var key := Array(face)
		key.sort()
		if seen.has(key):
			repeats += 1
		seen[key] = true
		for k in range(1, (face as PackedInt32Array).size() - 1):
			var a := vertices[face[0]]
			var b := vertices[face[k]]
			var c := vertices[face[k + 1]]
			if (b - a).cross(c - a).length() < 0.0001:
				tiny += 1
			volume += a.dot(b.cross(c)) / 6.0
	out["repeats"] = float(repeats) / faces.size()
	out["tiny"] = float(tiny) / faces.size()
	out["fill"] = absf(volume) / maxf(box.size.x * box.size.y * box.size.z, 0.0001)
	return out


## What's wrong with a shape, in words ([] if nothing).
static func problems(found: Dictionary) -> Array:
	var out := []
	if int(found["faces"]) < FEWEST_FACES:
		out.append("too few faces (%d)" % found["faces"])
	if int(found["faces"]) > MOST_FACES:
		out.append("too many faces (%d)" % found["faces"])
	if int(found["faces"]) == 0:
		return out
	if float(found["repeats"]) > MOST_REPEATED:
		out.append("%d%% of it repeats itself" % roundi(float(found["repeats"]) * 100.0))
	if float(found["floating"]) > MOST_FLOATING:
		out.append("%d%% of it floats" % roundi(float(found["floating"]) * 100.0))
	if float(found["thinnest"]) < THINNEST:
		out.append("flat (%.2f as thick as it's big)" % found["thinnest"])
	return out


## Faces in pieces that hang in the air. A piece stands if it reaches the bottom of the shape, or
## its box touches the box of a piece that stands (an arm on a post, a roof on walls).
static func _unsupported(piece_faces: Dictionary, piece_box: Dictionary, box: AABB) -> int:
	var near := maxf(box.size[box.get_longest_axis_index()], 0.0001) * 0.03
	var standing := {}
	for root in piece_box:
		if (piece_box[root] as AABB).position.y - box.position.y <= near:
			standing[root] = true
	var grew := true
	while grew:
		grew = false
		for root in piece_box:
			if standing.has(root):
				continue
			var mine := (piece_box[root] as AABB).grow(near)
			for other in standing.keys():
				if mine.intersects(piece_box[other]):
					standing[root] = true
					grew = true
					break
	var out := 0
	for root in piece_faces:
		if not standing.has(root):
			out += int(piece_faces[root])
	return out


static func _root(parent: Dictionary, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


static func _join(parent: Dictionary, a: int, b: int) -> void:
	var ra := _root(parent, a)
	var rb := _root(parent, b)
	if ra != rb:
		parent[ra] = rb


static func _bounds(vertices: PackedVector3Array, used: Dictionary) -> AABB:
	var box := AABB()
	var first := true
	for i in used:
		if first:
			box = AABB(vertices[i], Vector3.ZERO)
			first = false
		else:
			box = box.expand(vertices[i])
	return box
