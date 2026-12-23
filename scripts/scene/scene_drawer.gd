extends RefCounted
# gdlint: disable=max-line-length
## Draws a scene from the language's answer, knowing only shapes, numbers and colours (golden rules
## 3 and 4): the AI says what's there, where, how big and what colour, and designs each thing out of
## simple shapes; this turns those numbers into meshes. Nothing here knows what any thing, surface
## or weather is: a word is never read, only carried to the design it names.
##
##   var scene := SceneDrawer.draw(answer, designs, seed)   # a Node3D, with "camera_at" and "look_at" set as metadata
##
## answer: the language's answer (scripts/narration/language.gd). designs: {words: {"parts": [...]}},
## each thing's and each scattered thing's design, by its "what" (SceneDrawer.design_schema()).
##
## Coordinates: the traveller's way starts at the origin heading along +x; a heading of h degrees
## points along (cos h, 0, sin h), and turning right adds to it, so the right-hand side is
## (-sin h, 0, cos h), as in route.gd. Up is +y.

const SeededRng = preload("res://scripts/util/seeded_rng.gd")
const SceneMadeMesh = preload("res://scripts/scene/scene_made_mesh.gd")
const ScenePatch = preload("res://scripts/scene/scene_patch.gd")
const SceneParticles = preload("res://scripts/scene/scene_particles.gd")
const SceneLand = preload("res://scripts/scene/scene_land.gd")

const STEP := 2.0
## A way the answer gives no length goes this far (the journey's to fill: llm-tuning.md, d11).
const BLANK_LENGTH := 100.0
## The most of a narration's way that's drawn and ridden (about 40 s at the ride's speed): a longer
## journey is ridden off-screen, its last part shown (`in_sight`).
const SHOWN := 400.0
## With no way at all, the traveller stands here, and this much ground is drawn round them.
const MARGIN := 160.0
const CELL := 4.0
## How near the end of the way "around the place" and a stretch of -1 are.
const PLACE_REACH := 70.0
## The most of any one scattered thing, and of particles, so a picture stays quick to draw.
const MOST_SCATTER := 220
## What scatter not yet designed is drawn as, in metres: a low speck.
const SPECK := [0.35, 0.2, 0.35]
const MOST_PARTICLES := 2500
## A thing at least this long (and three times as long as it is wide), lying along the way, is drawn in pieces that bend as the way bends.
const BENDS := 20.0
## Ground nobody described: a plain grey, so a gap shows as a gap, not as some colour code chose.
const UNSAID := Color(0.5, 0.5, 0.5)
## The ground's look: its colour with its own painted tile over it (shaders/ground_tiles.gdshader).
const GROUND_SHADER := preload("res://shaders/ground_tiles.gdshader")
const SKY_SHADER := preload("res://shaders/painted_sky.gdshader")
## Tiles a ground strip can show: its first four grounds' (more are drawn in their colour).
const TILE_SLOTS := 4
## How much ground one tile covers, in metres (the shader's tile_m).
const TILE_M := 6.0
## The field of view, in degrees (tools/scene_shots.gd uses it too).
const FOV := 60.0
## {a ground's words: {"texture", "mean" (its mean colour, linear)}}: the tiles painted so far
## (scene_tiles.gd fills it), shown on every ground drawn with those words.
static var tiles := {}
## A ground strip's triangles (corners by index), by its number of rows: the same every time.
static var _triangles := {}


## The schema the AI designs one thing with: first how it looks from outside, part by part, in its own
## words, then simple shapes, each named, with a size, a place on the thing and a colour. The shapes are
## geometry, the only choice code offers; the words are the AI's thinking, never read here.
static func design_schema() -> Dictionary:
	var vec := {"type": "array", "items": {"type": "number"}}
	return {
		"title": "design",
		"type": "object",
		"properties": {
			"looks": {"type": "string"},
			"parts": {"type": "array", "items": {
				"type": "object",
				"properties": {
					"part": {"type": "string"},
					"shape": {"type": "string", "enum": ["box", "sphere", "cylinder", "cone", "torus", "capsule"]},  # list-check: not content (geometry: the shapes code can draw)
					"size_m": vec, "at_m": vec, "turn_deg": vec,
					"colour": {"type": "string"},
				},
				"required": ["part", "shape", "size_m", "at_m", "turn_deg", "colour"],
			}},
		},
		"required": ["looks", "parts"],
	}


## The scene, as a Node3D: the ground, the way, what's scattered, the things, particles and light.
static func draw(answer: Dictionary, designs: Dictionary, world_seed := 1) -> Node3D:
	var root := Node3D.new()
	root.name = "Scene"
	# Anything not the shape the schema asks for is left out, not guessed at.
	var stretches := _dicts(answer.get("stretches", []))
	var grounds := _dicts(answer.get("ground", []))
	var way := way_points(stretches)
	way["land_from"] = answer.get("land_from", {})  # the land the scene before left off with, and where it's drawn (SceneLand)
	way["swells"] = answer.get("swells_m", 0.0)  # how rolling the land is round here
	root.set_meta("way", way)
	# Beyond the drawn ground the land goes on to the horizon, as it is where the traveller ends.
	var points: Array = way["points"]
	var end_h := deg_to_rad(float(way["headings"][-1]))
	var beyond: Vector3 = points[-1] + Vector3(cos(end_h), 0.0, sin(end_h)) * STEP * 3.0
	var far := _dict(ground_at(beyond, grounds, way).get("surface", {}))
	root.add_child(_light(_dict(answer.get("light", {})), _colour(far.get("colour", ""), UNSAID)))
	root.add_child(_ground(grounds, way))
	if way["points"].size() > 1:
		root.add_child(_way(stretches, way))
	for sw in _dicts(answer.get("side_ways", [])):  # ways meeting the way (said, draft 40, or expected), at the angle they leave at; both sides: crossing it
		var leaves: Array = _along_way({"stretch": sw.get("stretch", 0), "along_m": sw.get("along_m", 0)}, way, 0.0)
		var angle := clampf(_num(sw.get("angle_deg", 90.0)), 10.0, 170.0)
		var side := str(sw.get("side", ""))
		for turn in ([-angle, 180.0 - angle] if side == "both" else [-angle if side == "left" else angle]):
			root.add_child(ScenePatch.side_way(leaves[0], float(leaves[1]) + turn, _num(sw.get("length_m", 30.0)), _num(sw.get("width_m", 3.0)),
				_paint(_colour(sw.get("colour", ""), UNSAID))), true)  # (readable names: SideWay, SideWay2, ...)
	var made := draw_made(answer, designs, way, world_seed)
	root.add_child(made)
	_frame(root, way, made.get_meta("placed"))
	return root


