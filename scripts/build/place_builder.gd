extends RefCounted
# gdlint: disable=max-line-length
## Builds a place from its plan (layout.gd): the ground with its hills and river channel, the road,
## the water, and every placement made by builder.gd, turned and set at its height. Lanterns are
## lit (in the "lamps" group, so the time of day turns them up and down) and chimneys smoke. The
## caller paints it (painterly.gd) and puts a camera where the plan says.

const Builder = preload("res://scripts/build/builder.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const Terrain = preload("res://scripts/layout/terrain.gd")
const Footprint = preload("res://scripts/layout/footprint.gd")
const Layout = preload("res://scripts/layout/layout.gd")
const Painterly = preload("res://scripts/look/painterly.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const MadeShapes = preload("res://scripts/mesh/made_shapes.gd")
const WATER_SHADER := preload("res://shaders/water.gdshader")

## The ground mesh's grid, in metres.
const CELL := 2.0
const GRASS := {"forest_clearing": Color(0.3, 0.4, 0.2), "river_crossing": Color(0.36, 0.45, 0.24)}
const GRASS_DEFAULT := Color(0.38, 0.46, 0.23)
## Words that make a ground feature water: "black_water" or a "pond" laid out as a yard is built
## as water (M11's stilt village had a brown yard for its swamp's water).
const WATER_WORDS := ["water", "pond", "pool", "lake", "mere", "tarn", "loch", "lagoon", "marsh", "swamp", "bog", "fen", "puddle", "mire"]
const MUD := Color(0.4, 0.35, 0.26)
const DIRT := Color(0.47, 0.39, 0.28)

## How much of each kind of painted ground (painterly_ground.gdshader: moor, fields, woods, sand) a
## place type's ground is; the rest is grass.
const GROUND_KINDS := {"forest_clearing": Color(0, 0, 0.45, 0)}

static var _ground_material: StandardMaterial3D
static var _painted_ground: ShaderMaterial
static var _painted_road: ShaderMaterial


## Lays out a spec's place, builds it and paints it, and logs the plan: {"plan", "node"}.
static func lay_out_and_build(place: Dictionary, catalogue: Dictionary, world_seed: int) -> Dictionary:
	var started := Time.get_ticks_msec()
	var plan := Layout.plan(place, catalogue, world_seed)
	var laid_out := Time.get_ticks_msec()
	var node := build(plan, catalogue)
	Painterly.paint(node)
	RunLog.write("place", {
		"type": plan["type"], "seed": world_seed, "placements": plan["placements"].size(), "problems": plan["problems"],
		"layout_ms": laid_out - started, "build_ms": Time.get_ticks_msec() - laid_out, "plan": plan,
	})
	return {"plan": plan, "node": node}


## The whole place. beyond: level grass round the patch out to the horizon (left out on a
## journey, where the road's own ground carries on round it).
static func build(plan: Dictionary, catalogue: Dictionary, beyond := true) -> Node3D:
	var place := build_ground(plan, beyond)
	for placement in plan["placements"]:
		place.add_child(build_placement(placement, plan, catalogue), true)
	return place


## The place's node with its ground, road and water, but nothing standing on it yet.
static func build_ground(plan: Dictionary, beyond := true) -> Node3D:
	var place := Node3D.new()
	place.name = "Place"
	var terrain: Dictionary = plan["terrain"]
	place.add_child(_ground(terrain))
	if beyond:
		place.add_child(_beyond(terrain))
	place.add_child(_road(terrain))
	if not terrain["river"].is_empty():
		place.add_child(_water(terrain))
	return place


## One placement, built and set where the plan says (named for its id): lanterns lit, chimneys smoking.
static func build_placement(placement: Dictionary, plan: Dictionary, catalogue: Dictionary) -> Node3D:
	var entry := Catalogue.find(catalogue, str(placement["asset"]))
	var node: Node3D
	var feature: bool = placement.get("from", "") == "feature"
	var made := MadeShapes.for_id(str(placement["id"])) if feature else ""
	var design := MadeShapes.design_for(str(placement["id"])) if feature else {}
	if placement.get("mount", "") == "post":
		node = _lantern_post()
	elif feature and str(entry.get("kind", "")) == "ground" and named_water(str(placement["id"])):
		node = _pond(Footprint.of(entry, int(placement["variant"])))
	elif not design.is_empty():
		node = MadeShapes.build_design(design, MadeShapes.foot_for(design, Footprint.of(entry, int(placement["variant"]))))
		RunLog.write("design_used", {"id": placement["id"], "instead_of": placement["asset"]})
	elif made != "":
		node = MadeShapes.build(made, Footprint.of(entry, int(placement["variant"])))
		RunLog.write("shape_used", {"id": placement["id"], "instead_of": placement["asset"]})
	else:
		node = Builder.make(entry, int(plan["seed"]), int(placement["variant"]))
	node.position = Vector3(placement["at"][0], placement["at"][1], placement["at"][2])
	node.rotation_degrees.y = float(placement["turn"])
	node.name = str(placement["id"])
	if placement["asset"] == "lantern":
		var high := 2.2 if placement.get("mount", "") == "post" else 0.0
		node.add_child(lamp(Vector3(0, high, 0.4), Color(1.0, 0.7, 0.4), 2.0, 6.0))
	if placement.get("chimney", false):
		_smoke(node)
	return node


## A light that the time of day turns up and down.
static func lamp(at: Vector3, colour: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = colour
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	light.set_meta("energy", energy)
	light.add_to_group("lamps", true)
	return light


## The ground: a grid following the terrain's heights, grass with a little variety, muddy banks.
static func _ground(terrain: Dictionary) -> MeshInstance3D:
	var grass: Color = GRASS.get(terrain["type"], GRASS_DEFAULT)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var kinds: Color = GROUND_KINDS.get(terrain["type"], Color(0, 0, 0, 0))
	var cells := int(Terrain.HALF * 2.0 / CELL)
	var heights := []
	var colours := []
	for j in cells + 1:
		for i in cells + 1:
			var p := Vector2(-Terrain.HALF + i * CELL, -Terrain.HALF + j * CELL)
			heights.append(Terrain.height(terrain, p))
			var colour := grass.lerp(grass.darkened(0.25), Terrain.noise(p * 0.12))
			var river := Terrain.river_distance(terrain, p)
			if river != INF:
				colour = colour.lerp(MUD, 1.0 - smoothstep(float(terrain["river"]["water"]), float(terrain["river"]["bank"]) + 1.0, river))
			colours.append(colour.srgb_to_linear())
	for j in cells:
		for i in cells:
			var corners := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			for k in [0, 1, 2, 0, 2, 3]:
				var ci: int = corners[k][0]
				var cj: int = corners[k][1]
				var n := cj * (cells + 1) + ci
				tool.set_color(colours[n])
				tool.set_custom(0, kinds)
				tool.add_vertex(Vector3(-Terrain.HALF + ci * CELL, heights[n], -Terrain.HALF + cj * CELL))
	tool.index()
	tool.generate_normals()
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = tool.commit()
	ground.material_override = ground_material()
	return ground


## Level grass beyond the patch, out to the horizon (a frame round it, so the river channel shows).
static func _beyond(terrain: Dictionary) -> MeshInstance3D:
	var grass: Color = GRASS.get(terrain["type"], GRASS_DEFAULT)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_color(grass.darkened(0.1).srgb_to_linear())
	var h := Terrain.HALF
	var far := 600.0
	for quad in [[-far, -far, far, -h], [-far, h, far, far], [-far, -h, -h, h], [h, -h, far, h]]:
		var a := Vector3(quad[0], 0, quad[1])
		var b := Vector3(quad[2], 0, quad[1])
		var c := Vector3(quad[2], 0, quad[3])
		var d := Vector3(quad[0], 0, quad[3])
		for v in [a, b, c, a, c, d]:
			tool.add_vertex(v)
	var beyond := MeshInstance3D.new()
	beyond.name = "Beyond"
	beyond.mesh = tool.commit()
	beyond.material_override = vertex_coloured()
	return beyond


## The road: a strip along its line, a little above the ground, broken where a bridge carries it.
static func _road(terrain: Dictionary) -> MeshInstance3D:
	var points := _resample(terrain["road"]["points"], 1.0)
	var half := float(terrain["road"]["width"]) / 2.0 * 1.2  # its painted edges are ragged (painterly_road.gdshader)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	var gap := float(terrain["river"].get("water", 0.0)) + 0.8
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		if Terrain.river_distance(terrain, (a + b) / 2.0) < gap:
			continue
		var na := _normal_at(points, i) * half
		var nb := _normal_at(points, i + 1) * half
		var corners := [a + na, b + nb, b - nb, a - na]
		var shades := [0.0, 0.0, 0.0, 0.0]
		for k in 4:
			shades[k] = Terrain.noise((corners[k] as Vector2) * 0.4) * 0.25
		var sides := [1.0, 1.0, -1.0, -1.0]
		for k in [0, 1, 2, 0, 2, 3]:
			var p: Vector2 = corners[k]
			tool.set_color(DIRT.darkened(shades[k]).srgb_to_linear())
			tool.set_uv(Vector2(sides[k], i))
			tool.add_vertex(Vector3(p.x, Terrain.height(terrain, p) + 0.05, p.y))
	var road := MeshInstance3D.new()
	road.name = "Road"
	road.mesh = tool.commit()
	road.material_override = road_material()
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return road


## The river's water: a flat strip at the water's level, wider than the water (the banks hide the edges).
static func _water(terrain: Dictionary) -> MeshInstance3D:
	var river: Dictionary = terrain["river"]
	var points := _resample(river["points"], 2.0)
	var half := float(river["bank"])
	var level := float(river["level"])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var na := _normal_at(points, i) * half
		var nb := _normal_at(points, i + 1) * half
		var corners := [a + na, b + nb, b - nb, a - na]
		for k in [0, 1, 2, 0, 2, 3]:
			var p: Vector2 = corners[k]
			tool.add_vertex(Vector3(p.x, level, p.y))
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = tool.commit()
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	water.material_override = material
	return water


## Whether an id names water (WATER_WORDS, by its words: "black_water", "duck_pond_2").
static func named_water(id: String) -> bool:
	return Array(id.to_lower().split("_", false)).any(func(w): return WATER_WORDS.has(w) or WATER_WORDS.has(w.trim_suffix("s")))


## Still water over a ground footprint: an oval its size, the river's water, just above the ground.
static func _pond(foot: Dictionary) -> Node3D:
	var size: Array = foot.get("size", [6.0, 6.0])
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 0.04
	disc.radial_segments = 32
	var water := MeshInstance3D.new()
	water.name = "Pond"
	water.mesh = disc
	water.scale = Vector3(float(size[0]), 1.0, float(size[1]))
	water.position = Vector3(0, 0.06, 0)
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	water.material_override = material
	var node := Node3D.new()
	node.add_child(water)
	return node


## A lantern on a post, for lanterns that aren't on a wall.
static func _lantern_post() -> Node3D:
	var post := Node3D.new()
	var wood := Builder.piece("village/Corner_Exterior_Wood")
	wood.scale = Vector3(0.6, 0.75, 0.6)
	post.add_child(wood)
	var lantern := Builder.piece("props/Lantern_Wall")
	lantern.position = Vector3(0, 2.2, 0.1)
	post.add_child(lantern)
	return post


## Smoke rising from a house's chimney, drifting a little.
static func _smoke(house: Node3D) -> void:
	var chimneys := house.find_children("Prop_Chimney*", "", false, false)
	if chimneys.is_empty():
		return
	var chimney := chimneys[0] as Node3D
	var box := Footprint.bounds(chimney)
	var smoke := GPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.position = chimney.position + Vector3(box.get_center().x, box.end.y + 0.2, box.get_center().z)
	smoke.amount = 28
	smoke.lifetime = 7.0
	smoke.preprocess = 7.0
	smoke.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 14, 12))
	var rise := ParticleProcessMaterial.new()
	rise.direction = Vector3(0, 1, 0)
	rise.spread = 12.0
	rise.initial_velocity_min = 0.5
	rise.initial_velocity_max = 0.8
	rise.gravity = Vector3(0.25, 0.08, 0.1)
	rise.scale_min = 0.6
	rise.scale_max = 0.9
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 2.2))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	rise.scale_curve = grow_texture
	var fade := Gradient.new()
	fade.set_color(0, Color(0.85, 0.85, 0.88, 0.55))
	fade.set_color(1, Color(0.85, 0.85, 0.88, 0.0))
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	rise.color_ramp = fade_texture
	smoke.process_material = rise
	var puff := QuadMesh.new()
	puff.size = Vector2(1.0, 1.0)
	var look := StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var edge := Gradient.new()
	edge.set_color(0, Color(1, 1, 1, 1))
	edge.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = edge
	look.albedo_texture = soft
	puff.material = look
	smoke.draw_pass_1 = puff
	house.add_child(smoke)


