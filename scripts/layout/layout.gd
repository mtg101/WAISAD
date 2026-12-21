extends RefCounted
# gdlint: disable=max-line-length
## Where everything in a place goes. The model says what's there and how things relate ("the inn
## faces the road", "the stables beside the yard"); this decides where, from the spec and a seed.
## The same spec and seed always give the same plan, and the plan is plain numbers, so it's logged
## and compared (the golden tests).
##
## 1. The ground (terrain.gd): a road through, and a river if the place needs one (a river
##    crossing, or a bridge, jetty or boat, or anything related to the river).
## 2. The features, each after the ones it relates to. River things go where the river is: a
##    bridge where the road crosses it, a jetty at the bank (where the road stops if there's no
##    bridge), a boat beside the jetty. Everything else is tried in many seeded candidate spots,
##    near its targets and at random, and the best scoring spot that fits is kept: relations met
##    (faces, beside, near, behind, across, along, on), in view of the traveller, near the middle.
##    Fitting means off the road and out of the river, and not overlapping anything (except what
##    it's "on"). Buildings face the road unless told to face something else.
## 3. The spec's props, near what they're near. Lanterns near a building hang on its front wall.
## 4. Scatter, by place type: trees, bushes, flowers and rocks, keeping the road, the river and the
##    traveller's view of the buildings clear. A clearing is a ring of trees.
## Anything that couldn't be placed, or whose relation wasn't met, is listed in "problems".
##
## A plan: {"type", "seed", "terrain", "camera": {"at", "look", "sweep"}, "placements": [{"id",
## "asset", "variant", "at": [x, y, z], "turn" (degrees about y), "from": feature | prop | scatter,
## "mount" (lanterns: wall or post), "chimney"}], "problems"}.

