extends RefCounted
# gdlint: disable=max-line-length
## Builds a thing the storyteller designed out of simple shapes (M11, the "make anything" try-out:
## tools/compose_try.py). A design is {"parts": [...]}: each a box, cylinder, sphere, cone, wedge,
## torus or capsule with a material, a colour and a size [length, height, width] in metres. Parts
## are placed one of two ways:
## - by attachment (the model says how, code says where): "on" a part listed before it (the first is
##   on the ground), at a "side" of it (top, bottom, front, back, left, right, sides, ends, around,
##   middle), "count" copies in all spread evenly over that side in "rows", "facing" the long way of a
##   cylinder, cone or capsule (up, along, across, out from the side it's on). A part on one that has
##   several copies goes on each of them, if its count divides among them.
## - by coordinates (the first try): a centre, a turn in degrees, copies `step` apart, mirrored.
## Code, not the model, does the exact things: the copies, where they go, and the whole made
## `size_m` at its biggest and stood on the ground. Materials are plain colours here;
## Painterly.paint() gives them the painted look.
##
##   var thing := PartBuilder.build(design, 12.0)     # a Node3D; thing.get_meta("counts"): copies per part name
##   var wrong := PartBuilder.problems(design, said)   # what's wrong with it, in words for the model

const Families = preload("res://scripts/make/families.gd")

const MOST_COPIES := 200
## A group's family (Designer.GROUP), and the most of one member in it.
const GROUP := "group"
const GROUP_MOST := 40
## How many times longer than the main body one of the model's own parts may be (problems()).
const TOO_BIG := 2.0
## How far off the main body one of the model's own parts may be, in its lengths (problems()).
const TOO_FAR := 1.0
const SIDES := ["top", "bottom", "front", "back", "left", "right", "sides", "ends", "around", "middle"]
const FACINGS := ["up", "along", "across", "out"]
const MATERIAL_COLOURS := {"wood": Color(0.45, 0.3, 0.18), "stone": Color(0.55, 0.53, 0.5), "brick": Color(0.6, 0.3, 0.22), "iron": Color(0.25, 0.25, 0.27),
	"brass": Color(0.75, 0.6, 0.3), "gold": Color(0.9, 0.75, 0.3), "canvas": Color(0.85, 0.82, 0.72), "cloth": Color(0.6, 0.2, 0.2), "thatch": Color(0.7, 0.6, 0.35),
	"tile": Color(0.6, 0.3, 0.2), "glass": Color(0.7, 0.85, 0.9), "bone": Color(0.9, 0.87, 0.78), "leather": Color(0.4, 0.25, 0.15), "scales": Color(0.3, 0.38, 0.22),
	"fur": Color(0.45, 0.35, 0.25), "leaves": Color(0.3, 0.45, 0.2), "bark": Color(0.35, 0.25, 0.18), "ice": Color(0.8, 0.9, 0.95), "snow": Color(0.95, 0.95, 0.97),
	"water": Color(0.25, 0.4, 0.5), "mud": Color(0.3, 0.25, 0.18), "paint": Color(0.8, 0.8, 0.8)}
const SHINY := ["iron", "brass", "gold", "glass", "ice", "water"]
## Which way each side faces, and the axis a part "out" from it points along.
const NORMALS := {"top": Vector3.UP, "bottom": Vector3.DOWN, "front": Vector3.RIGHT, "back": Vector3.LEFT, "left": Vector3.FORWARD, "right": Vector3.BACK}

static var _arch_mesh: Mesh
static var _meshes := {}
static var _patterns := {}


## A design that flies or floats (its "aloft_m") is lifted that high above the ground, unless
## lifted is false (a thing already placed in the air, a group's member).
static func build(design: Dictionary, size_m: float, lifted := true) -> Node3D:
	var thing := _group(design, size_m) if str(design.get("family", "")) == GROUP else _parts(design, size_m)
	if lifted and float(design.get("aloft_m", 0.0)) > 0.0:
		var body: Node3D = thing.get_child(0)
		body.position.y += clampf(float(design["aloft_m"]), 0.0, 200.0)
	return thing