## What's made from designs, as one node ("Made"): the scattered things, the things, and particles.
## Drawn again whole as designs come in (the same seed, so all stays where it was).
static func draw_made(answer: Dictionary, designs: Dictionary, way: Dictionary, world_seed := 1) -> Node3D:
	var made := Node3D.new()
	made.name = "Made"
	var stretches := _dicts(answer.get("stretches", []))
	var grounds := _dicts(answer.get("ground", []))
	var things := _dicts(answer.get("things", []))
	var rng := SeededRng.make(world_seed, "scene")
	for g in grounds:
		for sc in _dicts(g.get("scatter", [])):
			var lying := _scatter(g, grounds, sc, _dict(designs.get(str(sc.get("what", "")), {})), stretches, way, rng)
			lying.set_meta("what", str(sc.get("what", "")).strip_edges())  # which design it is (growing in when it changes)
			made.add_child(lying)
	var placed := []
	for thing in things:
		var group := _thing(thing, _dict(designs.get(str(thing.get("what", "")), {})), way, rng, grounds)
		group.set_meta("what", str(thing.get("what", "")).strip_edges())
		made.add_child(group)
		placed.append(group)
	# A thing's own ground (from draft 39: a garden round a cottage, a yard by an inn): a patch round
	# it where it stands, and a path to the way if one leads there.
	for i in things.size():  # (many of a kind, a village's cottages: a patch round each, up to ScenePatch.MOST_COPIES)
		var own := _dict(things[i].get("own_ground", {}))
		var size := _vec(things[i].get("size_m", []), Vector3(1, 1, 1))
		var copies: Array = [placed[i]] if _num(things[i].get("count", 1)) <= 1.0 else placed[i].get_children().slice(0, ScenePatch.MOST_COPIES)
		for c in copies if str(own.get("what", "")).strip_edges() != "" else []:
			var patch := ScenePatch.disc(placed[i], _num(own.get("reach_m", 0.0))) if c == placed[i] else ScenePatch.disc_at(c.position, size, _num(own.get("reach_m", 0.0)))
			var points: Array = way["points"]
			var near := _nearest(Vector3(patch.x, patch.y, patch.z), points)
			var on: int = way["stretch"][near]
			var path_colour := _colour(_dict(_dict(stretches[on]).get("way", {})).get("colour", ""), UNSAID) if on < stretches.size() else UNSAID
			made.add_child(ScenePatch.build(str(placed[i].name), patch, _paint(_colour(own.get("colour", ""), UNSAID)),
				points[near] if own.get("path_to_way", false) == true else null, _paint(path_colour)), true)
	for p in _dicts(answer.get("particles", [])):
		if str(p.get("where", "")).strip_edges() != "everywhere":  # what falls everywhere is the weather's (SceneWeather), round the traveller
			made.add_child(_particles(p, things, placed, way, rng))
	made.set_meta("placed", placed)
	return made


## Draws a scene's made things again with the designs there are now, in place of the old.
static func redraw_made(scene: Node3D, answer: Dictionary, designs: Dictionary, world_seed := 1) -> void:
	var old := scene.get_node_or_null("Made")
	if old != null:
		scene.remove_child(old)
		old.queue_free()
	scene.add_child(draw_made(answer, designs, scene.get_meta("way"), world_seed))


## Every design a scene's answer wants: {words: what's said of it, for the designer}.
static func wanted_designs(answer: Dictionary) -> Dictionary:
	var wanted := {}
	for thing in _dicts(answer.get("things", [])):
		var words := str(thing.get("what", "")).strip_edges()
		if words != "":
			wanted[words] = "One is about %s m (width, depth, height); its main colour is %s." % [str(_list(thing.get("size_m", []))), str(thing.get("colour", ""))]
	for ground in _dicts(answer.get("ground", [])):
		for sc in _dicts(ground.get("scatter", [])):
			var words := str(sc.get("what", "")).strip_edges()
			if words != "" and not wanted.has(words):
				wanted[words] = "Many of these lie scattered on %s: make one, at its real size." % str(_dict(ground.get("surface", {})).get("what", "the ground"))
	# What the traveller rides in, in the answer's own words (SceneVehicle draws it, under the camera).
	var riding := str(answer.get("riding", "")).strip_edges()
	if riding != "" and not wanted.has(riding):
		wanted[riding] = "The traveller travels %s: make what carries them (on foot, the traveller themselves), at its real size." % riding
	return wanted


## The traveller's way as points every STEP metres: {"points": [Vector3], "headings": [deg],
## "stretch": [index of the stretch each point is on], "starts": [distance each stretch starts at],
## "lengths": [each stretch's length], "widths": [each stretch's way's width]}. A stretch turns evenly and climbs evenly over its length.
static func way_points(stretches: Array) -> Dictionary:
	var points := [Vector3.ZERO]
	var headings := [0.0]
	var which := [0]
	var starts := []
	var lengths := []
	var widths := []
	var p := Vector3.ZERO
	var h := 0.0
	var gone := 0.0
	for i in stretches.size():
		var s: Dictionary = stretches[i]
		var length := _num(s.get("length_m", 0.0))
		if length <= 0.0:
			length = BLANK_LENGTH
		starts.append(gone)
		lengths.append(length)
		widths.append(maxf(0.5, _num(s.get("way_width_m", 4.0))))
		var turn := _num(s.get("turn_deg", 0.0))
		var climb := _num(s.get("climb_m", 0.0))
		var steps := maxi(1, int(length / STEP))
		for k in steps:
			var mid := h + turn / steps * 0.5
			p += Vector3(cos(deg_to_rad(mid)), 0.0, sin(deg_to_rad(mid))) * (length / steps)
			p.y += climb / steps
			h += turn / steps
			points.append(p)
			headings.append(h)
			which.append(i)
		gone += length
	return {"points": points, "headings": headings, "stretch": which, "starts": starts, "lengths": lengths, "widths": widths, "step": STEP}