const Terrain = preload("res://scripts/layout/terrain.gd")
const Footprint = preload("res://scripts/layout/footprint.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const Builder = preload("res://scripts/build/builder.gd")
const SeededRng = preload("res://scripts/util/seeded_rng.gd")
const MadeShapes = preload("res://scripts/mesh/made_shapes.gd")

## Candidate spots tried for each feature.
const TRIES := 72
## How far from the middle things may go.
const REACH := 42.0
## A relation counts as met at this score (0 to 1).
const MET := 0.5
const RIVER_THINGS := ["bridge_stone", "bridge_wooden", "jetty", "rowing_boat"]
## Each bridge's deck height above its origin (the deck goes level with the road).
const BRIDGE_DECK := {"bridge_wooden": 1.25, "bridge_stone": 1.65}
const LANTERN_HEIGHT := 2.4
const SCATTER := {
	"inn": {"trees": 10, "bushes": 8, "flowers": 8, "rocks": 0, "pines": 0.0},
	"hamlet": {"trees": 12, "bushes": 10, "flowers": 10, "rocks": 2, "pines": 0.0},
	"river_crossing": {"trees": 12, "bushes": 6, "flowers": 6, "rocks": 6, "pines": 0.5},
	"forest_clearing": {"trees": 36, "bushes": 10, "flowers": 8, "rocks": 5, "pines": 0.65},
}


## The plan for a spec's place. footprints: Callable(entry, variant) -> footprint (footprint.gd's
## by default; tests pass fixed ones).
static func plan(place: Dictionary, catalogue: Dictionary, world_seed: int, footprints := Callable()) -> Dictionary:
	var measure: Callable = footprints if footprints.is_valid() else Callable(Footprint, "of")
	var features: Array = place.get("features", [])
	var type := str(place.get("type", "hamlet"))
	var river := type == "river_crossing"
	var bridged := false
	for feature in features:
		var asset := str(feature.get("asset", ""))
		river = river or RIVER_THINGS.has(asset)
		bridged = bridged or BRIDGE_DECK.has(asset)
		for relation in feature.get("relations", []):
			river = river or ["river", "water"].has(str(relation.get("target", "")))
	for prop in place.get("props", []):
		var asset := str(prop.get("asset", ""))
		river = river or RIVER_THINGS.has(asset) or ["river", "water"].has(str(prop.get("near", "")))
		bridged = bridged or BRIDGE_DECK.has(asset)
	var terrain := Terrain.make(type, river, bridged, SeededRng.make(world_seed, "place/terrain"))
	var state := {
		"terrain": terrain, "catalogue": catalogue, "measure": measure, "seed": world_seed, "type": type,
		"placed": [], "by_id": {}, "problems": [], "main_side": 0,
	}
	for feature in in_order(features):
		_place_feature(state, feature)
	var props: Array = place.get("props", [])
	for i in props.size():
		_place_props(state, props[i], i)
	_scatter(state)
	return _result(state)


## Features in an order where each comes after the features it relates to (spec order otherwise).
static func in_order(features: Array) -> Array:
	var ids := {}
	for feature in features:
		ids[str(feature.get("id", ""))] = true
	var left := features.duplicate()
	var done := {}
	var out := []
	while not left.is_empty():
		var pick := 0
		for i in left.size():
			var waiting := false
			for relation in left[i].get("relations", []):
				var target := str(relation.get("target", ""))
				if ids.has(target) and not done.has(target) and target != str(left[i].get("id", "")):
					waiting = true
			if not waiting:
				pick = i
				break
		var feature: Dictionary = left.pop_at(pick)
		done[str(feature.get("id", ""))] = true
		out.append(feature)
	return out


# --- Features ---------------------------------------------------------------------------------

static func _place_feature(state: Dictionary, feature: Dictionary) -> void:
	var asset := str(feature.get("asset", ""))
	var entry := Catalogue.find(state["catalogue"], asset)
	var id := str(feature.get("id", asset))
	if entry.is_empty():
		state["problems"].append("%s: there's no %s in the catalogue" % [id, asset])
		return
	var rng := SeededRng.make(state["seed"], "place/feature/" + id)
	var item := _item(state, id, entry, rng, "feature")
	item["relations"] = feature.get("relations", []).map(func(r): return _as_meant(state, item, r))
	for relation in item["relations"]:
		if str(relation.get("rel", "")) == "on":
			item["on"] = str(relation.get("target", ""))
	if feature.get("pin", null) is Dictionary:
		_pin(state, item, feature["pin"])
		return
	if RIVER_THINGS.has(asset) and not state["terrain"]["river"].is_empty():
		_place_by_river(state, item)
		return
	if not _place_best(state, item, rng, TRIES):
		state["problems"].append("%s: couldn't find room for it" % id)
		return
	for relation in item["relations"]:
		var score := _relation(state, item, item["rect"], relation)
		if score < MET:
			state["problems"].append("%s: %s %s, not met (%.2f)" % [id, relation.get("rel", ""), relation.get("target", ""), score])


## A relation as it's meant: a building "on" a green or a yard stands at its edge, facing it (a
## building on the green would fill it, leaving no room for the well that's also "on the green").
static func _as_meant(state: Dictionary, item: Dictionary, relation: Dictionary) -> Dictionary:
	var target := _target(state, str(relation.get("target", "")))
	if str(relation.get("rel", "")) == "on" and item["kind"] == "building" and not target.is_empty() and target["kind"] == "item" and target["item"]["layer"] == "ground":
		return {"rel": "faces", "target": relation["target"]}
	return relation


## A new thing to place: its catalogue entry, a variant picked by the seed, and its footprint.
static func _item(state: Dictionary, id: String, entry: Dictionary, rng: RandomNumberGenerator, from: String) -> Dictionary:
	var variant := rng.randi_range(0, Builder.variants(entry) - 1)
	var foot := _foot(state, id, entry, variant, from)
	var kind := str(entry.get("kind", "prop"))
	var layer := "solid"
	if kind == "ground":
		layer = "ground"
	elif kind == "foliage":
		layer = "soft"
	var item := {
		"id": id, "asset": str(entry.get("id", "")), "kind": kind, "variant": variant, "from": from, "layer": layer,
		"size": foot["size"], "centre": foot.get("centre", [0.0, 0.0]), "relations": [], "on": "",
	}
	if foot.has("walls"):
		item["walls"] = foot["walls"]
	if foot.get("chimney", false):
		item["chimney"] = true
	return item


## A thing's footprint: its piece's, or a designed feature's own (a castle stood in for by a hut
## takes a castle's room: MadeShapes.foot_for).
static func _foot(state: Dictionary, id: String, entry: Dictionary, variant: int, from: String) -> Dictionary:
	var foot: Dictionary = state["measure"].call(entry, variant)
	return MadeShapes.foot_for(MadeShapes.design_for(id), foot) if from == "feature" else foot


## Tries candidate spots and keeps the best that fits. False if none did.
static func _place_best(state: Dictionary, item: Dictionary, rng: RandomNumberGenerator, tries: int) -> bool:
	var best := {}
	var best_score := -INF
	for i in tries * 2:
		var wide := i >= tries  # second round: anywhere, in case the targets left no room
		if wide and not best.is_empty():
			break
		var candidate := _candidate(state, item, rng, i, wide)
		var rect := _rect(item, candidate["centre"], candidate["turn"])
		if not _fits(state, item, rect):
			continue
		var score := snappedf(_score(state, item, rect), 0.0001)
		if score > best_score:
			best_score = score
			best = {"rect": rect, "turn": candidate["turn"]}
	if best.is_empty():
		return false
	_commit(state, item, best["rect"], best["turn"])
	return true


## A spot to try: near one of the item's targets (most of the time), or anywhere near the middle.
static func _candidate(state: Dictionary, item: Dictionary, rng: RandomNumberGenerator, i: int, wide: bool) -> Dictionary:
	var relations: Array = item["relations"]
	var centre := Terrain.CENTRE + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * 32.0
	if not wide and not relations.is_empty() and i % 4 != 3:
		var found := _near_target(state, item, relations[i % relations.size()], rng)
		if found != Vector2.INF:
			centre = found
	centre = centre.snapped(Vector2(0.25, 0.25))
	return {"centre": centre, "turn": snappedf(_turn_for(state, item, centre, rng), 5.0)}


## How far a relation likes to be from its target (metres from edge to edge): [least, most].
static func _gap_for(rel: String) -> Vector2:
	match rel:
		"on":
			return Vector2(0.0, 1.5)
		"beside", "along":
			return Vector2(0.5, 4.0)
		"faces":
			return Vector2(3.0, 12.0)
		"near":
			return Vector2(1.0, 8.0)
		"behind":
			return Vector2(3.0, 12.0)
		_:
			return Vector2(4.0, 18.0)


## A spot near a relation's target, the right distance away (Vector2.INF if there's no target).
static func _near_target(state: Dictionary, item: Dictionary, relation: Dictionary, rng: RandomNumberGenerator) -> Vector2:
	var rel := str(relation.get("rel", ""))
	var target := _target(state, str(relation.get("target", "")))
	if target.is_empty():
		return Vector2.INF
	var gap := _gap_for(rel)
	var extent := (float(item["size"][0]) + float(item["size"][1])) / 4.0
	var terrain: Dictionary = state["terrain"]
	var camera := _camera(state)
	if target["kind"] == "road":
		var at := Terrain.road_point(terrain, rng.randf_range(camera.x + 14.0, camera.x + 44.0))
		var near := Terrain.nearest(terrain["road"]["points"], at)
		var side := 1 if rng.randf() < 0.5 else -1
		if rel == "across" and state["main_side"] != 0:
			side = -int(state["main_side"])
		var normal: Vector2 = (near["tangent"] as Vector2).orthogonal() * side
		var away := float(terrain["road"]["width"]) / 2.0 + extent + rng.randf_range(gap.x, gap.y)
		if rel == "on" and item["layer"] == "ground":
			away = float(terrain["road"]["width"]) / 2.0 + extent + rng.randf_range(-0.5, 1.0)
		return at + normal * away
	if target["kind"] == "river":
		var along := rng.randf_range(-22.0, 22.0)
		var near := Terrain.nearest(terrain["river"]["points"], Vector2(Terrain.road_point(terrain, Terrain.CENTRE.x).x, along))
		var toward := (camera - (near["point"] as Vector2)).normalized()
		if rel == "across" or (rel != "on" and rng.randf() < 0.25):
			toward = -toward
		return near["point"] + toward * (float(terrain["river"]["bank"]) + extent + rng.randf_range(gap.x, gap.y))
	var other: Dictionary = target["item"]
	var rect: Dictionary = other["rect"]
	if rel == "on" and other["layer"] == "ground":
		return rect["c"] + rect["ax"] * rng.randf_range(-0.6, 0.6) * float(rect["hw"]) + rect["az"] * rng.randf_range(-0.6, 0.6) * float(rect["hd"])
	var angle := rng.randf_range(0.0, TAU)
	if rel == "behind":
		angle = (-(rect["az"] as Vector2)).angle() + rng.randf_range(-0.8, 0.8)
	elif rel == "faces":
		angle = (rect["az"] as Vector2).angle() + rng.randf_range(-1.2, 1.2)
	var direction := Vector2.from_angle(angle)
	return rect["c"] + direction * (_support(rect, direction) + extent + rng.randf_range(gap.x, gap.y))


## Which way a thing turns at a spot (degrees about y; its front is +z, turned).
static func _turn_for(state: Dictionary, item: Dictionary, centre: Vector2, rng: RandomNumberGenerator) -> float:
	var terrain: Dictionary = state["terrain"]
	for relation in item["relations"]:
		var rel := str(relation.get("rel", ""))
		var target := _target(state, str(relation.get("target", "")))
		if target.is_empty():
			continue
		if rel == "faces":
			return _facing(_target_point(state, target, centre) - centre)
		if rel == "along" and target["kind"] != "item":
			var line: Array = terrain["road"]["points"] if target["kind"] == "road" else terrain["river"]["points"]
			var tangent: Vector2 = Terrain.nearest(line, centre)["tangent"]
			return rad_to_deg(atan2(-tangent.y, tangent.x))
		if rel == "on" and target["kind"] == "item" and target["item"]["layer"] == "ground":
			return float(target["item"]["turn"]) + 90.0 * rng.randi_range(0, 3)
	if item["kind"] == "building" or item["kind"] == "structure":
		# Doors face the road.
		return _facing(Terrain.nearest(terrain["road"]["points"], centre)["point"] - centre)
	return 90.0 * rng.randi_range(0, 3) + rng.randf_range(-15.0, 15.0)


## The turn (degrees) that points a thing's front (+z) along a direction.
static func _facing(direction: Vector2) -> float:
	return rad_to_deg(atan2(direction.x, direction.y))


## Does a thing fit here: inside the place, in front of the traveller, off the road, out of the
## river, and clear of everything else (except what it's on)?
static func _fits(state: Dictionary, item: Dictionary, rect: Dictionary) -> bool:
	var centre: Vector2 = rect["c"]
	var terrain: Dictionary = state["terrain"]
	if centre.distance_to(Terrain.CENTRE) > REACH + 6.0 or centre.x < _camera(state).x + 6.0:
		return false
	var road_least := 1.0
	if item["layer"] == "ground" and item["on"] == "road":
		road_least = -0.3
	elif item["from"] == "scatter":
		road_least = 2.0
	if _road_gap(terrain, rect) < road_least:
		return false
	if not terrain["river"].is_empty() and _river_gap(terrain, rect) < 0.5:
		return false
	for other in state["placed"]:
		if not other.has("rect"):
			continue
		if item["on"] == other["id"] or other["on"] == item["id"]:
			continue
		if item["from"] == "prop" and other["layer"] == "ground":
			continue
		if state.get("over_scatter", false) and other["from"] == "scatter":
			continue
		if _overlaps(rect, other["rect"], _margin(item, other)):
			return false
	return true


## How much room to leave between two things (negative: trees' crowns may overlap).
static func _margin(a: Dictionary, b: Dictionary) -> float:
	if a["layer"] == "soft" and b["layer"] == "soft":
		return -1.2
	if a["layer"] == "ground" or b["layer"] == "ground":
		return 0.2
	if a["kind"] == "building" and b["kind"] == "building":
		return 1.0
	return 0.4


static func _score(state: Dictionary, item: Dictionary, rect: Dictionary) -> float:
	var score := 0.0
	for relation in item["relations"]:
		score += 10.0 * _relation(state, item, rect, relation)
	if state.has("hide_from"):
		score += 12.0 * _out_of_sight(state, rect)
	else:
		score += 2.0 * _visible(state, rect["c"])
	score -= 0.05 * (rect["c"] as Vector2).distance_to(Terrain.CENTRE)
	score -= 6.0 * _hidden(state, item, rect)
	return score


## How many features this would be hidden behind (flat things like yards too), or would hide
## from the traveller (if it's tall).
static func _hidden(state: Dictionary, item: Dictionary, rect: Dictionary) -> int:
	var camera := _camera(state)
	var tall: bool = item["kind"] == "building" or item["kind"] == "structure"
	var count := 0
	for other in state["placed"]:
		if other["from"] != "feature" or not other.has("rect") or other["layer"] == "ground":
			continue
		var other_tall: bool = other["kind"] == "building" or other["kind"] == "structure"
		if other_tall and _crosses(camera, rect["c"], other["rect"], 0.5):
			count += 1
		if tall and _crosses(camera, other["rect"]["c"], rect, 0.5):
			count += 1
	return count


## Does the line from a to b pass through a footprint (shrunk a little)?
static func _crosses(a: Vector2, b: Vector2, rect: Dictionary, shrink: float) -> bool:
	var centre: Vector2 = rect["c"]
	var ax: Vector2 = rect["ax"]
	var az: Vector2 = rect["az"]
	var from := Vector2((a - centre).dot(ax), (a - centre).dot(az))
	var to := Vector2((b - centre).dot(ax), (b - centre).dot(az))
	var half := Vector2(maxf(float(rect["hw"]) - shrink, 0.1), maxf(float(rect["hd"]) - shrink, 0.1))
	var t0 := 0.0
	var t1 := 1.0
	for axis in 2:
		var d := to[axis] - from[axis]
		if absf(d) < 0.000001:
			if absf(from[axis]) > half[axis]:
				return false
			continue
		var ta := (-half[axis] - from[axis]) / d
		var tb := (half[axis] - from[axis]) / d
		t0 = maxf(t0, minf(ta, tb))
		t1 = minf(t1, maxf(ta, tb))
		if t0 > t1:
			return false
	return true


## How well a spot keeps a relation, from 0 to 1.
static func _relation(state: Dictionary, item: Dictionary, rect: Dictionary, relation: Dictionary) -> float:
	var rel := str(relation.get("rel", ""))
	var target := _target(state, str(relation.get("target", "")))
	if target.is_empty():
		return 0.5
	if target["kind"] == "road":
		return _road_relation(state, item, rect, rel)
	if target["kind"] == "river":
		return _river_relation(state, rect, rel)
	return _item_relation(state, rel, rect, target["item"])


## How well a spot keeps a relation to the road, from 0 to 1 (0.5 for one that doesn't apply).
static func _road_relation(state: Dictionary, item: Dictionary, rect: Dictionary, rel: String) -> float:
	var terrain: Dictionary = state["terrain"]
	var centre: Vector2 = rect["c"]
	var gap := _road_gap(terrain, rect)
	var nearest: Dictionary = Terrain.nearest(terrain["road"]["points"], centre)
	var toward := ((nearest["point"] as Vector2) - centre).normalized()
	var score := 0.5
	match rel:
		"on":
			score = _band(gap, -1.0, 2.0, 8.0) if item["layer"] == "ground" else _band(gap, 0.5, 3.5, 10.0)
		"beside":
			score = _band(gap, 0.5, 5.0, 14.0)
		"near":
			score = _band(gap, 0.0, 10.0, 25.0)
		"faces":
			score = _band(gap, 0.5, 12.0, 30.0) * clampf(((rect["az"] as Vector2).dot(toward) - 0.6) / 0.3, 0.0, 1.0)
		"along":
			score = _band(gap, 0.3, 4.0, 12.0) * clampf((absf((rect["ax"] as Vector2).dot(nearest["tangent"])) - 0.7) / 0.25, 0.0, 1.0)
		"behind":
			score = _band(gap, 6.0, 25.0, 40.0)
		"across":
			var other_side: bool = state["main_side"] == 0 or Terrain.road_side(terrain, centre) != state["main_side"]
			score = _band(gap, 1.0, 20.0, 35.0) if other_side else 0.0
	return score


## How well a spot keeps a relation to the river, from 0 to 1 (0.5 for one that doesn't apply).
static func _river_relation(state: Dictionary, rect: Dictionary, rel: String) -> float:
	var terrain: Dictionary = state["terrain"]
	var centre: Vector2 = rect["c"]
	var gap := _river_gap(terrain, rect)
	var toward := ((Terrain.nearest(terrain["river"]["points"], centre)["point"] as Vector2) - centre).normalized()
	var score := 0.5
	match rel:
		"on", "beside", "along":
			score = _band(gap, 0.5, 5.0, 14.0)
		"near":
			score = _band(gap, 0.0, 10.0, 25.0)
		"faces":
			score = _band(gap, 0.5, 15.0, 30.0) * clampf(((rect["az"] as Vector2).dot(toward) - 0.6) / 0.3, 0.0, 1.0)
		"across", "behind":
			score = _band(gap, 0.5, 20.0, 35.0) if Terrain.river_side(terrain, centre) == 1 else 0.0
	return score


static func _item_relation(state: Dictionary, rel: String, rect: Dictionary, other: Dictionary) -> float:
	var orect: Dictionary = other["rect"]
	var gap := _gap(rect, orect)
	var centre: Vector2 = rect["c"]
	var toward := ((orect["c"] as Vector2) - centre).normalized()
	var score := 0.5
	match rel:
		"on":
			if other["layer"] == "ground":
				score = 1.0 if _inside(centre, orect) else clampf(1.0 - _outside_by(centre, orect) / 3.0, 0.0, 1.0)
			else:
				score = _band(gap, -0.5, 1.5, 6.0)
		"beside":
			score = _band(gap, 0.3, 4.0, 12.0)
		"near":
			score = _band(gap, 0.0, 8.0, 20.0)
		"faces":
			score = _band(gap, 1.0, 14.0, 30.0) * clampf(((rect["az"] as Vector2).dot(toward) - 0.6) / 0.3, 0.0, 1.0)
		"behind":
			var back := -((centre - (orect["c"] as Vector2)).normalized().dot(orect["az"]))
			score = _band(gap, 0.0, 10.0, 25.0) * clampf((back - 0.2) / 0.5, 0.0, 1.0)
		"across":
			var terrain: Dictionary = state["terrain"]
			var opposite := Terrain.road_side(terrain, centre) != Terrain.road_side(terrain, orect["c"])
			score = _band(gap, 0.0, 25.0, 40.0) if opposite else 0.0
		"along":
			score = _band(gap, 0.2, 4.0, 10.0) * absf((rect["ax"] as Vector2).dot(orect["ax"]))
	return score


## 1 between least and most, falling to 0 a metre and a half too close or at far.
static func _band(x: float, least: float, most: float, far: float) -> float:
	if x < least:
		return clampf(1.0 - (least - x) / 1.5, 0.0, 1.0)
	if x <= most:
		return 1.0
	return clampf(1.0 - (x - most) / maxf(far - most, 0.001), 0.0, 1.0)


## How well the traveller sees a spot: ahead of them, not too near or too far.
static func _visible(state: Dictionary, centre: Vector2) -> float:
	var camera := _camera(state)
	var look := (Terrain.CENTRE - camera).normalized()
	var to := centre - camera
	var ahead := clampf((look.dot(to.normalized()) - 0.5) / 0.4, 0.0, 1.0)
	return ahead * _band(to.length(), 12.0, 45.0, 70.0)


## A target by name: the road (also "path"), the river ("water"), a placed feature, or "square"
## (the first ground_square). {} if there's no such thing.
static func _target(state: Dictionary, name: String) -> Dictionary:
	var terrain: Dictionary = state["terrain"]
	if state["by_id"].has(name):
		return {"kind": "item", "item": state["by_id"][name]}
	if name == "road" or name == "path":
		return {"kind": "road"}
	if name == "river" or name == "water":
		return {"kind": "river"} if not terrain["river"].is_empty() else {"kind": "road"}
	if name == "square":
		for other in state["placed"]:
			if other["asset"] == "ground_square":
				return {"kind": "item", "item": other}
		return {"kind": "road"}
	return {}


## The point a thing faces on a target: the nearest bit of road or river, or the other thing's middle.
static func _target_point(state: Dictionary, target: Dictionary, from: Vector2) -> Vector2:
	var terrain: Dictionary = state["terrain"]
	if target["kind"] == "road":
		return Terrain.nearest(terrain["road"]["points"], from)["point"]
	if target["kind"] == "river":
		return Terrain.nearest(terrain["river"]["points"], from)["point"]
	return target["item"]["rect"]["c"]


static func _commit(state: Dictionary, item: Dictionary, rect: Dictionary, turn: float) -> void:
	var terrain: Dictionary = state["terrain"]
	var local := Vector2(item["centre"][0], item["centre"][1])
	var origin: Vector2 = (rect["c"] as Vector2) - (rect["ax"] as Vector2) * local.x - (rect["az"] as Vector2) * local.y
	var y := INF
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]:
		var at: Vector2 = rect["c"] + rect["ax"] * corner.x * float(rect["hw"]) + rect["az"] * corner.y * float(rect["hd"])
		y = minf(y, Terrain.height(terrain, at))
	if item["layer"] == "ground":
		y = Terrain.height(terrain, rect["c"])
	item["rect"] = rect
	item["turn"] = turn
	item["at"] = [origin.x, y, origin.y]
	state["placed"].append(item)
	state["by_id"][item["id"]] = item
	if state["main_side"] == 0 and item["kind"] == "building":
		state["main_side"] = Terrain.road_side(terrain, rect["c"])