static func _parts(design: Dictionary, size_m: float) -> Node3D:
	var body := Node3D.new()
	var counts := {}
	var seen := {}
	for part in all_parts(design):
		if not part is Dictionary:
			continue
		var mesh := _mesh(str(part.get("shape", "box")))
		var material := _material(str(part.get("material", "")), str(part.get("colour", "")), str(part.get("pattern", "plain")), str(part.get("colour2", "")))
		var placed: Array = _attached(part, seen) if part.has("on") else _by_coordinates(part)
		var name := str(part.get("name", "part"))
		for each in placed:
			seen[name] = seen.get(name, []) + [each * mesh.get_aabb()]
			var piece := MeshInstance3D.new()
			piece.mesh = mesh
			piece.material_override = material
			piece.transform = each
			body.add_child(piece)
		counts[name] = int(counts.get(name, 0)) + placed.size()
	var thing := _fitted(body, size_m)
	thing.set_meta("counts", counts)
	thing.set_meta("boxes", seen)
	return thing


## The body in a thing of its own, `size_m` at its biggest (or as it is, if size_m is 0), centred
## and stood on the ground.
static func _fitted(body: Node3D, size_m: float) -> Node3D:
	var thing := Node3D.new()
	thing.add_child(body)
	var box := _bounds(body)
	var biggest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if biggest > 0.001:
		body.scale = Vector3.ONE * (size_m / biggest if size_m > 0.0 else 1.0)
		body.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z) * body.scale.x
	return thing


## A group (Designer.design_group: a graveyard): each member built its own size, as many as it
## says, laid out over the group's size as arranged (group_spots): `size_m` across at most, and
## not scaled (a yew in a graveyard stays a yew's height).
## Its meta "counts" is copies per member.
static func _group(design: Dictionary, size_m: float) -> Node3D:
	var body := Node3D.new()
	var counts := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(design.get("sketch", "")))
	var members: Array = design.get("members", [])
	for i in members.size():
		var member: Dictionary = members[i]
		var own := clampf(float(member.get("size_m", 1.0)), 0.2, size_m)
		var one := build(member.get("design", {}), own, false)
		var inner: Node3D = one.get_child(0)
		var spots := group_spots(str(member.get("arrangement", "scattered")), clampi(int(member.get("count", 1)), 1, GROUP_MOST), own, size_m, i, rng)
		for spot in spots:
			var turn := 0.0 if str(member.get("arrangement", "")) in ["row", "grid"] else rng.randf_range(-PI, PI)
			var placed := Transform3D(Basis(Vector3.UP, turn), spot) * inner.transform
			for piece in inner.get_children():
				var copy: MeshInstance3D = piece.duplicate()
				copy.transform = placed * (piece as Node3D).transform
				body.add_child(copy)
		counts[str(member.get("name", "thing"))] = spots.size()
		one.free()
	var thing := _fitted(body, 0.0)
	thing.set_meta("counts", counts)
	return thing


## Where a group's member goes (each a spot on the ground round the middle), for `count` of one
## `size` m across, over an `area` m across: one (the first kind in the middle, others off it),
## a row, a grid (rows of them: headstones), a ring round the edge, or scattered (anything else).
static func group_spots(arrangement: String, count: int, size: float, area: float, index: int, rng: RandomNumberGenerator) -> Array:
	var out := []
	var half := maxf(area / 2.0 - size / 2.0, 0.0)
	match arrangement:
		"one":
			out.append(Vector3.ZERO if index == 0 else Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half)))
		"row":
			var gap := minf(size * 1.5, area * 0.9 / count)
			for k in count:
				out.append(Vector3((k - (count - 1) / 2.0) * gap, 0, 0))
		"grid":
			var across := ceili(sqrt(float(count)))
			var gap := minf(size * 1.8, area * 0.8 / across)
			for k in count:
				@warning_ignore("integer_division")
				var row := k / across
				out.append(Vector3((k % across - (across - 1) / 2.0) * gap, 0, (row - (ceili(float(count) / across) - 1) / 2.0) * gap))
		"ring":
			for k in count:
				var angle := TAU * k / count
				out.append(Vector3(cos(angle), 0, sin(angle)) * maxf(half, size))
		_:
			for k in count:
				out.append(Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half)))
	return out


## A built thing's box, in its own space (its biggest side is the size it was built at).
static func extent(thing: Node3D) -> AABB:
	var body: Node3D = thing.get_child(0)
	return body.transform * _bounds(body)