## The answer as the scene shows it. A way longer than SHOWN ("six days on the road") is ridden
## off-screen: only its last SHOWN metres are drawn, so what's at its end is in sight rather than
## hundreds of km on. The stretch it's cut in keeps its turn and climb per metre; things on the part
## ridden off-screen were passed on the way, and aren't drawn (nor their parts); ground beside it
## carries on from where the drawn way begins. The answer itself (what was said) is unchanged.
static func in_sight(answer: Dictionary) -> Dictionary:
	var stretches: Array = _list(answer.get("stretches", []))
	var total := 0.0
	for s in stretches:
		total += maxf(0.0, _num(_dict(s).get("length_m", 0.0)))
	if total <= SHOWN:
		return answer
	var skip := total - SHOWN
	var first := -1
	var cut := 0.0
	var kept := []
	var start := 0.0
	for i in stretches.size():
		var s: Dictionary = _dict(stretches[i])
		var length := maxf(0.0, _num(s.get("length_m", 0.0)))
		if first < 0 and start + length <= skip:
			start += length
			continue
		if first < 0:
			first = i
			cut = skip - start
			var share := (length - cut) / length
			s = s.duplicate()
			s["length_m"] = length - cut
			s["turn_deg"] = _num(s.get("turn_deg", 0.0)) * share
			s["climb_m"] = _num(s.get("climb_m", 0.0)) * share
		kept.append(s)
		start += length
	var out := answer.duplicate(true)
	out["stretches"] = kept
	var passed := {}
	var things := []
	for t in _dicts(answer.get("things", [])):
		var thing: Dictionary = t.duplicate(true)
		var at: Dictionary = _dict(thing.get("at", {}))
		var on := int(_num(at.get("stretch", -1)))
		var along := _num(at.get("along_m", 0.0))
		if on >= 0 and on < stretches.size() and (on < first or (on == first and along < cut)):
			passed[str(thing.get("id", ""))] = true
			continue
		if on >= first and on < stretches.size():
			at["stretch"] = on - first
			if on == first:
				at["along_m"] = along - cut
			thing["at"] = at
		things.append(thing)
	out["things"] = things.filter(func(t): return not passed.has(str(t.get("hangs_on", ""))))
	var grounds := []
	for g in _dicts(answer.get("ground", [])):
		var ground: Dictionary = g.duplicate(true)
		var by := int(_num(ground.get("stretch", -1)))
		if by >= 0:
			ground["stretch"] = maxi(0, by - first)
		grounds.append(ground)
	out["ground"] = grounds
	var side_ways := []
	for sw in _dicts(answer.get("side_ways", [])):  # moved with the stretches; one on the way ridden off-screen was passed
		var on := int(_num(sw.get("stretch", 0)))
		var along := _num(sw.get("along_m", 0.0))
		if on < first or (on == first and along < cut):
			continue
		var moved: Dictionary = sw.duplicate(true)
		moved["stretch"] = on - first
		moved["along_m"] = along - cut if on == first else along
		side_ways.append(moved)
	out["side_ways"] = side_ways
	return out


## Where `at` puts something: [position, heading of the way there]. stretch -1 (or one past the
## way) is round where the traveller ends; along_m is from that stretch's start.
static func place_of(at: Dictionary, way: Dictionary) -> Array:
	var points: Array = way["points"]
	var index := points.size() - 1
	var stretch := int(_num(at.get("stretch", -1)))
	if stretch >= 0 and stretch < way["starts"].size():
		var along := clampf(_num(at.get("along_m", 0.0)), 0.0, float(way["lengths"][stretch]))
		index = clampi(int((float(way["starts"][stretch]) + along) / STEP), 0, points.size() - 1)
	var base: Vector3 = points[index]
	var heading: float = way["headings"][index]
	var bearing := deg_to_rad(heading + _num(at.get("bearing_deg", 0.0)))
	var off := Vector3(cos(bearing), 0.0, sin(bearing)) * maxf(0.0, _num(at.get("distance_m", 0.0)))
	var spot := base + off
	spot.y = base.y + maxf(0.0, _num(at.get("height_m", 0.0)))
	return [spot, heading]


## The design built at its own size, from its parts: a Node3D whose origin is the thing's base.
## A design made from a picture ("made", a .glb file) is that shape, in its own colours, instead of its parts.
static func build_design(design: Dictionary, colour := UNSAID) -> Node3D:
	var node := Node3D.new()
	var made := _made_mesh(str(design.get("made", design.get("stand_in", ""))))  # a like thing stands in till its own is made
	if made:
		var shape := MeshInstance3D.new()
		shape.mesh = made
		var own := StandardMaterial3D.new()
		own.vertex_color_use_as_albedo = true
		# The picture's colours, as they were painted (sRGB).
		own.vertex_color_is_srgb = true
		own.roughness = 0.85
		shape.material_override = own
		node.add_child(shape)
	for part in [] if made else _list(design.get("parts", [])):
		if not part is Dictionary:
			continue
		var mesh := _shape(str(part.get("shape", "box")), _vec(part.get("size_m", []), Vector3.ONE))
		var inst := MeshInstance3D.new()
		inst.mesh = mesh
		inst.material_override = _paint(_colour(part.get("colour", ""), UNSAID))
		var at := _vec(part.get("at_m", []), Vector3.ZERO)
		var turn := _vec(part.get("turn_deg", []), Vector3.ZERO)
		inst.rotation_degrees = turn
		# A part's at_m is where its bottom centre is; meshes are centred, so lift by half its height.
		inst.position = at + Vector3(0.0, _vec(part.get("size_m", []), Vector3.ONE).y * 0.5, 0.0)
		node.add_child(inst)
	if node.get_child_count() == 0:
		# Not designed: a plain block, so it's there and its size shows.
		var inst := MeshInstance3D.new()
		inst.mesh = _shape("box", Vector3.ONE)
		inst.material_override = _paint(colour)
		inst.position = Vector3(0.0, 0.5, 0.0)
		node.add_child(inst)
	# A design is a shape; where it stands is the answer's (at.height_m). So it stands on its lowest part.
	# (A part meant below ground, a hull or a well, is lifted with the rest: rough and right.)
	var lowest := extent_of(node).position.y
	for child in node.get_children():
		(child as Node3D).position.y -= lowest
	return node