# --- River things -------------------------------------------------------------------------------

static func _place_by_river(state: Dictionary, item: Dictionary) -> void:
	var terrain: Dictionary = state["terrain"]
	var river: Dictionary = terrain["river"]
	var level := float(river["level"])
	item["from_river"] = true
	var asset := str(item["asset"])
	var origin := Vector2.ZERO
	var turn := 0.0
	var y := 0.0
	if BRIDGE_DECK.has(asset):
		var crossing := _crossing(terrain)
		var tangent: Vector2 = Terrain.nearest(terrain["road"]["points"], crossing)["tangent"]
		origin = crossing
		turn = _facing(tangent)
		y = -float(BRIDGE_DECK[asset]) + 0.05
	elif asset == "jetty":
		var anchor := _jetty_anchor(state)
		var near := Terrain.nearest(river["points"], anchor)
		var out := ((near["point"] as Vector2) - anchor).normalized()
		origin = (near["point"] as Vector2) - out * (float(river["water"]) + 1.0)
		turn = _facing(out)
		y = level - 0.05
	else:
		var jetty := _first(state, "jetty")
		var moored: int = state["placed"].filter(func(p): return p["asset"] == "rowing_boat").size()
		if not jetty.is_empty():
			var jrect: Dictionary = jetty["rect"]
			var side := 1.9 if moored % 2 == 0 else -1.9
			origin = Vector2(jetty["at"][0], jetty["at"][2]) + (jrect["az"] as Vector2) * (4.0 - 2.6 * int(moored / 2.0)) + (jrect["ax"] as Vector2) * side
			turn = float(jetty["turn"]) + 90.0
		else:
			var near := Terrain.nearest(river["points"], Terrain.CENTRE + Vector2(0, 8))
			var toward := (_camera(state) - (near["point"] as Vector2)).normalized()
			origin = (near["point"] as Vector2) + toward * (float(river["water"]) - 1.2)
			turn = _facing((near["tangent"] as Vector2))
		y = level - 0.2
	origin = origin.snapped(Vector2(0.01, 0.01))
	turn = snappedf(turn, 0.1)
	var rect := _rect(item, origin + _rotate(Vector2(item["centre"][0], item["centre"][1]), turn), turn)
	item["rect"] = rect
	item["turn"] = turn
	item["at"] = [origin.x, y, origin.y]
	item["layer"] = "water"
	state["placed"].append(item)
	state["by_id"][item["id"]] = item