## What's wrong with a design, in words the model can act on: no parts; a part hidden inside another (all of it, every copy); a number the narration
## gives that no part has as its count.
## A design's parts: its family's (Families), if it has one, then its own.
static func all_parts(design: Dictionary) -> Array:
	if str(design.get("family", "")) == GROUP:
		var members := []
		for member in design.get("members", []):
			members += all_parts(member.get("design", {}))
		return members
	var own: Array = design.get("parts", [])
	var out: Array = own
	if str(design.get("family", "")) in Families.PARAMS:
		var made: Array = Families.parts(str(design["family"]), design.get("params", {}))
		out = made + _not_doubled(own, made)
	# Patterns on parts by name ({"part", "pattern", "colour2"}): stripes on a tent's roof.
	for each in design.get("patterns", []):
		for part in out:
			if each is Dictionary and str(part.get("name", "")) == str(each.get("part", "")):
				part["pattern"] = str(each.get("pattern", "plain"))
				part["colour2"] = str(each.get("colour2", ""))
	return out


## The model's own parts but those the family already makes (a windmill's "sail" beside the
## tower's sails, live in round 7): the family's numbers say how many.
static func _not_doubled(own: Array, made: Array) -> Array:
	var family_names := {}
	for part in made:
		family_names[str(part.get("name", "")).to_lower().trim_suffix("s")] = true
	return own.filter(func(part): return not (part is Dictionary and family_names.has(str(part.get("name", "")).to_lower().strip_edges().trim_suffix("s"))))


static func problems(design: Dictionary, said: String) -> Array:
	var parts: Array = all_parts(design)
	if parts.is_empty():
		return ["there are no parts"]
	var out := []
	var thing := build(design, 10.0)
	var boxes: Dictionary = thing.get_meta("boxes")
	var counts: Dictionary = thing.get_meta("counts")
	thing.free()
	var within := func(a: String, b: String) -> bool:
		return (boxes[a] as Array).all(func(x: AABB): return (boxes[b] as Array).any(func(o: AABB): return o.grow(0.01).encloses(x)))
	var told := []
	# Only the model's own parts: a family's are code's, and right.
	var own: Array = design.get("parts", []).map(func(p): return str(p.get("name", "")) if p is Dictionary else "")
	for name in boxes:
		if not own.has(name):
			continue
		for other in boxes:
			if other == name or told.has(name):
				continue
			if within.call(name, other):
				if within.call(other, name):
					out.append("the %s and the %s are in the same place: put them on different sides" % [name, other])
					told.append(other)
				else:
					out.append("the %s is hidden inside the %s: put it on a side of it, outside" % [name, other])
				break
	# Proportions: one of the model's parts far bigger than the main body (round 4's airship had
	# its balloon inside a box twice its size).
	var main := str(parts[0].get("name", "")) if parts[0] is Dictionary else ""
	if boxes.has(main):
		var body_big := _longest(boxes[main][0])
		for name in boxes:
			if own.has(name) and name != main and _longest(boxes[name][0]) > body_big * TOO_BIG:
				out.append("one %s is bigger than the whole %s: make it smaller, or make the %s the main body" % [name, main, name])
		# Where: one of them far off it, which makes the whole thing take that much room.
		for name in boxes:
			if own.has(name) and name != main and (boxes[name] as Array).any(func(b: AABB): return _gap(b, boxes[main][0]) > body_big * TOO_FAR):
				out.append("a %s is far off the %s: put it on the %s, or nearer" % [name, main, main])
	var numbers := RegEx.create_from_string("\\b(\\d{2,4})\\b")
	for found in numbers.search_all(said):
		var wanted := int(found.get_string(1))
		if not counts.values().has(wanted):
			out.append("you were told %d of something: one part's count must be %d" % [wanted, wanted])
	return out


## How far apart two boxes are (0 if they touch).
static func _gap(a: AABB, b: AABB) -> float:
	var apart := (a.get_center() - b.get_center()).abs() - (a.size + b.size) / 2.0
	return apart.max(Vector3.ZERO).length()


static func _longest(box: AABB) -> float:
	return maxf(box.size.x, maxf(box.size.y, box.size.z))


