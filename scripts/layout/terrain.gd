extends RefCounted
# gdlint: disable=max-line-length
## The ground a place stands on: a square patch with a road through it, a river if the place needs
## one, and gentle hills round the edge to close the view. All of it is numbers (JSON-friendly), so
## the layout can reason about it and a log can show it; place_builder.gd turns it into meshes.
##
## Coordinates: x runs along the road (the traveller arrives from -x, where the camera stands), z
## across it, y up. The place itself is around CENTRE. A river crosses the road, running along z;
## if there's no bridge, the road stops at its bank.

const HALF := 70.0
const CENTRE := Vector2(6, 0)
const ROAD_WIDTH := {"inn": 4.5, "hamlet": 4.5, "river_crossing": 4.0, "forest_clearing": 2.6}
## The river: water out to "water" from its middle, banks sloping up to "bank". Narrow where a
## bridge crosses it (the kit's bridges are 8 m long), wider for a ferry or a ford.
const RIVER_BRIDGED := {"water": 3.0, "bank": 5.5}
const RIVER_OPEN := {"water": 6.0, "bank": 8.5}
const WATER_LEVEL := -0.6
const RIVER_BED := -1.6
## Where the traveller stands, along the road from the place's centre, and their eye height.
const CAMERA_BACK := 24.0
const EYE := 1.9


## The ground for a place: its road, its river (if any) and its hills.
static func make(type: String, river: bool, bridged: bool, rng: RandomNumberGenerator) -> Dictionary:
	var road_amp := rng.randf_range(1.0, 3.5)
	var road_freq := rng.randf_range(0.025, 0.05)
	var road_phase := rng.randf_range(0.0, TAU)
	var river_x := CENTRE.x + rng.randf_range(4.0, 10.0)
	var river_amp := rng.randf_range(2.0, 6.0)
	var river_freq := rng.randf_range(0.03, 0.06)
	var river_phase := rng.randf_range(0.0, TAU)
	var road := []
	var x := -HALF
	while x <= HALF + 0.01:
		road.append(_round2([x, road_amp * sin(x * road_freq + road_phase)]))
		x += 5.0
	var out := {
		"type": type,
		"road": {"points": road, "width": ROAD_WIDTH.get(type, 4.0)},
		"river": {},
		"hills": {"offset": _round2([rng.randf_range(0, 100), rng.randf_range(0, 100)]), "height": rng.randf_range(3.0, 6.0)},
		"bridged": bridged,
	}
	var widths: Dictionary = RIVER_BRIDGED if bridged else RIVER_OPEN
	if river:
		var bends := []
		var z := -HALF
		while z <= HALF + 0.01:
			bends.append(_round2([river_x + river_amp * sin(z * river_freq + river_phase), z]))
			z += 5.0
		out["river"] = {"points": bends, "water": widths["water"], "bank": widths["bank"], "level": WATER_LEVEL}
		if not bridged:
			# The road runs down to the bank and stops: ferries and fords start here.
			var kept := []
			for point in road:
				if river_distance(out, Vector2(point[0], point[1])) > float(widths["bank"]) + 1.0 and point[0] < river_x:
					kept.append(point)
			var last: Array = kept[-1]
			var toward := nearest(bends, Vector2(last[0], last[1]))
			var end: Vector2 = toward["point"] + (Vector2(last[0], last[1]) - toward["point"]).normalized() * (float(widths["water"]) + 0.8)
			kept.append(_round2([end.x, end.y]))
			out["road"]["points"] = kept
	var start := road_point(out, -CAMERA_BACK + CENTRE.x)
	out["camera"] = _round2([start.x, start.y])
	return out


## The nearest point on a polyline ([[x, z], ...]) to p: {"distance", "point", "tangent", "along"}.
static func nearest(points: Array, p: Vector2) -> Dictionary:
	var best := {"distance": INF, "point": p, "tangent": Vector2.RIGHT, "along": 0.0}
	var travelled := 0.0
	for i in points.size() - 1:
		var a := Vector2(points[i][0], points[i][1])
		var b := Vector2(points[i + 1][0], points[i + 1][1])
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var on := a + ab * t
		var d := p.distance_to(on)
		if d < best["distance"]:
			best = {"distance": d, "point": on, "tangent": ab.normalized(), "along": travelled + ab.length() * t}
		travelled += ab.length()
	return best


