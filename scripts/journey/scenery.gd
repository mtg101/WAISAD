extends RefCounted
# gdlint: disable=max-line-length
## What stands along a piece of road (route.gd), and the piece's ground, road and water. plan()
## gives the things as data (what, where, which way), by the piece's scenery: woods, meadow,
## fields, hills, moor, river_bank, village_edge. The spec's "passing" things stand by the road
## halfway along, facing it, and a bridge carries the road over a stream. A bend that hides what's
## after it ("conceals") has woods thick on its inside. build_ground() and build_item() make the
## nodes, a little at a time (journey.gd spreads them over frames).

const Route = preload("res://scripts/journey/route.gd")
const Builder = preload("res://scripts/build/builder.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const Footprint = preload("res://scripts/layout/footprint.gd")
const PlaceBuilder = preload("res://scripts/build/place_builder.gd")
const SeededRng = preload("res://scripts/util/seeded_rng.gd")
const Terrain = preload("res://scripts/layout/terrain.gd")
const WATER_SHADER := preload("res://shaders/water.gdshader")

const OAKS := ["nature/CommonTree_1", "nature/CommonTree_2", "nature/CommonTree_3", "nature/CommonTree_4", "nature/CommonTree_5"]
const PINES := ["nature/Pine_1", "nature/Pine_2", "nature/Pine_3", "nature/Pine_4", "nature/Pine_5"]
const DEAD := ["nature/DeadTree_1", "nature/DeadTree_2", "nature/DeadTree_3", "nature/DeadTree_4", "nature/DeadTree_5"]
## (The kit's twisted trees and plain common bush have red autumn leaves, so they're left out.)
const BUSHES := ["nature/Bush_Common_Flowers", "nature/Plant_7_Big"]
const FLOWERS := ["nature/Flower_3_Group", "nature/Flower_4_Group", "nature/Flower_3_Single", "nature/Flower_4_Single"]
const GRASS := ["nature/Grass_Common_Short", "nature/Grass_Common_Tall", "nature/Grass_Wispy_Short", "nature/Grass_Wispy_Tall", "nature/Clover_1", "nature/Clover_2"]
const WISPY := ["nature/Grass_Wispy_Short", "nature/Grass_Wispy_Tall"]
const FERNS := ["nature/Fern_1", "nature/Plant_1", "nature/Plant_1_Big", "nature/Mushroom_Common"]
const ROCKS := ["nature/Rock_Medium_1", "nature/Rock_Medium_2", "nature/Rock_Medium_3"]
const REEDS := ["nature/Plant_1_Big", "nature/Grass_Wispy_Tall", "nature/Plant_7"]

## What each scenery has, per 100 m of road (both sides together): [list, count, nearest, farthest].
const KINDS := {
	"woods": [[OAKS, 70], [PINES, 60], [BUSHES, 16], [FERNS, 24], [GRASS, 12]],
	"meadow": [[OAKS, 6], [BUSHES, 8], [FLOWERS, 22], [GRASS, 34]],
	"fields": [[OAKS, 6], [FLOWERS, 8], [GRASS, 20]],
	"hills": [[OAKS, 8], [PINES, 4], [ROCKS, 8], [GRASS, 22]],
	"moor": [[ROCKS, 14], [DEAD, 4], [WISPY, 30], [BUSHES, 3]],
	"river_bank": [[OAKS, 10], [BUSHES, 6], [GRASS, 20], [FLOWERS, 6]],
	"village_edge": [[OAKS, 8], [BUSHES, 8], [FLOWERS, 12], [GRASS, 16]],
}
## How far from the road's edge each kind of thing keeps (big things further).
const CLEAR := {"tree": 3.5, "bush": 1.2, "rock": 1.2, "small": 0.3}
## The ground's colour by scenery.
const GROUND := {
	"woods": Color(0.27, 0.36, 0.18), "meadow": Color(0.38, 0.47, 0.22), "fields": Color(0.5, 0.5, 0.25),
	"hills": Color(0.36, 0.45, 0.22), "moor": Color(0.42, 0.4, 0.28), "river_bank": Color(0.35, 0.45, 0.23), "village_edge": Color(0.38, 0.46, 0.23),
}
const CELL := 4.0


## Everything that stands along a piece: [{"model" or "asset", "variant", "at": [x, y, z], "turn", "s", "lat", "kind"}].
static func plan(piece: Dictionary, catalogue: Dictionary) -> Array:
	var rng := SeededRng.make(int(piece["seed"]), "scenery/%d" % int(piece["index"]))
	var out := []
	# What's been placed, for keeping clear: the big things, and trees by 8 m cell.
	var near := {"big": [], "trees": {}}
	var length := float(piece["length"])
	var road_half := Route.ROAD_WIDTH / 2.0
	var share := 1.0 / maxf(piece["scenery"].size(), 1.0)
	# Bridges first, then what's passed, so the scenery keeps clear of them.
	if float(piece["stream"]) >= 0.0:
		var bridge := "bridge_stone"
		for asset in piece["passing"]:
			if str(asset).begins_with("bridge_"):
				bridge = str(asset)
		var here := Route.along(piece, float(piece["stream"]))
		var h := deg_to_rad(float(here["heading"]))
		var deck: float = {"bridge_wooden": 1.25, "bridge_stone": 1.65}.get(bridge, 1.65)
		_add(out, near, _thing({"asset": bridge, "variant": 0}, piece, float(piece["stream"]), 0.0, rad_to_deg(atan2(cos(h), sin(h))), "bridge", float(here["y"]) - deck + 0.05))
	var passing: Array = piece["passing"].filter(func(a): return not str(a).begins_with("bridge_"))
	for k in passing.size():
		var entry := Catalogue.find(catalogue, str(passing[k]))
		if entry.is_empty():
			continue
		var variant := rng.randi_range(0, Builder.variants(entry) - 1)
		var size: Array = Footprint.of(entry, variant)["size"]
		var side := 1.0 if k % 2 == 0 else -1.0
		var s := length * (k + 1) / (passing.size() + 1.0)
		var lat := side * (road_half + 2.0 + float(size[1]) / 2.0)
		_add(out, near, _thing({"asset": entry["id"], "variant": variant}, piece, s, lat, _facing_road(piece, s, side), "passing"))
	# A village's edge: a cottage or two facing the road.
	if piece["scenery"].has("village_edge"):
		var cottage := Catalogue.find(catalogue, "building_cottage")
		for k in rng.randi_range(1, 2):
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var s := rng.randf_range(20.0, length - 20.0)
			var variant := rng.randi_range(0, Builder.variants(cottage) - 1)
			var depth := float(Footprint.of(cottage, variant)["size"][1])
			var spot := _thing({"asset": "building_cottage", "variant": variant}, piece, s, side * (road_half + 4.0 + depth / 2.0), _facing_road(piece, s, side), "building")
			if _clear(near, spot, 0.0):
				_add(out, near, spot)
	# Fields have hedges along the road.
	if piece["scenery"].has("fields"):
		for side in [-1.0, 1.0]:
			var s := 2.0
			while s < length - 2.0:
				if _open(piece, s, 9.5 * side, "bush"):
					_add(out, near, _thing({"model": BUSHES[0]}, piece, s, side * rng.randf_range(9.0, 10.0), rng.randf_range(0.0, 360.0), "bush"))
				s += rng.randf_range(3.5, 5.0)
	# The scenery itself, scattered either side.
	for scenery in piece["scenery"]:
		for kind in KINDS.get(scenery, KINDS["meadow"]):
			var models: Array = kind[0]
			var count := int(round(float(kind[1]) * length / 100.0 * share))
			for k in count:
				_scatter(out, near, piece, models, rng, 0.0)
	# A bend that hides what's after it: woods thick on its inside, right up to the road.
	if piece["conceals"] and piece["feature"] == "bend":
		var inside := signf(float(piece["turn"]))
		for k in int(length * 0.5):
			_scatter(out, near, piece, OAKS if rng.randf() < 0.5 else PINES, rng, inside)
	return out


## The ground under a piece (grass coloured by its scenery, following its heights), its road,
## and its water: a stream under the bridge, a river alongside.
static func build_ground(piece: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Piece%d" % int(piece["index"])
	var colour: Color = GROUND.get(piece["scenery"][0], GROUND["meadow"])
	var length := float(piece["length"])
	var rows := int(ceil(length / CELL))
	var cols := int(Route.SIDE * 2.0 / CELL)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid := []
	for j in rows + 1:
		var s := minf(j * CELL, length)
		for i in cols + 1:
			var lat := -Route.SIDE + i * CELL
			var p := Route.spot(piece, s, lat)
			var h := Route.height(piece, s, lat)
			var c := colour.lerp(colour.darkened(0.22), Terrain.noise(p * 0.12))
			if h < -0.2:
				c = c.lerp(PlaceBuilder.MUD, clampf(-h / 0.8, 0.0, 1.0))
			grid.append([Vector3(p.x, h, p.y), c.srgb_to_linear()])
	for j in rows:
		for i in cols:
			var corners := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			for k in [0, 2, 1, 0, 3, 2]:
				var cell: Array = grid[corners[k][1] * (cols + 1) + corners[k][0]]
				tool.set_color(cell[1])
				tool.add_vertex(cell[0])
	tool.index()
	tool.generate_normals()
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = tool.commit()
	ground.material_override = PlaceBuilder.vertex_coloured()
	root.add_child(ground)
	root.add_child(_road(piece))
	if float(piece["cross"]) >= 0.0:
		root.add_child(_crossing_road(piece))
	if float(piece["stream"]) >= 0.0:
		root.add_child(_stream(piece))
	if not piece["river"].is_empty():
		root.add_child(_river(piece))
	return root


## One thing from plan(), built and set in place.
static func build_item(item: Dictionary, catalogue: Dictionary, world_seed: int) -> Node3D:
	var node: Node3D
	if item.has("asset"):
		node = Builder.make(Catalogue.find(catalogue, str(item["asset"])), world_seed, int(item["variant"]))
	else:
		node = Builder.piece(str(item["model"]))
	node.position = Vector3(item["at"][0], item["at"][1], item["at"][2])
	node.rotation_degrees.y = float(item["turn"])
	if item.has("scale"):
		node.scale = Vector3.ONE * float(item["scale"])
	return node


static func _scatter(out: Array, near: Dictionary, piece: Dictionary, models: Array, rng: RandomNumberGenerator, only_side: float) -> void:
	var model := str(models[rng.randi_range(0, models.size() - 1)])
	var kind := _kind_of(model)
	for attempt in 6:
		var s := rng.randf_range(0.0, float(piece["length"]))
		var side := only_side if only_side != 0.0 else (1.0 if rng.randf() < 0.5 else -1.0)
		var far := 40.0 if only_side != 0.0 else Route.SIDE - 4.0
		if kind == "tree" and piece["scenery"].has("woods") and rng.randf() < 0.6:
			far = 28.0
		var lat := side * rng.randf_range(Route.ROAD_WIDTH / 2.0 + CLEAR[kind], far)
		if kind != "tree" and kind != "rock":
			lat = side * rng.randf_range(Route.ROAD_WIDTH / 2.0 + CLEAR[kind], 30.0)
		if not _open(piece, s, lat, kind):
			continue
		var item := _thing({"model": model}, piece, s, lat, snappedf(rng.randf_range(0.0, 360.0), 5.0), kind)
		if kind == "tree":
			item["scale"] = snappedf(rng.randf_range(0.85, 1.25), 0.05)
		if not _clear(near, item, 4.0 if kind == "tree" else 0.0):
			continue
		_add(out, near, item)
		return


## Whether (s, lat) is free ground: off the road, out of the water, clear of a crossing road.
static func _open(piece: Dictionary, s: float, lat: float, kind: String) -> bool:
	if absf(lat) < Route.ROAD_WIDTH / 2.0 + CLEAR.get(kind, 0.5):
		return false
	if float(piece["stream"]) >= 0.0 and absf(s - float(piece["stream"])) < Route.STREAM["bank"] + (1.0 if kind == "rock" else 2.5):
		return false
	if float(piece["cross"]) >= 0.0 and absf(s - float(piece["cross"])) < 3.5 + CLEAR.get(kind, 0.5):
		return false
	var river: Dictionary = piece["river"]
	if not river.is_empty() and Route.river_flow(piece, s) > 0.05 and signf(lat) == float(river["side"]):
		if absf(absf(lat) - float(river["middle"])) < float(river["bank"]) + (0.5 if kind == "rock" else 1.5):
			return false
	return true


## Whether an item keeps clear of the buildings, bridges and passed things already placed, and
## (trees) of other trees by `gap`.
static func _clear(near: Dictionary, item: Dictionary, gap: float) -> bool:
	var at := Vector2(item["at"][0], item["at"][2])
	for there in near["big"]:
		if at.distance_to(there) < 8.0:
			return false
	if gap > 0.0:
		var cell := (at / 8.0).floor()
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for there in near["trees"].get(cell + Vector2(dx, dz), []):
					if at.distance_to(there) < gap:
						return false
	return true


static func _add(out: Array, near: Dictionary, item: Dictionary) -> void:
	out.append(item)
	var at := Vector2(item["at"][0], item["at"][2])
	if ["building", "bridge", "passing"].has(item["kind"]):
		near["big"].append(at)
	elif item["kind"] == "tree":
		var cell := (at / 8.0).floor()
		if not near["trees"].has(cell):
			near["trees"][cell] = []
		near["trees"][cell].append(at)


static func _thing(what: Dictionary, piece: Dictionary, s: float, lat: float, turn: float, kind: String, y := INF) -> Dictionary:
	var p := Route.spot(piece, s, lat)
	var out := what.duplicate()
	out["at"] = [snappedf(p.x, 0.01), snappedf(Route.height(piece, s, lat) if y == INF else y, 0.01), snappedf(p.y, 0.01)]
	out["turn"] = snappedf(turn, 0.01)
	out["s"] = snappedf(s, 0.01)
	out["lat"] = snappedf(lat, 0.01)
	out["kind"] = kind
	return out


## The turn that faces a thing on `side` of the road towards it (things face their +z).
static func _facing_road(piece: Dictionary, s: float, side: float) -> float:
	var h := deg_to_rad(float(Route.along(piece, s)["heading"]))
	return rad_to_deg(atan2(side * sin(h), -side * cos(h)))


static func _kind_of(model: String) -> String:
	if OAKS.has(model) or PINES.has(model) or DEAD.has(model):
		return "tree"
	if ROCKS.has(model):
		return "rock"
	if BUSHES.has(model):
		return "bush"
	return "small"


## The road: a dirt strip along the piece, a little above the ground, broken over a stream.
static func _road(piece: Dictionary) -> MeshInstance3D:
	var half := Route.ROAD_WIDTH / 2.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	var stream := float(piece["stream"])
	var s := 0.0
	var length := float(piece["length"])
	while s < length - 0.01:
		var next := minf(s + 1.0, length)
		if stream >= 0.0 and absf((s + next) / 2.0 - stream) < Route.STREAM["water"] + 1.0:
			s = next
			continue
		var corners := [[s, -half], [next, -half], [next, half], [s, half]]
		for k in [0, 1, 2, 0, 2, 3]:
			var c: Array = corners[k]
			var p := Route.spot(piece, c[0], c[1])
			tool.set_color(PlaceBuilder.DIRT.darkened(Terrain.noise(p * 0.4) * 0.25).srgb_to_linear())
			tool.add_vertex(Vector3(p.x, Route.height(piece, c[0], c[1]) + 0.05, p.y))
		s = next
	var road := MeshInstance3D.new()
	road.name = "Road"
	road.mesh = tool.commit()
	road.material_override = PlaceBuilder.vertex_coloured()
	return road


## A lane crossing the road at a crossroads, out to the ground's edges.
static func _crossing_road(piece: Dictionary) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	var at := float(piece["cross"])
	var lat := -Route.SIDE
	while lat < Route.SIDE - 0.01:
		var corners := [[at - 1.6, lat], [at - 1.6, lat + 2.0], [at + 1.6, lat + 2.0], [at + 1.6, lat]]
		for k in [0, 2, 1, 0, 3, 2]:
			var c: Array = corners[k]
			var p := Route.spot(piece, c[0], c[1])
			tool.set_color(PlaceBuilder.DIRT.darkened(0.1 + Terrain.noise(p * 0.4) * 0.2).srgb_to_linear())
			tool.add_vertex(Vector3(p.x, Route.height(piece, c[0], c[1]) + 0.04, p.y))
		lat += 2.0
	var lane := MeshInstance3D.new()
	lane.name = "Crossing"
	lane.mesh = tool.commit()
	lane.material_override = PlaceBuilder.vertex_coloured()
	return lane


## A stream across the road, under the bridge.
static func _stream(piece: Dictionary) -> MeshInstance3D:
	var at := float(piece["stream"])
	var w := Route.STREAM["bank"]
	return _water_strip([Route.spot(piece, at - w, -Route.SIDE), Route.spot(piece, at + w, -Route.SIDE), Route.spot(piece, at + w, Route.SIDE), Route.spot(piece, at - w, Route.SIDE)], "Stream")


## The river beside the road, along the whole piece (the ground hides it where it comes in or runs out).
static func _river(piece: Dictionary) -> MeshInstance3D:
	var river: Dictionary = piece["river"]
	var side := float(river["side"])
	var near := side * (float(river["middle"]) - float(river["bank"]))
	var far := side * (float(river["middle"]) + float(river["bank"]))
	var quads := []
	var s := 0.0
	var length := float(piece["length"])
	while s < length - 0.01:
		var next := minf(s + 4.0, length)
		if Route.river_flow(piece, s) > 0.0 or Route.river_flow(piece, next) > 0.0:
			quads.append([Route.spot(piece, s, near), Route.spot(piece, next, near), Route.spot(piece, next, far), Route.spot(piece, s, far)])
		s = next
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for quad in quads:
		_quad(tool, quad, side < 0.0)
	return _water_mesh(tool, "River")


static func _water_strip(corners: Array, label: String) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	_quad(tool, corners, false)
	return _water_mesh(tool, label)


## Two triangles facing up. Corners going along s then out along lat face up as they are (the
## same turn as the place builder's grid); `flip` for the other way round.
static func _quad(tool: SurfaceTool, corners: Array, flip: bool) -> void:
	for k in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
		var p: Vector2 = corners[k]
		tool.add_vertex(Vector3(p.x, Route.WATER_LEVEL, p.y))


static func _water_mesh(tool: SurfaceTool, label: String) -> MeshInstance3D:
	var water := MeshInstance3D.new()
	water.name = label
	water.mesh = tool.commit()
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	water.material_override = material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return water