## Where a part's copies go, from what it's on: [Transform3D]. Each copy's box is kept (by the
## part's name) for the parts on it.
static func _attached(part: Dictionary, boxes: Dictionary) -> Array:
	var size := _vec(part.get("size"), Vector3.ONE).abs().max(Vector3.ONE * 0.02)
	var count := clampi(int(part.get("count", 1)), 1, MOST_COPIES)
	var rows := clampi(int(part.get("rows", 1)), 1, count)
	var side := str(part.get("side", "top"))
	var facing := str(part.get("facing", "up"))
	var on_name := str(part.get("on", ""))
	var parents: Array = boxes.get(on_name, [])
	# On something that isn't there ("on the body" of a building, whose body is its walls): on the
	# main body, the first part, which is nearly always what's meant.
	if parents.is_empty() and on_name != "ground" and not boxes.is_empty():
		parents = boxes[boxes.keys()[0]]
	var out := []
	if parents.is_empty():
		var root := Transform3D(_basis(facing, Vector3.UP, size), Vector3(0, size.y / 2.0, 0))
		for i in count:
			var at := Vector3((i - (count - 1) / 2.0) * size.x * 1.2, size.y / 2.0, 0)
			out.append(Transform3D(root.basis, at))
	else:
		# On each copy of what it's on, if the count divides among them; else on the first.
		var on: Array = parents if count % parents.size() == 0 and parents.size() > 1 else [parents[0]]
		var each := int(count / float(on.size()))
		for parent in on:
			for spot in _spots(parent, side, each, rows, size):
				var normal: Vector3 = spot[1]
				out.append(Transform3D(_basis(facing, normal, size), spot[0]))
	return out


## The centres (and which way out) of `count` copies of something `size` big on a side of a box,
## spread evenly along it in rows: [[centre, normal]].
static func _spots(parent: AABB, side: String, count: int, rows: int, size: Vector3) -> Array:
	var faces: Array = [side]
	if side == "sides":
		faces = ["left", "right"]
	elif side == "ends":
		faces = ["front", "back"]
	var out := []
	# A row through the middle longer than what it's on goes round it instead (the bell tower's ten
	# ivy leaves made an 18 m bar across a 3 m tower: live, M11).
	if side == "middle" and count * size.x > parent.size.x * 1.2:
		side = "around"
	if side == "around" or side == "middle":
		var centre := parent.get_center()
		var radius := maxf(parent.size.x, parent.size.z) / 2.0 + maxf(size.x, size.z) / 2.0
		for i in count:
			if side == "middle":
				out.append([centre + Vector3((i - (count - 1) / 2.0) * size.x, 0, 0), Vector3.UP])
			else:
				var angle := TAU * i / count
				var way := Vector3(cos(angle), 0, sin(angle))
				out.append([Vector3(centre.x, parent.position.y + size.y / 2.0, centre.z) + way * radius * 0.9, way])
		return out
	for f in faces.size():
		var face: String = faces[f]
		var normal: Vector3 = NORMALS.get(face, Vector3.UP)
		var here := int(count / float(faces.size())) + (1 if f < count % faces.size() else 0)
		var per_row := ceili(here / float(rows))
		# The face's two directions to spread along: its length first.
		var along := Vector3.RIGHT if absf(normal.x) < 0.5 else Vector3.BACK
		var across := Vector3.UP if absf(normal.y) < 0.5 else Vector3.BACK
		if absf(normal.y) > 0.5:
			along = Vector3.RIGHT
		var centre := parent.get_center()
		var half := parent.size / 2.0
		var reach := (half * normal.abs()).length() + (size * normal.abs()).length() / 2.0 * 0.6
		for i in here:
			var row := int(i / float(per_row))
			var place := i % per_row
			var in_row := mini(per_row, here - row * per_row)
			var a := ((place + 0.5) / in_row - 0.5) * (parent.size * along).length() * 0.9
			var b := ((row + 0.5) / rows - 0.5) * (parent.size * across).length() * 0.8 if rows > 1 else 0.0
			out.append([centre + normal * reach + along * a + across * b, normal])
	return out