## Distance from p to the road's edge (negative: on the road).
static func road_gap(terrain: Dictionary, p: Vector2) -> float:
	return nearest(terrain["road"]["points"], p)["distance"] - float(terrain["road"]["width"]) / 2.0


## Distance from p to the middle of the river (INF if there's none).
static func river_distance(terrain: Dictionary, p: Vector2) -> float:
	if terrain["river"].is_empty():
		return INF
	return nearest(terrain["river"]["points"], p)["distance"]


## The road's point at a given x (its middle), for the camera and for things along it.
static func road_point(terrain: Dictionary, x: float) -> Vector2:
	var points: Array = terrain["road"]["points"]
	for i in points.size() - 1:
		if points[i + 1][0] >= x:
			var a := Vector2(points[i][0], points[i][1])
			var b := Vector2(points[i + 1][0], points[i + 1][1])
			return a.lerp(b, clampf((x - a.x) / maxf(b.x - a.x, 0.0001), 0.0, 1.0))
	return Vector2(points[-1][0], points[-1][1])


## Which side of the road p is on (1 or -1), looking along the road from the camera.
static func road_side(terrain: Dictionary, p: Vector2) -> int:
	var near := nearest(terrain["road"]["points"], p)
	var t: Vector2 = near["tangent"]
	return 1 if t.cross(p - near["point"]) > 0.0 else -1


## Which side of the river p is on (1: the far side from the camera).
static func river_side(terrain: Dictionary, p: Vector2) -> int:
	if terrain["river"].is_empty():
		return -1
	var near := nearest(terrain["river"]["points"], p)
	var camera := Vector2(terrain["camera"][0], terrain["camera"][1])
	var across: Vector2 = (p - near["point"])
	var toward_camera: Vector2 = (camera - near["point"])
	return -1 if across.dot(toward_camera) > 0.0 else 1


## The ground's height at p: flat by the road and round the place, hills toward the edge, and the
## river's channel (with steep banks under a bridge, so its ends sit on the ground).
static func height(terrain: Dictionary, p: Vector2) -> float:
	var hills: Dictionary = terrain["hills"]
	# A ring of low hills, back down to level at the patch's edge (where the ground beyond starts).
	var rim := smoothstep(34.0, 52.0, p.distance_to(CENTRE)) * (1.0 - smoothstep(60.0, HALF - 1.0, maxf(absf(p.x), absf(p.y))))
	var by_road := smoothstep(3.0, 16.0, road_gap(terrain, p))
	var offset := Vector2(hills["offset"][0], hills["offset"][1])
	var bumps := 0.6 + 0.4 * noise((p + offset) * 0.05)
	var h := rim * by_road * bumps * float(hills["height"])
	var river := river_distance(terrain, p)
	if river == INF:
		return h
	var water := float(terrain["river"]["water"])
	var bank := float(terrain["river"]["bank"])
	if river < bank + 2.0:
		var dip := lerpf(RIVER_BED, 0.0, smoothstep(water - 1.5, bank + 2.0, river))
		if terrain.get("bridged", false) and road_gap(terrain, p) < 3.0:
			dip = lerpf(RIVER_BED, 0.0, smoothstep(water + 0.2, water + 0.7, river))
		h = minf(h, dip) if river > bank else dip
	return h


## Smooth value noise, 0 to 1 (no sin(): the same on every machine).
static func noise(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	var u := f * f * (Vector2(3, 3) - 2.0 * f)
	var a := _hash(i)
	var b := _hash(i + Vector2(1, 0))
	var c := _hash(i + Vector2(0, 1))
	var d := _hash(i + Vector2(1, 1))
	return lerpf(lerpf(a, b, u.x), lerpf(c, d, u.x), u.y)


static func _hash(p: Vector2) -> float:
	var n := int(p.x) * 374761393 + int(p.y) * 668265263
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 0xFFFF) / 65535.0


static func _round2(values: Array) -> Array:
	return values.map(func(v): return snappedf(float(v), 0.01))