## Where the road crosses the river.
static func _crossing(terrain: Dictionary) -> Vector2:
	var best := Vector2.ZERO
	var least := INF
	var x := -Terrain.HALF
	while x <= Terrain.HALF:
		var at := Terrain.road_point(terrain, x)
		var d := Terrain.river_distance(terrain, at)
		if d < least:
			least = d
			best = at
		x += 0.25
	return best


## Where a jetty goes: the road's end if it stops at the river, or along the bank from the bridge.
static func _jetty_anchor(state: Dictionary) -> Vector2:
	var terrain: Dictionary = state["terrain"]
	var road: Array = terrain["road"]["points"]
	var end := Vector2(road[-1][0], road[-1][1])
	if Terrain.river_distance(terrain, end) < float(terrain["river"]["bank"]) + 2.0:
		return end
	var crossing := _crossing(terrain)
	var near := Terrain.nearest(terrain["river"]["points"], crossing)
	var toward := (_camera(state) - crossing).normalized()
	var side := 1.0 if Terrain.road_side(terrain, crossing + (near["tangent"] as Vector2) * 10.0) != state["main_side"] else -1.0
	return crossing + (near["tangent"] as Vector2) * 11.0 * side + toward * 4.0


static func _first(state: Dictionary, asset: String) -> Dictionary:
	for other in state["placed"]:
		if other["asset"] == asset:
			return other
	return {}