## Turns a unit shape (long way up) to point the way it's facing, scaled to `size` [length x,
## height y, width z] as it stands in the thing.
static func _basis(facing: String, normal: Vector3, size: Vector3) -> Basis:
	var axis := Vector3.UP
	match facing:
		"along":
			axis = Vector3.RIGHT
		"across":
			axis = Vector3.BACK
		"out":
			axis = normal
	if axis.is_equal_approx(Vector3.UP):
		return Basis(Vector3(size.x, 0, 0), Vector3(0, size.y, 0), Vector3(0, 0, size.z))
	if axis.is_equal_approx(Vector3.DOWN):
		return Basis(Vector3(size.x, 0, 0), Vector3(0, -size.y, 0), Vector3(0, 0, -size.z))
	if absf(axis.x) > 0.5:
		var s := signf(axis.x)
		return Basis(Vector3(0, -s, 0) * size.y, Vector3(s, 0, 0) * size.x, Vector3(0, 0, size.z))
	var t := signf(axis.z)
	return Basis(Vector3(size.x, 0, 0), Vector3(0, 0, t) * size.z, Vector3(0, -t, 0) * size.y)


## The first try's way: a centre, a turn in degrees, copies `step` apart, mirrored (z flipped).
static func _by_coordinates(part: Dictionary) -> Array:
	var centre := _vec(part.get("centre"), Vector3.ZERO)
	var size := _vec(part.get("size"), Vector3.ONE).abs().max(Vector3.ONE * 0.02)
	var turn := _vec(part.get("turn"), Vector3.ZERO)
	var step := _vec(part.get("step"), Vector3.ZERO)
	var copies := clampi(int(part.get("copies", 1)), 1, MOST_COPIES)
	var sides := [1.0, -1.0] if bool(part.get("mirrored", false)) and absf(centre.z) > 0.05 else [1.0]
	var out := []
	for side in sides:
		for i in copies:
			var at := centre + step * i
			var turned := Basis.from_euler(Vector3(deg_to_rad(turn.x * side), deg_to_rad(turn.y * side), deg_to_rad(turn.z)))
			out.append(Transform3D(turned * Basis.from_scale(size), Vector3(at.x, at.y, at.z * side)))
	return out


## A shape filling the unit box exactly (so a part's size is its size), made once.
static func _mesh(shape: String) -> Mesh:
	if not _meshes.has(shape):
		var made := _shape(shape)
		var box := made.get_aabb()
		var tool := SurfaceTool.new()
		tool.append_from(made, 0, Transform3D(Basis.from_scale(Vector3.ONE / box.size.max(Vector3.ONE * 0.001)), -box.get_center() / box.size.max(Vector3.ONE * 0.001)))
		_meshes[shape] = tool.commit()
	return _meshes[shape]


static func _shape(shape: String) -> Mesh:
	match shape:
		"cylinder":
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.5
			cylinder.bottom_radius = 0.5
			cylinder.height = 1.0
			cylinder.radial_segments = 16
			return cylinder
		"cone":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.5
			cone.height = 1.0
			cone.radial_segments = 16
			return cone
		"sphere":
			var sphere := SphereMesh.new()
			sphere.radius = 0.5
			sphere.height = 1.0
			sphere.radial_segments = 16
			sphere.rings = 8
			return sphere
		"wedge":
			var wedge := PrismMesh.new()
			wedge.size = Vector3.ONE
			wedge.left_to_right = 0.0
			return wedge
		"torus":
			var torus := TorusMesh.new()
			torus.inner_radius = 0.35
			torus.outer_radius = 0.5
			torus.rings = 16
			torus.ring_segments = 8
			return torus
		"capsule":
			var capsule := CapsuleMesh.new()
			capsule.radius = 0.25
			capsule.height = 1.0
			return capsule
		"arch":
			return _arch()
		"prism":
			var prism := PrismMesh.new()
			prism.size = Vector3.ONE
			return prism
		"gear":
			return _gear()
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	return box


## An arch: a round bar bent in a half circle, standing in the unit box (its feet on the floor at
## each end of its length, its top at the ceiling): a gateway, jawbones, a bridge, a horn.
static func _arch() -> Mesh:
	if _arch_mesh != null:
		return _arch_mesh
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bend := 0.4
	var thick := 0.1
	var along := 16
	var ring := 8
	var at := func(i: int, j: int) -> Vector3:
		var a := PI * i / along
		var b := TAU * j / ring
		var out := Vector3(cos(a), sin(a), 0) * (bend + thick * cos(b)) + Vector3(0, 0, thick * sin(b))
		return Vector3(out.x, (out.y + thick) / (bend + 2 * thick) - 0.5, out.z / (2 * thick))
	for i in along:
		for j in ring:
			var p00: Vector3 = at.call(i, j)
			var p10: Vector3 = at.call(i + 1, j)
			var p01: Vector3 = at.call(i, j + 1)
			var p11: Vector3 = at.call(i + 1, j + 1)
			for corner in [p00, p01, p10, p10, p01, p11]:
				tool.add_vertex(corner)
	tool.generate_normals()
	_arch_mesh = tool.commit()
	return _arch_mesh