## How big a built design is: its parts' bounding box.
static func extent_of(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for child in node.get_children():
		if child is MeshInstance3D:
			var b: AABB = (child as MeshInstance3D).get_aabb()
			b = (child as MeshInstance3D).transform * b
			box = b if first else box.merge(b)
			first = false
	return box


static func _thing(thing: Dictionary, design: Dictionary, way: Dictionary, rng: RandomNumberGenerator, grounds := []) -> Node3D:
	var group := Node3D.new()
	group.name = str(thing.get("id", "thing")).validate_node_name()
	var where := place_of(_dict(thing.get("at", {})), way)
	var centre: Vector3 = where[0]
	var heading: float = where[1]
	var count := clampi(int(_num(thing.get("count", 1))), 1, 200)
	var extent := maxf(0.0, _num(thing.get("extent_m", 0.0)))
	var facing := heading + _num(thing.get("facing_deg", 0.0))
	# Each of a group turned its own way within the spread the language gives (0: all one way, a row; up to 180: grazing animals).
	var spread := clampf(_num(thing.get("facing_spread_deg", 0.0)), 0.0, 180.0)
	var size := _vec(thing.get("size_m", []), Vector3(1, 1, 1))
	var arrangement := str(thing.get("arrangement", ""))
	var at := _dict(thing.get("at", {}))
	var turned := facing - heading
	centre += _off_the_way(at, way, size, arrangement, extent, turned, heading)
	# One thing that rings round (a town's wall): the ring is that thing, drawn in pieces all the way round.
	var pieces := clampi(ceili(TAU * extent / maxf(size.y, 2.0)), 8, 48) if arrangement == "ring round" and count == 1 and extent > 0.0 else 0
	# One long thing lying along the way (a wall, a hedge, a quay): it bends as the way bends, in pieces.
	var lengthways: bool = count == 1 and pieces == 0 and size.y >= BENDS and size.y >= 3.0 * size.x and absf(sin(deg_to_rad(turned))) < 0.5 and way["points"].size() > 1
	if lengthways:
		# Only where the way turns beside it: on a straight way it lies whole.
		var ends := [_along_way(at, way, -size.y * 0.5)[1], _along_way(at, way, size.y * 0.5)[1]]
		lengthways = absf(float(ends[1]) - float(ends[0])) > 5.0
	var along := clampi(ceili(size.y / (BENDS * 0.5)), 2, 60) if lengthways else 0
	for k in maxi(count, maxi(pieces, along)):
		var one := build_design(design, _colour(thing.get("colour", ""), UNSAID))
		if pieces > 0:
			var a := TAU * k / pieces
			_fit(one, Vector3(size.x, TAU * extent / pieces, size.z))
			one.position = centre + Vector3(cos(a), 0.0, sin(a)) * extent
			one.rotation_degrees.y = -rad_to_deg(a) - 90.0
		elif along > 0:
			_fit(one, Vector3(size.x, size.y / along, size.z))
			var piece := _along_way(at, way, size.y * ((k + 0.5) / along - 0.5))
			one.position = piece[0] + _off_the_way(at, way, size, arrangement, extent, turned, piece[1])
			one.rotation_degrees.y = -(float(piece[1]) + turned)
		elif arrangement == "in a line":
			# The language gives each one's facing, not a line's: a line runs along the way, bending as it bends.
			_fit(one, size)
			var length := extent if extent > 0.0 else count * 4.0
			var here := _along_way(at, way, length * (float(k) / maxi(count - 1, 1) - 0.5) if count > 1 else 0.0)
			one.position = here[0] + _off_the_way(at, way, size, arrangement, extent, turned, here[1])
			one.rotation_degrees.y = -(float(here[1]) + turned) - _own_turn(thing, k, spread)
		else:
			_fit(one, size)
			one.position = centre + _arranged(arrangement, k, count, extent, rng)
			# Round a ring, each one faces along it.
			one.rotation_degrees.y = -facing - (360.0 * k / count if arrangement == "ring round" else 0.0) - _own_turn(thing, k, spread)
		group.add_child(one)
	for one in group.get_children():  # each on the land's slope where it stands (SceneLand)
		one.position.y += SceneLand.rise(one.position, ground_at(one.position, grounds, way), way)
	centre.y += SceneLand.rise(centre, ground_at(centre, grounds, way), way)
	group.set_meta("centre", centre)
	group.set_meta("reach", maxf(maxf(size.x, maxf(size.y, size.z)), extent))
	return group


## How far one of a group turns from the group's facing, within the spread: the same every time it's
## drawn (from its id and its number, not the scene's random numbers, so the rest are laid out as before).
static func _own_turn(thing: Dictionary, k: int, spread: float) -> float:
	if spread <= 0.0:
		return 0.0
	var own := RandomNumberGenerator.new()
	own.seed = hash("%s %d" % [str(thing.get("id", thing.get("what", ""))), k])
	return own.randf_range(-spread, spread)


## Where `at` says, moved `offset` metres along the way (following its bends; past either end, straight
## on): [position, heading of the way there].
static func _along_way(at: Dictionary, way: Dictionary, offset: float) -> Array:
	var points: Array = way["points"]
	var stretch := int(_num(at.get("stretch", -1)))
	var gone := (points.size() - 1) * STEP
	if stretch >= 0 and stretch < way["starts"].size():
		gone = float(way["starts"][stretch]) + clampf(_num(at.get("along_m", 0.0)), 0.0, float(way["lengths"][stretch]))
	gone += offset
	var index := clampi(int(gone / STEP), 0, points.size() - 1)
	var heading: float = way["headings"][index]
	var h := deg_to_rad(heading)
	var base: Vector3 = points[index] + Vector3(cos(h), 0.0, sin(h)) * (gone - index * STEP)
	var bearing := deg_to_rad(heading + _num(at.get("bearing_deg", 0.0)))
	var spot := base + Vector3(cos(bearing), 0.0, sin(bearing)) * maxf(0.0, _num(at.get("distance_m", 0.0)))
	spot.y = base.y + maxf(0.0, _num(at.get("height_m", 0.0)))
	return [spot, heading]


## How far out from where `at` says a thing beside the way must move so that all of it is beside the
## way: distance_m is how far it is from the way, so its nearest edge is that far (and never on the
## way itself). Something ahead or behind, or up in the air, stays where it was said to be.
static func _off_the_way(at: Dictionary, way: Dictionary, size: Vector3, arrangement: String, extent: float, turned: float, heading: float) -> Vector3:
	var bearing := deg_to_rad(_num(at.get("bearing_deg", 0.0)))
	if absf(sin(bearing)) < 0.5 or _num(at.get("height_m", 0.0)) > 0.0:
		return Vector3.ZERO
	# How far one reaches across the way, turned as it faces, and how far its arrangement spreads across.
	var t := deg_to_rad(turned)
	var across := (absf(sin(t)) * size.y + absf(cos(t)) * size.x) * 0.5
	if arrangement == "ring round":
		across += extent
	elif arrangement == "cluster" or arrangement == "scattered":
		across += extent * 0.5
	var stretch := int(_num(at.get("stretch", -1)))
	var widths: Array = way.get("widths", [])
	var half := 2.0 if widths.is_empty() else float(widths[clampi(stretch, 0, widths.size() - 1) if stretch >= 0 else -1]) * 0.5
	var said := maxf(0.0, _num(at.get("distance_m", 0.0)))
	# Out from where it was put, along the side it's on, until its nearest edge is as far as said.
	var out := maxf(said, half + 0.5) + across - said
	var side := deg_to_rad(heading + (90.0 if sin(bearing) > 0.0 else -90.0))
	return Vector3(cos(side), 0.0, sin(side)) * out * absf(sin(bearing))


## Where the k-th of `count` goes, from the arrangement's middle (a line is laid along the way:
## `_along_way`). A ring goes round, a cluster bunches, a scattering spreads; anything else stands at
## the middle.
static func _arranged(arrangement: String, k: int, count: int, extent: float, rng: RandomNumberGenerator) -> Vector3:
	if count <= 1:
		return Vector3.ZERO
	if arrangement == "ring round":
		var radius := extent if extent > 0.0 else count * 1.5
		var a := TAU * k / count
		return Vector3(cos(a), 0.0, sin(a)) * radius
	# Both spread over the width said (extent_m is a cluster's or a scattering's width): a cluster
	# thicker towards its middle, a scattering even.
	var spread := extent if extent > 0.0 else sqrt(count) * 4.0
	var a2 := rng.randf() * TAU
	var out := rng.randf() if arrangement == "cluster" else sqrt(rng.randf())
	return Vector3(cos(a2), 0.0, sin(a2)) * spread * 0.5 * out


## Scales a built design to the size the answer gave, side by side: the answer says how big it is
## (an 80 m hedge is 80 m long, whatever shape its design was drawn at). The answer's size is width,
## depth, height; a design's sides are length (x, front to back, so the answer's depth), height (y)
## and width (z). A side the answer gives no size, or the design none, keeps its scale.
static func _fit(node: Node3D, size: Vector3) -> void:
	var box := extent_of(node)
	var wanted := Vector3(size.y, size.z, size.x)
	var scale := Vector3.ONE
	for i in 3:
		if box.size[i] > 0.001 and wanted[i] > 0.0:
			scale[i] = wanted[i] / box.size[i]
	node.scale = scale


## The ground: a strip along the way, MARGIN either side, each row at the height of its point of the
## way (water lies flat, below the way's lowest), coloured by the ground the answer says is there.
## Its parts: "Along" the way, "Ahead" past its end and "Behind" before its start, MARGIN each, so
## a scene that follows on can hide what this one says lies ahead of it.
static func _ground(grounds: Array, way: Dictionary) -> Node3D:
	var node := Node3D.new()
	node.name = "Ground"
	var points: Array = way["points"]
	var headings: Array = way["headings"]
	var water_level := INF
	for p in points:
		water_level = minf(water_level, p.y - 0.3)
	var along := []
	for i in points.size():
		along.append([points[i], float(headings[i]), i])
	var reach := int(MARGIN / CELL)
	var ahead := []
	var behind := []
	var end_h := deg_to_rad(float(headings[-1]))
	var start_h := deg_to_rad(float(headings[0]))
	for k in reach + 1:
		ahead.append([points[-1] + Vector3(cos(end_h), 0.0, sin(end_h)) * CELL * k, float(headings[-1]), points.size() - 1])
		behind.push_front([points[0] - Vector3(cos(start_h), 0.0, sin(start_h)) * CELL * k, float(headings[0]), 0])
	node.add_child(_strip("Along", along, grounds, way, water_level))
	node.add_child(_strip("Ahead", ahead, grounds, way, water_level))
	node.add_child(_strip("Behind", behind, grounds, way, water_level))
	return node


## One part of the ground: rows across the way ([centre, heading, the way's point it belongs to]),
## each MARGIN either side, a vertex every CELL.
static func _strip(called: String, rows: Array, grounds: Array, way: Dictionary, water_level: float) -> MeshInstance3D:
	var points: Array = way["points"]
	var side := int(MARGIN / CELL)
	var columns := side * 2 + 1
	var verts := PackedVector3Array()
	var colours := PackedColorArray()
	var painted := {}  # a colour's words read once
	var weights := PackedFloat32Array()
	var slots: Array = []  # the grounds' words with a tile slot here, in order
	# Away from where the traveller ends, "around the place" never applies: without it, a ground is the
	# same all along a row's side.
	var plain := grounds.filter(func(g): return not (g is Dictionary and str(g.get("where", "")) == "around the place"))
	for row in rows:
		var centre: Vector3 = row[0]
		var h := deg_to_rad(float(row[1]))
		var right := Vector3(-sin(h), 0.0, cos(h))
		var near: int = row[2]
		# Along a row only the side changes, but near where the traveller ends ("around the place").
		var left_of := ground_at(centre - right * CELL, plain, way, near)
		var right_of := ground_at(centre + right * CELL, plain, way, near)
		for c in columns:
			var v: Vector3 = centre + right * CELL * (c - side)
			var by_end := plain.size() < grounds.size() and Vector3(v.x - points[-1].x, 0.0, v.z - points[-1].z).length() < PLACE_REACH
			var ground := ground_at(v, grounds, way, near) if by_end or c == side else (right_of if c > side else left_of)
			var surface := _dict(ground.get("surface", {}))
			v.y = water_level if surface.get("water", false) == true else float(points[near].y) + SceneLand.rise(v, ground, way, near)  # the land's shape
			verts.append(v)
			var said := str(surface.get("colour", "")) if not ground.is_empty() else ""
			if not painted.has(said):
				painted[said] = _colour(said, UNSAID)
			colours.append(painted[said])
			var words := str(surface.get("what", "")).strip_edges()
			if words != "" and not slots.has(words) and slots.size() < TILE_SLOTS:
				slots.append(words)
			var slot := slots.find(words) if words != "" else -1
			for k in TILE_SLOTS:
				weights.append(1.0 if k == slot else 0.0)
	# Built straight from arrays (each corner once, its triangles by index): a scene's ground is
	# thousands of corners, and drawn as the ride goes on it mustn't make a hitch.
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for r in rows.size():
		for c in columns:
			var i := r * columns + c
			var across: Vector3 = verts[r * columns + mini(c + 1, columns - 1)] - verts[r * columns + maxi(c - 1, 0)]
			var on: Vector3 = verts[mini(r + 1, rows.size() - 1) * columns + c] - verts[maxi(r - 1, 0) * columns + c]
			var n := on.cross(across).normalized() if rows.size() > 1 else Vector3.UP
			normals[i] = n if n.y >= 0.0 else -n
	if not _triangles.has(rows.size()):
		var made := PackedInt32Array()
		for r in rows.size() - 1:
			for c in columns - 1:
				var i := r * columns + c
				made.append_array([i, i + columns + 1, i + 1, i, i + columns, i + columns + 1])  # facing up (Godot's front faces wind clockwise)
		_triangles[rows.size()] = made
	var indices: PackedInt32Array = _triangles[rows.size()]
	var inst := MeshInstance3D.new()
	inst.name = called
	if rows.size() > 1:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_CUSTOM0] = weights
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		inst.mesh = mesh
	inst.material_override = _tiled()
	inst.set_meta("tile_words", slots)
	for words in slots:
		if tiles.has(words):
			show_tile(inst, words, 0.0)
	return inst