# --- Props --------------------------------------------------------------------------------------

static func _place_props(state: Dictionary, prop: Dictionary, index: int) -> void:
	var asset := str(prop.get("asset", ""))
	var entry := Catalogue.find(state["catalogue"], asset)
	if entry.is_empty():
		state["problems"].append("props: there's no %s in the catalogue" % asset)
		return
	var count := clampi(int(prop.get("count", 1)), 1, 12)
	var near := str(prop.get("near", ""))
	var rng := SeededRng.make(state["seed"], "place/props/%d" % index)
	var target := _target(state, near)
	if RIVER_THINGS.has(asset) and not state["terrain"]["river"].is_empty():
		# Bridges, jetties and boats go to the river, wherever the spec lists them (one bridge only).
		for k in count:
			if BRIDGE_DECK.has(asset) and (not _first(state, "bridge_wooden").is_empty() or not _first(state, "bridge_stone").is_empty()):
				break
			_place_by_river(state, _item(state, _new_id(state, asset), entry, rng, "prop"))
		return
	if asset == "lantern" and not target.is_empty() and target["kind"] == "item" and target["item"].has("walls"):
		_wall_lanterns(state, target["item"], count, rng)
		return
	var missed := 0
	for k in count:
		var item := _item(state, _new_id(state, asset), entry, rng, "prop")
		if not target.is_empty():
			item["relations"] = [{"rel": "near", "target": near}]
		if asset == "lantern":
			item["mount"] = "post"
		if not _place_best(state, item, rng, 24):
			state["by_id"].erase(item["id"])
			missed += 1
	if missed > 0:
		state["problems"].append("props: no room for %d of %d %s near %s" % [missed, count, asset, near])


