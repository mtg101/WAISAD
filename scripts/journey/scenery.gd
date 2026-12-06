extends RefCounted
# gdlint: disable=max-line-length
## What stands along a piece of the way (route.gd), and the piece's ground, way and water. plan()
## gives the things as data (what, where, which way), by the piece's scenery: woods, meadow,
## fields, hills, moor, river_bank, village_edge. The spec's "passing" things stand beside the way
## halfway along, facing it (at sea, each on an islet of its own), and a bridge carries the road
## over a stream (or the river under a road). A bend that hides what's after it ("conceals") has
## woods thick on its inside. Jetties stand where land meets water; platforms where the railway
## starts or ends. build_ground() and build_item() make the nodes, a little at a time (journey.gd
## spreads them over frames).

const Route = preload("res://scripts/journey/route.gd")
const MadeShapes = preload("res://scripts/mesh/made_shapes.gd")
const Moving = preload("res://scripts/journey/moving.gd")
const Builder = preload("res://scripts/build/builder.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const Footprint = preload("res://scripts/layout/footprint.gd")
const GroundCover = preload("res://scripts/journey/ground_cover.gd")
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

## What each scenery has, per 100 m of the way (both sides together): [list, count].
const KINDS := {
	"woods": [[OAKS, 70], [PINES, 60], [BUSHES, 16], [FERNS, 24], [GRASS, 12]],
	"meadow": [[OAKS, 6], [BUSHES, 8], [FLOWERS, 22], [GRASS, 34]],
	"fields": [[OAKS, 6], [FLOWERS, 8], [GRASS, 20]],
	"hills": [[OAKS, 8], [PINES, 4], [ROCKS, 8], [GRASS, 22]],
	"moor": [[ROCKS, 14], [DEAD, 4], [WISPY, 30], [BUSHES, 3]],
	"river_bank": [[OAKS, 10], [BUSHES, 6], [GRASS, 20], [FLOWERS, 6]],
	"village_edge": [[OAKS, 8], [BUSHES, 8], [FLOWERS, 12], [GRASS, 16]],
}
## How many of a wood's leafy trees are dead in a mood (sky_sights.gd's MOODS): an eerie wood's
## half, a bleak one's third.
const DEAD_IN := {"eerie": 0.5, "bleak": 0.35}
## An island at sea: per island, whatever its size.
const ISLAND := [[PINES, 5], [OAKS, 3], [ROCKS, 5], [BUSHES, 3], [GRASS, 8]]
## How far from the way's edge each kind of thing keeps (big things further).
const CLEAR := {"tree": 3.5, "bush": 1.2, "rock": 1.2, "small": 0.3}
## The ground's colour by scenery.
const GROUND := {
	"woods": Color(0.27, 0.36, 0.18), "meadow": Color(0.38, 0.47, 0.22), "fields": Color(0.5, 0.5, 0.25),
	"hills": Color(0.36, 0.45, 0.22), "moor": Color(0.42, 0.4, 0.28), "river_bank": Color(0.35, 0.45, 0.23), "village_edge": Color(0.38, 0.46, 0.23),
}
## How much of each kind of painted ground a scenery is (painterly_ground.gdshader's CUSTOM0: moor,
## fields, woods, sand); anything not listed is grass.
const GROUND_KINDS := {"moor": Color(1, 0, 0, 0), "fields": Color(0, 1, 0, 0), "woods": Color(0, 0, 1, 0)}
const SAND := Color(0.62, 0.56, 0.4)
const STONE := Color(0.5, 0.47, 0.42)
const BALLAST := Color(0.4, 0.37, 0.34)
const SLEEPER := Color(0.3, 0.22, 0.15)
const RAIL := Color(0.45, 0.45, 0.48)
const CELL := 4.0
## Roads and lanes are drawn this much wider than they are: their painted edges are ragged, and give
## out into the grass about where the way's edge is (painterly_road.gdshader).
const ROAD_RAGGED := 1.2
## Half a lane's width (a crossing's, or a way not taken).
const LANE := 1.6
## The track's rails, either side of the middle.
const GAUGE := 0.72


## Everything that stands along a piece: [{"model" or "asset", "variant", "at": [x, y, z], "turn", "s", "lat", "kind"}].
static func plan(piece: Dictionary, catalogue: Dictionary) -> Array:
	var rng := SeededRng.make(int(piece["seed"]), "scenery/%d" % int(piece["index"]))
	var out := []
	# What's been placed, for keeping clear: the big things, and trees by 8 m cell.
	var near := {"big": [], "trees": {}}
	var length := float(piece["length"])
	var way := str(piece.get("mode", "road"))
	var half: float = Route.HALF[way]
	var share := 1.0 / maxf(piece["scenery"].size(), 1.0)
	# Bridges and jetties first, then what's passed, so the scenery keeps clear of them.
	if float(piece["stream"]) >= 0.0:
		var bridge := "bridge_stone"
		for asset in piece["passing"]:
			if str(asset).begins_with("bridge_"):
				bridge = str(asset)
		var here := Route.along(piece, float(piece["stream"]))
		var h := deg_to_rad(float(here["heading"]))
		var deck: float = {"bridge_wooden": 1.25, "bridge_stone": 1.65}.get(bridge, 1.65)
		if way == "river":
			# Across the river, high enough to pass under.
			_add(out, near, _thing({"asset": bridge, "variant": 0}, piece, float(piece["stream"]), 0.0, rad_to_deg(atan2(-sin(h), cos(h))), "bridge", float(here["y"]) + Route.BRIDGE_DECK - deck + 0.05))
		else:
			_add(out, near, _thing({"asset": bridge, "variant": 0}, piece, float(piece["stream"]), 0.0, rad_to_deg(atan2(cos(h), sin(h))), "bridge", float(here["y"]) - deck + 0.05))
	for jetty in _jetties(piece):
		_add(out, near, _thing({"asset": "jetty", "variant": 0}, piece, jetty[0], 2.4, _along_turn(piece, jetty[0], jetty[1]), "bridge", Route.WATER_LEVEL + 0.25))
	var passing: Array = piece["passing"].filter(func(a): return not str(a).begins_with("bridge_"))
	for k in passing.size():
		var entry := Catalogue.find(catalogue, str(passing[k]))
		if entry.is_empty():
			continue
		var variant := rng.randi_range(0, Builder.variants(entry) - 1)
		var size: Array = Footprint.of(entry, variant)["size"]
		var side := 1.0 if k % 2 == 0 else -1.0
		var s := length * (k + 1) / (passing.size() + 1.0)
		var lat := side * (half + 2.0 + float(size[1]) / 2.0)
		if way == "sea":
			lat = side * 20.0
		_add(out, near, _thing({"asset": entry["id"], "variant": variant}, piece, s, lat, _facing_road(piece, s, side), "passing"))
	_made(out, near, piece, half, rng)
	if way == "sea":
		for island in piece["islands"]:
			if not island.has("passing"):
				for kind in ISLAND:
					for k in int(kind[1]):
						_on_island(out, near, piece, island, kind[0], rng)
		return out
	# A village's edge: a cottage or two facing the way.
	if piece["scenery"].has("village_edge"):
		var cottage := Catalogue.find(catalogue, "building_cottage")
		for k in rng.randi_range(1, 2):
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var s := rng.randf_range(20.0, length - 20.0)
			var variant := rng.randi_range(0, Builder.variants(cottage) - 1)
			var depth := float(Footprint.of(cottage, variant)["size"][1])
			var spot := _thing({"asset": "building_cottage", "variant": variant}, piece, s, side * (half + 4.0 + depth / 2.0), _facing_road(piece, s, side), "building")
			if _clear(near, spot, 0.0) and _open(piece, s, float(spot["lat"]), "small"):
				_add(out, near, spot)
	# Fields have hedges along the way.
	if piece["scenery"].has("fields"):
		for side in [-1.0, 1.0]:
			var s := 2.0
			while s < length - 2.0:
				if _open(piece, s, (half + 7.5) * side, "bush"):
					_add(out, near, _thing({"model": BUSHES[0]}, piece, s, side * rng.randf_range(half + 7.0, half + 8.0), rng.randf_range(0.0, 360.0), "bush"))
				s += rng.randf_range(3.5, 5.0)
	# The scenery itself, scattered either side.
	for scenery in piece["scenery"]:
		for kind in KINDS.get(scenery, KINDS["meadow"]):
			var models: Array = kind[0]
			var count := int(round(float(kind[1]) * length / 100.0 * share))
			var dead: float = DEAD_IN.get(str(piece.get("mood", "")), 0.0) if models == OAKS else 0.0
			for k in count:
				_scatter(out, near, piece, DEAD if dead > 0.0 and rng.randf() < dead else models, rng, 0.0)
	# A bend that hides what's after it: woods thick on its inside, right up to the way.
	if piece["conceals"] and piece["feature"] == "bend":
		var inside := signf(float(piece["turn"]))
		for k in int(length * 0.5):
			_scatter(out, near, piece, OAKS if rng.randf() < 0.5 else PINES, rng, inside)
	return out


## Where jetties stand, [s, which way they point (1: along the way, -1: back)]: where the way
## takes to the water, comes ashore, and at a landing.
static func _jetties(piece: Dictionary) -> Array:
	var out := []
	if piece.get("change", "") == "embark":
		out.append([Route.SHORE[0] + 1.0, 1.0])
	elif piece.get("change", "") == "ashore":
		out.append([Route.SHORE[1] - 3.0, -1.0])
	if piece["feature"] == "landing":
		out.append([float(piece["length"]) - 9.0, -1.0])
	return out


## Where platforms stand, [from s, to s]: at a change to or from the railway, and at a halt.
static func platforms(piece: Dictionary) -> Array:
	var out := []
	if piece.get("platform", false):
		out.append([Route.SHORE[1], Route.SHORE[1] + 30.0])
	if piece["feature"] == "halt":
		out.append([float(piece["length"]) - 36.0, float(piece["length"]) - 6.0])
	return out


## The ground under a piece (grass coloured by its scenery, following its heights), its way (road
## or track), and its water: a stream under the bridge, a river alongside or along, the sea; and a
## tunnel, a viaduct, platforms.
static func build_ground(piece: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Piece%d" % int(piece["index"])
	var colour: Color = GROUND.get(piece["scenery"][0], GROUND["meadow"])
	var length := float(piece["length"])
	var rows := int(ceil(length / CELL))
	var lats := _lats()
	var cols := lats.size() - 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	tool.set_custom_format(1, SurfaceTool.CUSTOM_RG_FLOAT)
	var kinds := ground_kinds(piece["scenery"])
	# How far each point is from the road's middle, and whether there's a road (the ground's verge).
	var on_road := 1.0 if str(piece.get("mode", "road")) == "road" else 0.0
	var grid := []
	var sea := Route.is_sea(piece)
	for j in rows + 1:
		var s := minf(j * CELL, length)
		var way_y := float(Route.along(piece, s)["y"])
		for lat in lats:
			var p := Route.spot(piece, s, lat)
			var h := Route.height(piece, s, lat)
			# Mud where the ground's dug down below the land around (a river's or stream's bed), not
			# just low: a dale's whole floor is below the start.
			var dug := h - (way_y - Route.level_away(piece, s, absf(lat)))
			var c := colour.lerp(colour.darkened(0.22), Terrain.noise(p * 0.12))
			var k := kinds
			if sea and h < 0.6:
				var sandy := clampf((0.6 - h) / 0.8, 0.0, 1.0)
				c = c.lerp(SAND, sandy)
				k = k.lerp(Color(0, 0, 0, 1), sandy)
			if dug < -0.2:
				c = c.lerp(PlaceBuilder.MUD, clampf(-dug / 0.8, 0.0, 1.0))
			grid.append([Vector3(p.x, h, p.y), c.srgb_to_linear(), k, Color(absf(lat), on_road, 0, 0)])
	for j in rows:
		for i in cols:
			var corners := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			for k in [0, 2, 1, 0, 3, 2]:
				var cell: Array = grid[corners[k][1] * (cols + 1) + corners[k][0]]
				tool.set_color(cell[1])
				tool.set_custom(0, cell[2])
				tool.set_custom(1, cell[3])
				tool.add_vertex(cell[0])
	tool.index()
	tool.generate_normals()
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = tool.commit()
	ground.material_override = PlaceBuilder.ground_material()
	root.add_child(ground)
	var way := str(piece.get("mode", "road"))
	if way == "road":
		root.add_child(_road(piece))
	elif way == "rail":
		root.add_child(_track(piece))
	if float(piece["cross"]) >= 0.0:
		root.add_child(_crossing_road(piece))
	for branch in piece.get("branches", []):
		if branch.size() > 1:
			root.add_child(_branch_road(piece, branch))
	if float(piece["stream"]) >= 0.0 and way != "river":
		root.add_child(_stream(piece))
	if not piece["river"].is_empty():
		root.add_child(_river(piece))
	if Route.water_at(piece, 0.0) > 0.0 or Route.water_at(piece, length) > 0.0 or Route.water_at(piece, length / 2.0) > 0.0:
		root.add_child(_sea(piece) if sea else _channel(piece))
	if piece["feature"] == "tunnel":
		root.add_child(_tunnel(piece))
	if piece["feature"] == "viaduct":
		root.add_child(_viaduct(piece))
	var carpet := GroundCover.build(piece, func(s: float, lat: float) -> bool: return _open(piece, s, lat, "small"))
	if carpet != null:
		root.add_child(carpet)
	var stones := _solid_tool()
	for each in platforms(piece):
		_platform(stones, piece, float(each[0]), float(each[1]))
	root.add_child(_solid_mesh(stones, "Platforms"))
	return root


## How much of each kind of painted ground (GROUND_KINDS) a piece's sceneries make, shared evenly.
static func ground_kinds(sceneries: Array) -> Color:
	var out := Color(0, 0, 0, 0)
	for each in sceneries:
		out += GROUND_KINDS.get(each, Color(0, 0, 0, 0))
	return out / maxf(sceneries.size(), 1.0)


## The ground's columns across the way: close together near the middle (a river's banks, a
## tunnel's cutting), further apart beyond.
static func _lats() -> Array:
	var out := []
	var lat := -Route.SIDE
	while lat < Route.SIDE + 0.01:
		out.append(lat)
		lat += 1.0 if absf(lat) < 14.0 else CELL
	return out


## What the storyteller designed for this part of the way (M11, sightings.gd): each as many times
## as were seen, beside the way (alternate sides, spread along), high in the air (circling
## somewhere over the way), on the water, or far off. Built from its design (build_item).
static func _made(out: Array, near: Dictionary, piece: Dictionary, half: float, rng: RandomNumberGenerator) -> void:
	var length := float(piece["length"])
	var made: Array = piece.get("made", [])
	for m in made.size():
		var each: Dictionary = made[m]
		var size := float(each.get("size_m", 2.0))
		var count := int(each.get("count", 1))
		var where := str(each.get("where", "beside_the_road"))
		var middle := length * (m + 1) / (made.size() + 1.0)
		for k in count:
			var spread := minf(length * 0.4, 6.0 + size * count * 0.8)
			var s := clampf(middle + rng.randf_range(-spread, spread) * (0.0 if count == 1 else 1.0), 2.0, length - 2.0)
			var side := 1.0 if (m + k) % 2 == 0 else -1.0
			var lat := side * (half + 3.0 + size / 2.0 + rng.randf_range(0.0, 6.0 if count > 1 else 0.0))
			var y := INF
			if where == "in_the_air":
				lat = rng.randf_range(-18.0, 18.0)
				y = Route.height(piece, s, lat) + rng.randf_range(10.0, 22.0)
			elif where == "far_off":
				lat = side * rng.randf_range(35.0, 50.0)
			elif where == "on_the_water" and str(piece.get("mode", "road")) in ["river", "sea"]:
				lat = side * rng.randf_range(4.0, 12.0)
				y = Route.WATER_LEVEL
			var turn := _facing_road(piece, s, side) + rng.randf_range(-40.0, 40.0)
			var item := _thing({"design": each["words"], "size_m": size, "variant": 0}, piece, s, lat, turn, "made", y)
			var moves := moving(str(each["words"]), where)
			if moves != "":
				item["moves"] = moves
			out.append(item)
			if where == "beside_the_road":
				# Kept clear of trees and the rest (_clear keeps 8 m from each point): over all of a big one (a graveyard).
				var reach := maxi(0, ceili((size / 2.0 - 4.0) / 6.0))
				for dx in range(-reach, reach + 1):
					for dz in range(-reach, reach + 1):
						near["big"].append(Vector2(item["at"][0] + dx * 6.0, item["at"][2] + dz * 6.0))


## How a thing seen on the way moves (moving.gd), or "" if it stands still: in the air it circles;
## a creature (its design's family) by the way grazes.
static func moving(words: String, where: String) -> String:
	if where == "in_the_air":
		return "circle"
	if where in ["beside_the_road", "far_off"] and str(MadeShapes.designs.get(words, {}).get("family", "")) == "creature":
		return "graze"
	return ""


## One thing from plan(), built and set in place (in a Moving if it moves).
static func build_item(item: Dictionary, catalogue: Dictionary, world_seed: int) -> Node3D:
	var node: Node3D
	if item.has("design"):
		node = MadeShapes.build_design_sized(MadeShapes.designs.get(str(item["design"]), {}), float(item["size_m"]), item.get("moves", "") != "circle")
	elif item.has("asset"):
		node = Builder.make(Catalogue.find(catalogue, str(item["asset"])), world_seed, int(item["variant"]))
	else:
		node = Builder.piece(str(item["model"]))
	node.position = Vector3(item["at"][0], item["at"][1], item["at"][2])
	node.rotation_degrees.y = float(item["turn"])
	if item.has("scale"):
		node.scale = Vector3.ONE * float(item["scale"])
	if item.has("moves"):
		var mover: Node3D = Moving.new()
		mover.how = str(item["moves"])
		var size := float(item.get("size_m", 1.0))
		mover.reach = clampf(size * 8.0, 4.0, 14.0) if mover.how == "circle" else clampf(size * 0.8, 0.5, 2.5)
		mover.transform = node.transform
		node.transform = Transform3D.IDENTITY
		mover.add_child(node)
		return mover
	return node


static func _scatter(out: Array, near: Dictionary, piece: Dictionary, models: Array, rng: RandomNumberGenerator, only_side: float) -> void:
	var model := str(models[rng.randi_range(0, models.size() - 1)])
	var kind := _kind_of(model)
	var half: float = Route.HALF[str(piece.get("mode", "road"))]
	for attempt in 6:
		var s := rng.randf_range(0.0, float(piece["length"]))
		var side := only_side if only_side != 0.0 else (1.0 if rng.randf() < 0.5 else -1.0)
		var far := 40.0 if only_side != 0.0 else Route.SIDE - 4.0
		if kind == "tree" and piece["scenery"].has("woods") and rng.randf() < 0.6:
			far = 28.0
		var lat := side * rng.randf_range(half + CLEAR[kind], far)
		if kind != "tree" and kind != "rock":
			lat = side * rng.randf_range(half + CLEAR[kind], 30.0)
		if not _open(piece, s, lat, kind):
			continue
		var item := _thing({"model": model}, piece, s, lat, snappedf(rng.randf_range(0.0, 360.0), 5.0), kind)
		if kind == "tree":
			item["scale"] = snappedf(rng.randf_range(0.85, 1.25), 0.05)
		if not _clear(near, item, 4.0 if kind == "tree" else 0.0):
			continue
		_add(out, near, item)
		return


## A thing on an island, above the water.
static func _on_island(out: Array, near: Dictionary, piece: Dictionary, island: Dictionary, models: Array, rng: RandomNumberGenerator) -> void:
	var model := str(models[rng.randi_range(0, models.size() - 1)])
	var kind := _kind_of(model)
	for attempt in 6:
		var at := Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(0.0, float(island["r"]) * 0.6)
		var s := float(island["s"]) + at.x
		var lat := float(island["lat"]) + at.y
		if s < 0.0 or s > float(piece["length"]) or Route.height(piece, s, lat) < 0.3:
			continue
		var item := _thing({"model": model}, piece, s, lat, snappedf(rng.randf_range(0.0, 360.0), 5.0), kind)
		if not _clear(near, item, 3.0 if kind == "tree" else 0.0):
			continue
		_add(out, near, item)
		return


## Whether (s, lat) is free ground: off the way, out of the water, clear of a crossing road, off a
## tunnel's hill above its bore and out of a viaduct's way.
static func _open(piece: Dictionary, s: float, lat: float, kind: String) -> bool:
	var way := str(piece.get("mode", "road"))
	if absf(lat) < float(Route.HALF[way]) + CLEAR.get(kind, 0.5):
		return false
	if float(piece["stream"]) >= 0.0 and absf(s - float(piece["stream"])) < Route.STREAM["bank"] + (1.0 if kind == "rock" else 2.5):
		return false
	if float(piece["cross"]) >= 0.0 and absf(s - float(piece["cross"])) < 3.5 + CLEAR.get(kind, 0.5):
		return false
	if not piece.get("branches", []).is_empty() and _on_branch(piece, s, lat, 3.0 + CLEAR.get(kind, 0.5)):
		return false
	var river: Dictionary = piece["river"]
	if not river.is_empty() and Route.river_flow(piece, s) > 0.05 and signf(lat) == float(river["side"]):
		if absf(absf(lat) - float(river["middle"])) < float(river["bank"]) + (0.5 if kind == "rock" else 1.5):
			return false
	if piece["feature"] == "tunnel" and absf(lat) < Route.BORE + 8.0:
		return false
	if piece["feature"] == "viaduct" and absf(lat) < 7.0:
		return false
	if Route.water_at(piece, s) > 0.02 and Route.height(piece, s, lat) < Route.WATER_LEVEL + 0.4:
		return false
	for platform in platforms(piece):
		if s > float(platform[0]) - 2.0 and s < float(platform[1]) + 2.0 and absf(lat) < float(Route.HALF[way]) + 6.0:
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


## The turn that faces a thing on `side` of the way towards it (things face their +z).
static func _facing_road(piece: Dictionary, s: float, side: float) -> float:
	var h := deg_to_rad(float(Route.along(piece, s)["heading"]))
	return rad_to_deg(atan2(side * sin(h), -side * cos(h)))


## The turn that points a thing's +z along the way (dir 1) or back (-1).
static func _along_turn(piece: Dictionary, s: float, dir: float) -> float:
	var h := deg_to_rad(float(Route.along(piece, s)["heading"]))
	return rad_to_deg(atan2(dir * cos(h), dir * sin(h)))


static func _kind_of(model: String) -> String:
	if OAKS.has(model) or PINES.has(model) or DEAD.has(model):
		return "tree"
	if ROCKS.has(model):
		return "rock"
	if BUSHES.has(model):
		return "bush"
	return "small"


## The road: a dirt strip along the piece, a little above the ground, broken over a stream and
## where it's still water (coming ashore).
static func _road(piece: Dictionary) -> MeshInstance3D:
	var half := Route.ROAD_WIDTH / 2.0 * ROAD_RAGGED
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	var stream := float(piece["stream"])
	var s := 0.0
	var length := float(piece["length"])
	while s < length - 0.01:
		var next := minf(s + 1.0, length)
		if (stream >= 0.0 and absf((s + next) / 2.0 - stream) < Route.STREAM["water"] + 1.0) or Route.water_at(piece, next) > 0.05:
			s = next
			continue
		var corners := [[s, -half], [next, -half], [next, half], [s, half]]
		for k in [0, 1, 2, 0, 2, 3]:
			var c: Array = corners[k]
			var p := Route.spot(piece, c[0], c[1])
			tool.set_color(PlaceBuilder.DIRT.darkened(Terrain.noise(p * 0.4) * 0.25).srgb_to_linear())
			tool.set_uv(Vector2(float(c[1]) / half, float(c[0])))
			tool.add_vertex(Vector3(p.x, Route.height(piece, c[0], c[1]) + 0.05, p.y))
		s = next
	var road := MeshInstance3D.new()
	road.name = "Road"
	road.mesh = tool.commit()
	road.material_override = PlaceBuilder.road_material()
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return road


## The railway: ballast, sleepers and two rails, at the way's own height (over a viaduct's valley
## too, where the viaduct carries it). It ends at the end of a halt's platform.
static func _track(piece: Dictionary) -> MeshInstance3D:
	var tool := _solid_tool()
	var length := float(piece["length"])
	var start := Route.SHORE[1] - 2.0 if piece.get("change", "") == "ashore" else 0.0
	var finish := length - 6.0 if piece["feature"] == "halt" else length
	var s := start
	while s < finish - 0.01:
		var next := minf(s + 2.0, finish)
		_box_along(tool, piece, s, next, -1.7, 1.7, -0.25, 0.08, BALLAST.darkened(Terrain.noise(Vector2(s, 0.0) * 0.3) * 0.2))
		for side in [-GAUGE, GAUGE]:
			_box_along(tool, piece, s, next, side - 0.035, side + 0.035, 0.2, 0.34, RAIL)
		s = next
	s = start + 0.4
	while s < finish - 0.3:
		_box_along(tool, piece, s - 0.13, s + 0.13, -1.3, 1.3, 0.08, 0.2, SLEEPER)
		s += 0.75
	return _solid_mesh(tool, "Track")


## A tunnel: its bore (dark stone, seen from inside), its hill's top over the bore, and the stone
## portals at each end round the bore's mouth.
static func _tunnel(piece: Dictionary) -> MeshInstance3D:
	var tool := _solid_tool()
	var span := Route.bore(piece)
	var sides := 14
	var s := float(span[0])
	while s < float(span[1]) - 0.01:
		var next := minf(s + 2.0, float(span[1]))
		for k in sides:
			var a := PI * k / sides
			var b := PI * (k + 1) / sides
			var shade := STONE.darkened(0.55 + Terrain.noise(Vector2(s, k) * 0.5) * 0.15)
			_quad3(tool, [_bore_point(piece, s, a), _bore_point(piece, s, b), _bore_point(piece, next, b), _bore_point(piece, next, a)], shade)
		s = next
	# The hill's top over the bore, where the ground's cut down to the track.
	var wide := Route.BORE + 7.0
	s = float(span[0])
	while s < float(span[1]) - 0.01:
		var next := minf(s + 2.0, float(span[1]))
		var lat := -wide
		while lat < wide - 0.01:
			var top := func(at_s: float, at_lat: float) -> Vector3:
				var p := Route.spot(piece, at_s, at_lat)
				return Vector3(p.x, float(Route.along(piece, at_s)["y"]) + Route.tunnel_hill(piece, at_s) + 0.05, p.y)
			_quad3(tool, [top.call(s, lat), top.call(s, lat + 1.0), top.call(next, lat + 1.0), top.call(next, lat)], GROUND["hills"].darkened(Terrain.noise(Vector2(s, lat) * 0.12) * 0.22))
			lat += 1.0
		s = next
	for end in span:
		_portal(tool, piece, float(end), wide)
	return _solid_mesh(tool, "Tunnel")


static func _bore_point(piece: Dictionary, s: float, angle: float) -> Vector3:
	var lat := cos(angle) * Route.BORE
	var p := Route.spot(piece, s, lat)
	return Vector3(p.x, float(Route.along(piece, s)["y"]) + sin(angle) * Route.BORE, p.y)


## A portal: a stone wall across the cutting, from the bore's arch out to the cutting's sides and
## up to the hill's top.
static func _portal(tool: SurfaceTool, piece: Dictionary, s: float, wide: float) -> void:
	var road := float(Route.along(piece, s)["y"])
	var top := Route.tunnel_hill(piece, s) + 0.1
	var steps := 14
	for k in steps:
		var a := PI * k / steps
		var b := PI * (k + 1) / steps
		var inner_a := Vector2(cos(a), sin(a)) * Route.BORE
		var inner_b := Vector2(cos(b), sin(b)) * Route.BORE
		var outer_a := _to_rectangle(Vector2(cos(a), sin(a)), wide, top)
		var outer_b := _to_rectangle(Vector2(cos(b), sin(b)), wide, top)
		var corners := []
		for q in [inner_a, inner_b, outer_b, outer_a]:
			var p := Route.spot(piece, s, q.x)
			corners.append(Vector3(p.x, road + q.y, p.y))
		_quad3(tool, corners, STONE.darkened(0.1), true)


## Where a ray from the bore's middle meets the portal's edge.
static func _to_rectangle(dir: Vector2, wide: float, top: float) -> Vector2:
	var t := INF
	if absf(dir.x) > 0.001:
		t = minf(t, wide / absf(dir.x))
	if dir.y > 0.001:
		t = minf(t, top / dir.y)
	return dir * t


## A viaduct: a stone deck under the track across the valley, piers down to the ground, and low
## walls along its sides.
static func _viaduct(piece: Dictionary) -> MeshInstance3D:
	var tool := _solid_tool()
	var length := float(piece["length"])
	var s := 0.0
	while s < length - 0.01:
		var next := minf(s + 2.0, length)
		if Route.valley(piece, s) > 0.3 or Route.valley(piece, next) > 0.3:
			var shade := STONE.darkened(Terrain.noise(Vector2(s, 3.0) * 0.4) * 0.2)
			_box_along(tool, piece, s, next, -2.4, 2.4, -1.4, -0.24, shade)
			_box_along(tool, piece, s, next, -2.4, -2.0, -0.24, 0.7, shade)
			_box_along(tool, piece, s, next, 2.0, 2.4, -0.24, 0.7, shade)
		s = next
	s = 6.0
	while s < length - 6.0:
		if Route.valley(piece, s) > 1.5:
			var ground := Route.height(piece, s, 0.0)
			var road := float(Route.along(piece, s)["y"])
			_box_along(tool, piece, s - 1.2, s + 1.2, -2.0, 2.0, ground - road - 0.5, -1.4, STONE.darkened(0.08))
		s += 11.0
	return _solid_mesh(tool, "Viaduct")


## A platform beside the track (on the right), its top at a carriage's step.
static func _platform(tool: SurfaceTool, piece: Dictionary, from_s: float, to_s: float) -> void:
	var half: float = Route.HALF["rail"]
	var s := from_s
	while s < to_s - 0.01:
		var next := minf(s + 2.0, to_s)
		_box_along(tool, piece, s, next, half - 0.6, half + 2.6, -0.4, 0.9, STONE.lightened(0.05))
		s = next


## A box along the way from s0 to s1, from lat0 to lat1, from y0 to y1 above the way's height.
static func _box_along(tool: SurfaceTool, piece: Dictionary, s0: float, s1: float, lat0: float, lat1: float, y0: float, y1: float, colour: Color) -> void:
	var p := func(s: float, lat: float, y: float) -> Vector3:
		var at := Route.spot(piece, s, lat)
		return Vector3(at.x, float(Route.along(piece, s)["y"]) + y, at.y)
	var shade := colour
	# Top, then the four sides.
	_quad3(tool, [p.call(s0, lat0, y1), p.call(s1, lat0, y1), p.call(s1, lat1, y1), p.call(s0, lat1, y1)], shade)
	_quad3(tool, [p.call(s0, lat0, y0), p.call(s1, lat0, y0), p.call(s1, lat0, y1), p.call(s0, lat0, y1)], shade.darkened(0.15), true)
	_quad3(tool, [p.call(s0, lat1, y0), p.call(s1, lat1, y0), p.call(s1, lat1, y1), p.call(s0, lat1, y1)], shade.darkened(0.15))
	_quad3(tool, [p.call(s0, lat0, y0), p.call(s0, lat1, y0), p.call(s0, lat1, y1), p.call(s0, lat0, y1)], shade.darkened(0.1))
	_quad3(tool, [p.call(s1, lat0, y0), p.call(s1, lat1, y0), p.call(s1, lat1, y1), p.call(s1, lat0, y1)], shade.darkened(0.1), true)


static func _solid_tool() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


## A quad, both sides (so winding never hides it), in one colour.
static func _quad3(tool: SurfaceTool, corners: Array, colour: Color, _flip := false) -> void:
	tool.set_color(colour.srgb_to_linear())
	for k in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:
		tool.add_vertex(corners[k])


static func _solid_mesh(tool: SurfaceTool, label: String) -> MeshInstance3D:
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = tool.commit()
	node.material_override = PlaceBuilder.vertex_coloured()
	return node


## A lane crossing the way at a crossroads (or a level crossing), out to the ground's edges.
static func _crossing_road(piece: Dictionary) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	var at := float(piece["cross"])
	var half := LANE * ROAD_RAGGED
	var lat := -Route.SIDE
	while lat < Route.SIDE - 0.01:
		var corners := [[at - half, lat], [at - half, lat + 2.0], [at + half, lat + 2.0], [at + half, lat]]
		for k in [0, 2, 1, 0, 3, 2]:
			var c: Array = corners[k]
			var p := Route.spot(piece, c[0], c[1])
			tool.set_color(PlaceBuilder.DIRT.darkened(0.1 + Terrain.noise(p * 0.4) * 0.2).srgb_to_linear())
			tool.set_uv(Vector2((float(c[0]) - at) / half, float(c[1])))
			tool.add_vertex(Vector3(p.x, Route.height(piece, c[0], c[1]) + 0.04, p.y))
		lat += 2.0
	var lane := MeshInstance3D.new()
	lane.name = "Crossing"
	lane.mesh = tool.commit()
	lane.material_override = PlaceBuilder.road_material()
	lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return lane


## Whether (s, lat) is within `gap` metres of a way not taken at a fork or a turn.
static func _on_branch(piece: Dictionary, s: float, lat: float, gap: float) -> bool:
	var at := Route.spot(piece, s, lat)
	for branch in piece["branches"]:
		for point in branch:
			if at.distance_to(Vector2(point[2], point[3])) < gap:
				return true
	return false


## A way not taken at a fork or a turn: a lane like the crossing's, from the junction out to the
## ground's edge (or the piece's end), on the ground.
static func _branch_road(piece: Dictionary, branch: Array) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for i in branch.size() - 1:
		var a := Vector2(branch[i][0], branch[i][1])
		var b := Vector2(branch[i + 1][0], branch[i + 1][1])
		var across := (b - a).normalized().orthogonal() * LANE * ROAD_RAGGED
		var corners := [a - across, b - across, b + across, a + across]
		var sides := [-1.0, -1.0, 1.0, 1.0]
		for k in [0, 2, 1, 0, 3, 2]:
			var c: Vector2 = corners[k]
			var p := Route.spot(piece, c.x, c.y)
			tool.set_color(PlaceBuilder.DIRT.darkened(0.1 + Terrain.noise(p * 0.4) * 0.2).srgb_to_linear())
			tool.set_uv(Vector2(sides[k], i * Route.STEP))
			tool.add_vertex(Vector3(p.x, Route.height(piece, c.x, c.y) + 0.04, p.y))
	var lane := MeshInstance3D.new()
	lane.name = "Branch"
	lane.mesh = tool.commit()
	lane.material_override = PlaceBuilder.road_material()
	lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return lane


## A stream across the road, under the bridge.
static func _stream(piece: Dictionary) -> MeshInstance3D:
	var at := float(piece["stream"])
	var w := Route.STREAM["bank"]
	return _water_strip([Route.spot(piece, at - w, -Route.SIDE), Route.spot(piece, at + w, -Route.SIDE), Route.spot(piece, at + w, Route.SIDE), Route.spot(piece, at - w, Route.SIDE)], "Stream", _water_level(piece, at))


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
			quads.append([[Route.spot(piece, s, near), Route.spot(piece, next, near), Route.spot(piece, next, far), Route.spot(piece, s, far)],
				[_water_level(piece, s), _water_level(piece, next), _water_level(piece, next), _water_level(piece, s)]])
		s = next
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for quad in quads:
		_quad(tool, quad[0], side < 0.0, quad[1])
	return _water_mesh(tool, "River")


## The river travelled along: water from bank to bank wherever the way is water.
static func _channel(piece: Dictionary) -> MeshInstance3D:
	return _water_along(piece, Route.CHANNEL["bank"] + 2.0, "Channel")


## The sea: water out to the ground's edges wherever the way is water.
static func _sea(piece: Dictionary) -> MeshInstance3D:
	return _water_along(piece, Route.SIDE, "Sea")


static func _water_along(piece: Dictionary, half: float, label: String) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	var s := 0.0
	var length := float(piece["length"])
	while s < length - 0.01:
		var next := minf(s + 4.0, length)
		if Route.water_at(piece, s) > 0.0 or Route.water_at(piece, next) > 0.0:
			_quad(tool, [Route.spot(piece, s, -half), Route.spot(piece, next, -half), Route.spot(piece, next, half), Route.spot(piece, s, half)], false)
		s = next
	return _water_mesh(tool, label)


static func _water_strip(corners: Array, label: String, y := Route.WATER_LEVEL) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	_quad(tool, corners, false, [y, y, y, y])
	return _water_mesh(tool, label)


## The water's height at s on a piece of land: as far below the way's level as the land's water is
## below the land (a stream or river alongside goes up and down with the way, not over its crests).
static func _water_level(piece: Dictionary, s: float) -> float:
	return float(Route.along(piece, s)["level"]) + Route.WATER_LEVEL


## Two triangles facing up. Corners going along s then out along lat face up as they are (the
## same turn as the place builder's grid); `flip` for the other way round. `ys`: each corner's
## height (the water level if not given).
static func _quad(tool: SurfaceTool, corners: Array, flip: bool, ys := []) -> void:
	for k in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
		var p: Vector2 = corners[k]
		tool.add_vertex(Vector3(p.x, Route.WATER_LEVEL if ys.is_empty() else float(ys[k]), p.y))


static func _water_mesh(tool: SurfaceTool, label: String) -> MeshInstance3D:
	var water := MeshInstance3D.new()
	water.name = label
	water.mesh = tool.commit()
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	water.material_override = material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return water