## The ground's and way's material: their colour, with up to four tiles to come.
static func _tiled() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GROUND_SHADER
	mat.set_shader_parameter("shown", Vector4.ZERO)  # a shader's own defaults aren't read back
	mat.set_shader_parameter("tile_m", TILE_M)
	return mat


## A tile shown on a ground strip that has a slot for its words: at once, or fading in over fade seconds.
static func show_tile(strip: MeshInstance3D, words: String, fade: float) -> void:
	var slot: int = (strip.get_meta("tile_words", []) as Array).find(words)
	if slot < 0 or not tiles.has(words):
		return
	var mat := strip.material_override as ShaderMaterial
	mat.set_shader_parameter("tile%d" % slot, tiles[words]["texture"])
	var mean: Color = tiles[words]["mean"]
	mat.set_shader_parameter("mean%d" % slot, Vector3(mean.r, mean.g, mean.b))
	var shown: Vector4 = mat.get_shader_parameter("shown")
	if fade <= 0.0 or not strip.is_inside_tree():
		shown[slot] = 1.0
		mat.set_shader_parameter("shown", shown)
		return
	strip.create_tween().tween_method(func(t: float) -> void:
		var now: Vector4 = mat.get_shader_parameter("shown")
		now[slot] = t
		mat.set_shader_parameter("shown", now), shown[slot], 1.0, fade)