## Lanterns on a building's front wall, either side of the middle, at head height.
static func _wall_lanterns(state: Dictionary, building: Dictionary, count: int, rng: RandomNumberGenerator) -> void:
	var walls: Array = building["walls"]
	var rect: Dictionary = building["rect"]
	var origin := Vector2(building["at"][0], building["at"][2])
	var spacing := minf(3.2, (2.0 * float(walls[0]) - 1.0) / maxf(count, 1))
	for k in count:
		var across := 1.6 if count == 1 else (k - (count - 1) / 2.0) * spacing
		var at: Vector2 = origin + (rect["ax"] as Vector2) * across + (rect["az"] as Vector2) * (float(walls[1]) + 0.12)
		var item := _item(state, _new_id(state, "lantern"), Catalogue.find(state["catalogue"], "lantern"), rng, "prop")
		item["mount"] = "wall"
		item["layer"] = "wall"
		item["turn"] = building["turn"]
		item["at"] = [at.x, float(building["at"][1]) + LANTERN_HEIGHT, at.y]
		state["placed"].append(item)
		state["by_id"][item["id"]] = item


static func _new_id(state: Dictionary, asset: String) -> String:
	var n := 1
	while state["by_id"].has("%s-%d" % [asset, n]):
		n += 1
	state["by_id"]["%s-%d" % [asset, n]] = {}
	return "%s-%d" % [asset, n]


# --- Scatter ------------------------------------------------------------------------------------

static func _scatter(state: Dictionary) -> void:
	var rules: Dictionary = SCATTER.get(state["type"], SCATTER["hamlet"])
	var rng := SeededRng.make(state["seed"], "place/scatter")
	var catalogue: Dictionary = state["catalogue"]
	var oak := Catalogue.find(catalogue, "tree_oak")
	var pine := Catalogue.find(catalogue, "tree_pine")
	for k in int(rules["trees"]):
		var tree := pine if rng.randf() < float(rules["pines"]) and not pine.is_empty() else oak
		_scatter_one(state, tree, "tree", rng)
	for kind in ["bushes", "flowers", "rocks"]:
		var entry := Catalogue.find(catalogue, {"bushes": "bush", "flowers": "flowers", "rocks": "rock"}[kind])
		for k in int(rules[kind]):
			_scatter_one(state, entry, kind, rng)