## The ground's own material, painted with patterns by its kinds of ground (painterly_ground.gdshader):
## one, shared.
static func ground_material() -> ShaderMaterial:
	if _painted_ground == null:
		_painted_ground = ShaderMaterial.new()
		_painted_ground.shader = preload("res://shaders/painterly_ground.gdshader")
		_painted_ground.resource_name = "Ground (painted)"
	return _painted_ground


## Roads' and lanes' own material: ruts, a grassy middle, gravel, ragged edges
## (painterly_road.gdshader). One, shared.
static func road_material() -> ShaderMaterial:
	if _painted_road == null:
		_painted_road = ShaderMaterial.new()
		_painted_road.shader = preload("res://shaders/painterly_road.gdshader")
		_painted_road.resource_name = "Road (painted)"
	return _painted_road


## The material for anything else coloured by its vertices: one, shared (so it's painted once).
static func vertex_coloured() -> StandardMaterial3D:
	if _ground_material == null:
		_ground_material = StandardMaterial3D.new()
		_ground_material.vertex_color_use_as_albedo = true
		_ground_material.resource_name = "Ground"
	return _ground_material


## A polyline ([[x, z], ...]) as Vector2s about every `step` metres.
static func _resample(points: Array, step: float) -> Array:
	var out := []
	for i in points.size() - 1:
		var a := Vector2(points[i][0], points[i][1])
		var b := Vector2(points[i + 1][0], points[i + 1][1])
		var pieces := maxi(1, ceili(a.distance_to(b) / step))
		for k in pieces:
			out.append(a.lerp(b, k / float(pieces)))
	out.append(Vector2(points[-1][0], points[-1][1]))
	return out


static func _normal_at(points: Array, i: int) -> Vector2:
	var a: Vector2 = points[maxi(i - 1, 0)]
	var b: Vector2 = points[mini(i + 1, points.size() - 1)]
	return (b - a).normalized().orthogonal()