## Which of the answer's grounds is at v ({} if none): one beside the way's stretch on that side,
## ahead past its end, round where the traveller ends; else one that's everywhere. The last said
## of the most particular wins.
static func ground_at(v: Vector3, grounds: Array, way: Dictionary, near := -1) -> Dictionary:
	var points: Array = way["points"]
	if near < 0:
		near = _nearest(v, points)
	var p: Vector3 = points[near]
	var h := deg_to_rad(float(way["headings"][near]))
	var right := Vector3(-sin(h), 0.0, cos(h))
	var ahead := Vector3(cos(h), 0.0, sin(h))
	var flat := Vector3(v.x - p.x, 0.0, v.z - p.z)
	var side := "right" if flat.dot(right) > 0.0 else "left"
	var last := near == points.size() - 1
	var past_end := last and flat.dot(ahead) > STEP
	var by_end := Vector3(v.x - points[-1].x, 0.0, v.z - points[-1].z).length() < PLACE_REACH
	var stretch: int = way["stretch"][near]
	var found := {}
	var everywhere := {}
	for g in grounds:
		var where := str(g.get("where", ""))
		var on := int(_num(g.get("stretch", -1)))
		var this_stretch: bool = on < 0 or on == stretch or way["starts"].is_empty()
		if where == "everywhere":
			everywhere = g
		elif (where == "left" or where == "right") and where == side and this_stretch and not past_end:
			found = g
		elif where == "ahead" and past_end:
			found = g
		elif where == "around the place" and by_end:
			found = g
	return found if not found.is_empty() else everywhere