static func _scatter_one(state: Dictionary, entry: Dictionary, what: String, rng: RandomNumberGenerator) -> void:
	if entry.is_empty():
		return
	var item := _item(state, _new_id(state, str(entry["id"])), entry, rng, "scatter")
	var terrain: Dictionary = state["terrain"]
	var camera := _camera(state)
	for attempt in 14:
		var centre := Vector2.ZERO
		var angle := rng.randf_range(0.0, TAU)
		match what:
			"tree":
				var inner := 15.0 if state["type"] == "forest_clearing" else 13.0
				centre = Terrain.CENTRE + Vector2.from_angle(angle) * rng.randf_range(inner, REACH)
			"rocks":
				if not terrain["river"].is_empty() and rng.randf() < 0.7:
					var near := Terrain.nearest(terrain["river"]["points"], Vector2(Terrain.CENTRE.x, rng.randf_range(-28.0, 28.0)))
					var side := 1.0 if rng.randf() < 0.5 else -1.0
					centre = (near["point"] as Vector2) + (near["tangent"] as Vector2).orthogonal() * side * (float(terrain["river"]["bank"]) + rng.randf_range(0.8, 3.0))
				else:
					centre = Terrain.CENTRE + Vector2.from_angle(angle) * rng.randf_range(6.0, 30.0)
			"bushes":
				centre = Terrain.CENTRE + Vector2.from_angle(angle) * rng.randf_range(7.0, 32.0)
			_:
				centre = Terrain.CENTRE + Vector2.from_angle(angle) * rng.randf_range(4.0, 26.0)
		centre = centre.snapped(Vector2(0.25, 0.25))
		var turn := snappedf(rng.randf_range(0.0, 360.0), 5.0)
		var rect := _rect(item, centre, turn)
		if centre.distance_to(camera) < 9.0 or not _fits(state, item, rect):
			continue
		if (what == "tree" or what == "bushes") and _blocks_view(state, rect):
			continue
		_commit(state, item, rect, turn)
		return
	state["by_id"].erase(item["id"])


## Would this stand between the traveller and a building (or another feature)?
static func _blocks_view(state: Dictionary, rect: Dictionary) -> bool:
	var camera := _camera(state)
	var centre: Vector2 = rect["c"]
	var reach := maxf(float(rect["hw"]), float(rect["hd"]))
	for other in state["placed"]:
		if other["from"] != "feature" or not other.has("rect") or other["layer"] == "ground":
			continue
		var to: Vector2 = other["rect"]["c"] - camera
		var t := clampf((centre - camera).dot(to) / maxf(to.length_squared(), 0.001), 0.0, 1.0)
		if t < 0.95 and centre.distance_to(camera + to * t) < reach + 2.0:
			return true
	return false


# --- Geometry -----------------------------------------------------------------------------------

## A thing's footprint on the ground: its middle, its own x and z axes, and half its size.
static func _rect(item: Dictionary, centre: Vector2, turn: float) -> Dictionary:
	var radians := deg_to_rad(turn)
	return {
		"c": centre, "ax": Vector2(cos(radians), -sin(radians)), "az": Vector2(sin(radians), cos(radians)),
		"hw": float(item["size"][0]) / 2.0, "hd": float(item["size"][1]) / 2.0,
	}


static func _rotate(local: Vector2, turn: float) -> Vector2:
	var radians := deg_to_rad(turn)
	return Vector2(cos(radians), -sin(radians)) * local.x + Vector2(sin(radians), cos(radians)) * local.y


## How far a footprint reaches from its middle in a direction.
static func _support(rect: Dictionary, direction: Vector2) -> float:
	return absf(direction.dot(rect["ax"])) * float(rect["hw"]) + absf(direction.dot(rect["az"])) * float(rect["hd"])


## The gap between two footprints, roughly (negative: overlapping).
static func _gap(a: Dictionary, b: Dictionary) -> float:
	var between: Vector2 = (b["c"] as Vector2) - (a["c"] as Vector2)
	var length := between.length()
	if length < 0.001:
		return -minf(float(a["hw"]), float(a["hd"]))
	var direction := between / length
	return length - _support(a, direction) - _support(b, direction)


## Do two footprints overlap, with some room to spare? (Separating axes.)
static func _overlaps(a: Dictionary, b: Dictionary, margin: float) -> bool:
	var between: Vector2 = (b["c"] as Vector2) - (a["c"] as Vector2)
	for axis in [a["ax"], a["az"], b["ax"], b["az"]]:
		if absf(between.dot(axis)) > _support(a, axis) + _support(b, axis) + margin:
			return false
	return true


static func _inside(p: Vector2, rect: Dictionary) -> bool:
	var d: Vector2 = p - (rect["c"] as Vector2)
	return absf(d.dot(rect["ax"])) <= float(rect["hw"]) and absf(d.dot(rect["az"])) <= float(rect["hd"])


static func _outside_by(p: Vector2, rect: Dictionary) -> float:
	var d: Vector2 = p - (rect["c"] as Vector2)
	var x := maxf(absf(d.dot(rect["ax"])) - float(rect["hw"]), 0.0)
	var z := maxf(absf(d.dot(rect["az"])) - float(rect["hd"]), 0.0)
	return Vector2(x, z).length()


## The gap between a footprint and the road's edge.
static func _road_gap(terrain: Dictionary, rect: Dictionary) -> float:
	var near := Terrain.nearest(terrain["road"]["points"], rect["c"])
	var direction: Vector2 = ((near["point"] as Vector2) - (rect["c"] as Vector2)).normalized()
	return float(near["distance"]) - _support(rect, direction) - float(terrain["road"]["width"]) / 2.0


## The gap between a footprint and the river's bank (where its slope starts).
static func _river_gap(terrain: Dictionary, rect: Dictionary) -> float:
	var near := Terrain.nearest(terrain["river"]["points"], rect["c"])
	var direction: Vector2 = ((near["point"] as Vector2) - (rect["c"] as Vector2)).normalized()
	return float(near["distance"]) - _support(rect, direction) - float(terrain["river"]["bank"])


static func _camera(state: Dictionary) -> Vector2:
	return Vector2(state["terrain"]["camera"][0], state["terrain"]["camera"][1])


# --- The plan -----------------------------------------------------------------------------------