## The model's colour, calmed: drawn a third of the way to the material's own and a little greyed,
## so a "#00ff00" field still sits in the painted look.
static func tempered(said: String, natural: Color) -> Color:
	var colour := colour_of(said, natural).lerp(natural, 0.35)
	return Color.from_hsv(colour.h, colour.s * 0.75, colour.v)


## A gear: a disc with twelve teeth round it, lying flat (its axle up).
static func _gear() -> Mesh:
	var tool := SurfaceTool.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.4
	disc.bottom_radius = 0.4
	disc.height = 0.3
	disc.radial_segments = 24
	tool.append_from(disc, 0, Transform3D.IDENTITY)
	var hub := CylinderMesh.new()
	hub.top_radius = 0.12
	hub.bottom_radius = 0.12
	hub.height = 0.5
	tool.append_from(hub, 0, Transform3D.IDENTITY)
	var tooth := BoxMesh.new()
	tooth.size = Vector3(0.14, 0.3, 0.1)
	for i in 12:
		var a := TAU * i / 12.0
		tool.append_from(tooth, 0, Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a)) * 0.44))
	return tool.commit()


## A pattern on a part ("stripes", "checks", "dots"), in its two colours: a small tiled picture.
static func _pattern(kind: String, one: Color, two: Color) -> Texture2D:
	var key := "%s %s %s" % [kind, one.to_html(), two.to_html()]
	if _patterns.has(key):
		return _patterns[key]
	var image := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for x in 32:
		for y in 32:
			var second := false
			match kind:
				"stripes":
					second = x >= 16
				"checks":
					second = (x >= 16) != (y >= 16)
				"dots":
					second = Vector2(x % 16 - 8, y % 16 - 8).length() < 4
			image.set_pixel(x, y, two if second else one)
	_patterns[key] = ImageTexture.create_from_image(image)
	return _patterns[key]


static func _material(kind: String, colour: String, pattern := "plain", colour2 := "") -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.resource_name = kind
	out.albedo_color = tempered(colour, MATERIAL_COLOURS.get(kind, Color(0.7, 0.7, 0.7)))
	if pattern in ["stripes", "checks", "dots"]:
		out.albedo_texture = _pattern(pattern, out.albedo_color, tempered(colour2, Color(0.95, 0.93, 0.88)))
		out.albedo_color = Color.WHITE
		out.uv1_scale = Vector3(8, 4, 1) if pattern == "stripes" else Vector3(4, 4, 1)
	out.roughness = 0.4 if SHINY.has(kind) else 0.9
	return out


## A colour as the model gave it: "#rrggbb", or a name ("dark grey", "rusty red": the last word that's
## a colour, darkened or lightened by "dark" and "light"), else the fallback.
static func colour_of(said: String, fallback: Color) -> Color:
	var text := said.strip_edges().to_lower().replace("grey", "gray")
	if text == "":
		return fallback
	var exact := Color.from_string(text.replace(" ", "_"), Color(0, 0, 0, 0))
	if exact.a > 0.0:
		return exact
	var words := text.split(" ", false)
	for i in range(words.size() - 1, -1, -1):
		var named := Color.from_string(words[i], Color(0, 0, 0, 0))
		if named.a > 0.0:
			if words.has("dark"):
				return named.darkened(0.4)
			if words.has("light") or words.has("pale"):
				return named.lightened(0.4)
			return named
	return fallback


static func _vec(value, fallback: Vector3) -> Vector3:
	if value is Array and (value as Array).size() >= 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return fallback


static func _bounds(body: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for piece in body.get_children():
		var mesh_box: AABB = (piece as MeshInstance3D).get_aabb()
		var moved: AABB = (piece as Node3D).transform * mesh_box
		box = moved if first else box.merge(moved)
		first = false
	return box