## The way itself: a strip along its points, as wide as each stretch says, in its surface's colour,
## with its own painted tile running along it (as the ground's, shaders/ground_tiles.gdshader).
static func _way(stretches: Array, way: Dictionary) -> MeshInstance3D:
	var points: Array = way["points"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var slots: Array = []
	var gone := 0.0  # metres along the way, for the tile
	for i in points.size() - 1:
		var s: Dictionary = stretches[way["stretch"][i + 1]]
		var half := maxf(0.5, _num(s.get("way_width_m", 4.0))) * 0.5
		var colour := _colour(_dict(s.get("way", {})).get("colour", ""), UNSAID)
		var words := str(_dict(s.get("way", {})).get("what", "")).strip_edges()
		if words != "" and not slots.has(words) and slots.size() < TILE_SLOTS:
			slots.append(words)
		var slot := slots.find(words) if words != "" else -1
		var weight := Color(1.0 if slot == 0 else 0.0, 1.0 if slot == 1 else 0.0, 1.0 if slot == 2 else 0.0, 1.0 if slot == 3 else 0.0)
		var next: float = gone + (points[i + 1] as Vector3).distance_to(points[i])
		var across := half / TILE_M
		var a: Vector3 = points[i] + Vector3.UP * 0.08
		var b: Vector3 = points[i + 1] + Vector3.UP * 0.08
		var ha := deg_to_rad(float(way["headings"][i]))
		var hb := deg_to_rad(float(way["headings"][i + 1]))
		var ra := Vector3(-sin(ha), 0.0, cos(ha)) * half
		var rb := Vector3(-sin(hb), 0.0, cos(hb)) * half
		var uvs := [Vector2(-across, gone / TILE_M), Vector2(across, gone / TILE_M), Vector2(across, next / TILE_M), Vector2(-across, gone / TILE_M), Vector2(across, next / TILE_M), Vector2(-across, next / TILE_M)]
		var corners := [a - ra, a + ra, b + rb, a - ra, b + rb, b - rb]
		for k in corners.size():
			st.set_color(colour)
			st.set_uv(uvs[k])
			st.set_custom(0, weight)
			st.add_vertex(corners[k])
		gone = next
	st.generate_normals()
	var inst := MeshInstance3D.new()
	inst.name = "Way"
	inst.mesh = st.commit()
	inst.material_override = _tiled()
	inst.set_meta("tile_words", slots)
	(inst.material_override as ShaderMaterial).set_shader_parameter("along_way", true)
	for words in slots:
		if tiles.has(words):
			show_tile(inst, words, 0.0)
	return inst


## What lies scattered on a ground: as many as its density says over the ground's area (up to
## MOST_SCATTER), each built from its design (its made shape, once there is one) at the height the
## answer gives it, else at the design's own size, at seeded spots on it.
static func _scatter(ground: Dictionary, grounds: Array, scatter: Dictionary, design: Dictionary, stretches: Array, way: Dictionary, rng: RandomNumberGenerator) -> Node3D:
	var group := Node3D.new()
	group.name = "Scatter"
	var points: Array = way["points"]
	var per := maxf(0.0, _num(scatter.get("per_100_m2", 0.0)))
	if per <= 0.0:
		return group
	# A made shape, or a like thing's standing in, has no size of its own (they're all about a metre
	# across): it's drawn at its design's size (the parts' longest side), so till it's designed it isn't
	# drawn made. (Drawn as it came, a stand-in forest's trees were a metre tall: playtest, 20 Dec.)
	var shape := str(design.get("made", design.get("stand_in", "")))
	var made_too := shape if not _list(design.get("parts", [])).is_empty() and _made_mesh(shape) else ""
	design = design.duplicate()
	design.erase("made")
	design.erase("stand_in")
	# Not designed yet: a low speck a little darker than the ground, so something's there at once
	# without saying what (a block the size of one unknown thing would be wrong a hundred times over).
	var tall := maxf(0.0, _num(scatter.get("height_m", 0.0)))
	if _list(design.get("parts", [])).is_empty():
		tall = 0.0
		var under := _colour(_dict(ground.get("surface", {})).get("colour", ""), UNSAID).darkened(0.35)
		design = {"parts": [{"shape": "sphere", "size_m": SPECK, "at_m": [0, 0, 0], "colour": "#" + under.to_html(false)}]}
	# Where this ground is, by trying spots round the way: its share of the tries is its share of
	# the area, and those spots are where things go.
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in points:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	lo -= Vector2(MARGIN * 0.6, MARGIN * 0.6)
	hi += Vector2(MARGIN * 0.6, MARGIN * 0.6)
	var area := (hi.x - lo.x) * (hi.y - lo.y)
	var tries := 1500
	var spots := []
	for k in tries:
		var v := Vector3(rng.randf_range(lo.x, hi.x), 0.0, rng.randf_range(lo.y, hi.y))
		var near := _nearest(v, points)
		if points.size() > 1 and (near == 0 or near == points.size() - 1):
			continue  # beside the way only: past its ends is the next scene's (or the last one's) ground
		var half := 2.5
		var on: int = way["stretch"][near]
		if on < stretches.size() and stretches[on] is Dictionary:
			half = maxf(0.5, _num(stretches[on].get("way_width_m", 4.0))) * 0.5 + 0.5
		var flat := Vector3(v.x - points[near].x, 0.0, v.z - points[near].z)
		if flat.length() < half:
			continue  # not on the way itself
		if ground_at(v, grounds, way, near) == ground:
			v.y = points[near].y + SceneLand.rise(v, ground, way, near)
			spots.append(v)
	var wanted := mini(mini(int(per * area * spots.size() / tries / 100.0), MOST_SCATTER), spots.size())
	# Each part drawn once for all of them (a MultiMesh), so drawing it again as its design comes is quick.
	var places := []
	for k in wanted:
		places.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), spots[k]))
	group.set_meta("places", places)  # where each lies (tools/scene_map.gd: without a window, a MultiMesh keeps no transforms)
	var proto := build_design(design)
	if made_too != "":
		var sized := extent_of(proto).size
		proto.free()
		proto = build_design({"made": made_too})
		var own := extent_of(proto).size
		proto.scale = Vector3.ONE * maxf(sized.x, maxf(sized.y, sized.z)) / maxf(0.01, maxf(own.x, maxf(own.y, own.z)))
	# The storyteller's height for one, from draft 36: it knows the scene, where the designer had only
	# the words, and guessed gravel 2 m tall and rocks 6 m (logs, 20 Dec).
	if tall > 0.0:
		proto.scale = Vector3.ONE * tall / maxf(0.01, extent_of(proto).size.y)
	group.set_meta("scale", proto.scale.x)  # (as places: without a window a MultiMesh keeps no transforms)
	for part in proto.get_children():
		if not part is MeshInstance3D:
			continue
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		var mesh := (part as MeshInstance3D).mesh
		multi.mesh = mesh.get_meta("light", mesh) if mesh != null else mesh  # a made shape's light copy (SCATTER_TRIANGLES)
		multi.instance_count = wanted
		for k in wanted:
			multi.set_instance_transform(k, places[k] * proto.transform * (part as MeshInstance3D).transform)
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = multi
		inst.material_override = (part as MeshInstance3D).material_override
		group.add_child(inst)
	proto.free()
	group.set_meta("spots", places.map(func(t: Transform3D) -> Vector3: return t.origin))
	return group


## Particles moving (SceneParticles): through the air, or rising or falling from the top of the thing they come from.
static func _particles(p: Dictionary, things: Array, placed: Array, way: Dictionary, rng: RandomNumberGenerator) -> Node3D:
	var source := Vector3.INF
	var from := str(p.get("where", ""))
	for i in things.size():
		if str(things[i].get("id", "")) == from and from != "":
			source = placed[i].get_meta("centre") + Vector3.UP * _vec(things[i].get("size_m", []), Vector3.ONE).z  # from its top
	var points: Array = way["points"]
	return SceneParticles.moving(_colour(p.get("colour", ""), UNSAID), _num(p.get("fall_m_s", 0.0)), _num(p.get("per_m3", 0.0)), source,
		points[int(points.size() / 2.0)], MOST_PARTICLES, rng)