static func _result(state: Dictionary) -> Dictionary:
	var terrain: Dictionary = state["terrain"]
	var camera := _camera(state)
	var eye := Terrain.height(terrain, camera) + Terrain.EYE
	var middle := Vector2.ZERO
	var count := 0
	for item in state["placed"]:
		if item["from"] == "feature" and item.has("rect"):
			middle += item["rect"]["c"]
			count += 1
	middle = middle / count if count > 0 else Terrain.CENTRE
	var look := (middle - camera).normalized()
	var sweep := 12.0
	for item in state["placed"]:
		if item["from"] == "feature" and item.has("rect"):
			var to: Vector2 = (item["rect"]["c"] as Vector2) - camera
			sweep = maxf(sweep, rad_to_deg(absf(look.angle_to(to))) + 6.0)
	var placements := []
	for item in state["placed"]:
		placements.append(_placement(item))
	return {
		"type": state["type"], "seed": state["seed"], "terrain": terrain,
		"camera": {
			"at": [snappedf(camera.x, 0.01), snappedf(eye, 0.01), snappedf(camera.y, 0.01)],
			"look": [snappedf(middle.x, 0.01), snappedf(eye + 0.4, 0.01), snappedf(middle.y, 0.01)],
			"sweep": snappedf(minf(sweep, 42.0), 0.1),
		},
		"placements": placements,
		"problems": state["problems"],
	}


static func _placement(item: Dictionary) -> Dictionary:
	var out := {
		"id": item["id"], "asset": item["asset"], "variant": item["variant"],
		"at": [snappedf(item["at"][0], 0.01), snappedf(item["at"][1], 0.01), snappedf(item["at"][2], 0.01)],
		"turn": snappedf(fposmod(float(item["turn"]), 360.0), 0.1), "from": item["from"],
	}
	for key in ["mount", "chimney"]:
		if item.has(key):
			out[key] = item[key]
	return out


# --- Adding to a place already there (M10) -------------------------------------------------------

## A new thing for a place that's laid out and built (a forge asked for in a hamlet): placed among
## what's there, which doesn't move, out of sight of `viewer` looking towards `looking` (behind
## them, or behind a building), as it's built while they walk to it. It may go over scatter (trees,
## bushes), which is taken away. The plan (laid_out) gets it, and loses that scatter. {"ok", "placement",
## "removed": [scatter ids], "problems"}.
static func add_to(laid_out: Dictionary, feature: Dictionary, catalogue: Dictionary, viewer: Vector2, looking: Vector2, footprints := Callable()) -> Dictionary:
	var measure: Callable = footprints if footprints.is_valid() else Callable(Footprint, "of")
	var state := {
		"terrain": laid_out["terrain"], "catalogue": catalogue, "measure": measure, "seed": laid_out["seed"], "type": laid_out["type"],
		"placed": [], "by_id": {}, "problems": [], "main_side": 0, "hide_from": viewer, "hide_looking": looking.normalized(), "over_scatter": true,
	}
	for placement in laid_out["placements"]:
		var entry := Catalogue.find(catalogue, str(placement["asset"]))
		if entry.is_empty():
			continue
		var item := _item(state, str(placement["id"]), entry, SeededRng.make(0, "unused"), str(placement["from"]))
		item["variant"] = int(placement.get("variant", 0))
		var foot := _foot(state, str(placement["id"]), entry, item["variant"], str(placement["from"]))
		item["size"] = foot["size"]
		item["centre"] = foot.get("centre", [0.0, 0.0])
		_pin(state, item, placement)
	var id := str(feature.get("id", ""))
	if state["by_id"].has(id):
		return {"ok": false, "placement": {}, "removed": [], "problems": ["there's already a %s" % id]}
	_place_feature(state, feature)
	if not state["by_id"].has(id):
		return {"ok": false, "placement": {}, "removed": [], "problems": state["problems"]}
	var made: Dictionary = state["by_id"][id]
	var removed := []
	for other in state["placed"]:
		if other["from"] == "scatter" and other.has("rect") and _overlaps(made["rect"], other["rect"], 0.3):
			removed.append(other["id"])
	var placement := _placement(made)
	laid_out["placements"] = laid_out["placements"].filter(func(p): return not removed.has(p["id"])) + [placement]
	return {"ok": true, "placement": placement, "removed": removed, "problems": state["problems"]}


## An item put where it's told ({"at": [x, y, z] (its origin), "turn"}), with nothing tried.
static func _pin(state: Dictionary, item: Dictionary, pin: Dictionary) -> void:
	var at: Array = pin["at"]
	var turn := float(pin.get("turn", 0.0))
	var axes := _rect(item, Vector2.ZERO, turn)
	var centre := Vector2(float(at[0]), float(at[2])) + (axes["ax"] as Vector2) * float(item["centre"][0]) + (axes["az"] as Vector2) * float(item["centre"][1])
	item["rect"] = _rect(item, centre, turn)
	item["turn"] = turn
	item["at"] = [float(at[0]), float(at[1]), float(at[2])]
	state["placed"].append(item)
	state["by_id"][item["id"]] = item


## 1 if a spot can't be seen by whoever's at hide_from (behind them, or behind a building or
## structure), else 0.
static func _out_of_sight(state: Dictionary, rect: Dictionary) -> float:
	var viewer: Vector2 = state["hide_from"]
	var to: Vector2 = (rect["c"] as Vector2) - viewer
	if to.length() < 0.5 or (state["hide_looking"] as Vector2).dot(to.normalized()) < 0.3:
		return 1.0
	for other in state["placed"]:
		if (other["kind"] == "building" or other["kind"] == "structure") and other["from"] != "scatter" and other.has("rect") and _crosses(viewer, rect["c"], other["rect"], 0.5):
			return 1.0
	return 0.0