## The light: the sun at its height, the sky's colour, cloud dimming it, haze as fog.
static func _light(light: Dictionary, land := UNSAID) -> Node3D:
	var node := Node3D.new()
	node.name = "Light"
	var sun_height := _num(light.get("sun_height_deg", 40.0))
	var cloud := clampf(_num(light.get("cloud", 0.0)), 0.0, 1.0)
	var haze := clampf(_num(light.get("haze", 0.0)), 0.0, 1.0)
	var sky_colour := _colour(light.get("sky_colour", ""), UNSAID)
	var sun := DirectionalLight3D.new()
	var night := sun_height < 0.0  # the sun's down: the light's a pale moon, high, and the stars are out
	sun.rotation_degrees = Vector3(-35.0 if night else -maxf(sun_height, 2.0), -60.0, 0.0)
	sun.light_color = Color(0.75, 0.8, 1.0) if night else Color.WHITE
	var up := clampf(sin(deg_to_rad(sun_height)), 0.0, 1.0)
	# Night stays darker and coloured by its sky, but can be made out (as eyes get used to the dark).
	sun.light_energy = (0.2 + 0.7 * up) * (1.0 - 0.5 * cloud)
	sun.shadow_enabled = true
	node.add_child(sun)
	# The painted sky (the old game's): its colours, a sun or moon where the light comes from, clouds, stars.
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	var grey := Color(0.6, 0.62, 0.65) * (0.3 + 0.7 * up)
	var top := sky_colour.lerp(grey, cloud * 0.7)
	var horizon := top.lerp(Color.WHITE, 0.35 * up)
	# The land far off is lit as the near ground is: darker as the sun goes down.
	var far_land := land.darkened(0.55 * (1.0 - up))
	var cloud_colour := Color(1.0, 0.98, 0.95) * (0.3 + 0.7 * up)
	for key_value in [["top_color", top], ["horizon_color", horizon], ["ground_color", far_land.lerp(horizon, 0.3)], ["cloud_color", cloud_colour],
			["cloud_shade", cloud_colour.darkened(0.3)], ["cloud_cover", cloud], ["sun_size", 0.012 if night else 0.02],
			["stars", clampf(-sun_height / 8.0, 0.0, 1.0) * (1.0 - cloud)]]:
		sky_mat.set_shader_parameter(key_value[0], key_value[1])
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# The air's light: the sky's colour, but never so dark nothing shows.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = top.lerp(Color(0.8, 0.82, 0.88), 0.3 + 0.4 * up)
	env.ambient_light_energy = 0.45 + 0.25 * up
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0 + 0.6 * (1.0 - up)  # eyes get used to the dark: the lower the sun, the more the picture is brightened
	if haze > 0.02:
		env.fog_enabled = true
		env.fog_light_color = horizon
		env.fog_density = 0.0005 + haze * 0.006
		env.fog_sky_affect = 0.0  # haze on the land: the sky's own (fog would hide its sun, clouds and stars)
	var world := WorldEnvironment.new()
	world.environment = env
	node.add_child(world)
	return node


## Where to look from: back along the way from what's to be seen (the things, or the way's end),
## a little above eye height, looking at it. Set as the root's "camera_at" and "look_at".
static func _frame(root: Node3D, way: Dictionary, placed: Array) -> void:
	var points: Array = way["points"]
	# Everything there (within reach of the way) and the ground under it: the view takes it all in.
	var box := AABB()
	var any := false
	for g in placed:
		for one in (g as Node3D).get_children():
			var b: AABB = (one as Node3D).transform * extent_of(one)
			if b.get_center().distance_to(points[0]) > 1500.0 and b.get_center().distance_to(points[-1]) > 1500.0:
				continue
			box = b if not any else box.merge(b)
			any = true
	if not any:
		# Nothing there: the view along the way, as the traveller has come.
		var back := maxi(0, points.size() - 1 - int(45.0 / STEP))
		var from: Vector3 = points[back]
		var ahead := Vector3(cos(deg_to_rad(float(way["headings"][back]))), 0.0, sin(deg_to_rad(float(way["headings"][back]))))
		if from.distance_to(points[-1]) < 12.0:
			from = points[-1] - ahead * 30.0
			from.y = points[-1].y
		root.set_meta("camera_at", from + Vector3.UP * 3.0)
		root.set_meta("look_at", from + ahead * 60.0 + Vector3.UP * 1.0)
		return
	var centre := box.get_center()
	var near := _nearest(centre, points)
	var floor_y: float = points[near].y
	box = box.expand(Vector3(centre.x, floor_y, centre.z))
	centre = box.get_center()
	var radius := maxf(box.size.length() * 0.5, 2.0)
	# From behind the traveller's heading there, a little to the left and above, far enough to fit it all.
	var h := deg_to_rad(float(way["headings"][near])) - 0.4
	var away := radius / sin(deg_to_rad(FOV * 0.5)) * 0.9
	var lift := deg_to_rad(18.0)
	var eye := centre - Vector3(cos(h), 0.0, sin(h)) * away * cos(lift) + Vector3.UP * away * sin(lift)
	eye.y = maxf(eye.y, floor_y + 1.7)
	root.set_meta("camera_at", eye)
	root.set_meta("look_at", centre)


static func _shape(shape: String, size: Vector3) -> Mesh:
	size = Vector3(maxf(size.x, 0.02), maxf(size.y, 0.02), maxf(size.z, 0.02))
	match shape:
		"sphere":
			var m := SphereMesh.new()
			m.radius = maxf(size.x, size.z) * 0.5
			m.height = size.y
			return m
		"cylinder", "cone":
			var m := CylinderMesh.new()
			m.bottom_radius = maxf(size.x, size.z) * 0.5
			m.top_radius = 0.0 if shape == "cone" else m.bottom_radius
			m.height = size.y
			return m
		"torus":
			var m := TorusMesh.new()
			m.outer_radius = maxf(size.x, size.z) * 0.5
			m.inner_radius = maxf(0.0, m.outer_radius - size.y)
			return m
		"capsule":
			var m := CapsuleMesh.new()
			m.radius = maxf(size.x, size.z) * 0.5
			m.height = maxf(size.y, m.radius * 2.0)
			return m
	var box := BoxMesh.new()
	box.size = size
	return box


## The mesh in a made shape's file, or null if there's no file or it can't be read (SceneMadeMesh:
## with its lower-detail copies, and a light one for scattering).
static func _made_mesh(path: String) -> Mesh:
	return SceneMadeMesh.mesh(path)


static func _paint(colour: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.85
	return mat


static func _nearest(v: Vector3, points: Array) -> int:
	return SceneLand.nearest(v, points)


static func _dict(x: Variant) -> Dictionary:
	return x if x is Dictionary else {}


static func _list(x: Variant) -> Array:
	return x if x is Array else []


static func _dicts(x: Variant) -> Array:
	return _list(x).filter(func(d): return d is Dictionary)


static func _num(x: Variant) -> float:
	return float(x) if (x is float or x is int) else 0.0


static func _vec(x: Variant, otherwise: Vector3) -> Vector3:
	if x is Array and x.size() >= 3:
		return Vector3(_num(x[0]), _num(x[1]), _num(x[2]))
	return otherwise


## A colour as the answer wrote it (#rrggbb, or a name Godot knows); `otherwise` if neither.
static func _colour(x: Variant, otherwise: Color) -> Color:
	var s := str(x).strip_edges()
	if s == "":
		return otherwise
	return Color.from_string(s, otherwise)
