extends RefCounted
# gdlint: disable=max-line-length
## The road ahead, as data: a journey is a chain of pieces, each one of the spec's segments (a
## straight, a bend, a hill crest, a crossroads, a bridge over a stream, a fog bank) or filler when
## nothing's been said. Each piece carries on from where the last one ended, in the direction it
## was heading. Everything is numbers, so tests can check it and the same seed gives the same road.
##
## Coordinates: the road starts at the origin heading along +x. A heading is in degrees, with the
## direction (cos, sin) in (x, z). Along a piece, s is the distance from its start and lat the
## distance to the side: the side is n = (-sin, cos), so a positive lat is on the right going +x
## (+z). A piece's points are every STEP metres, with the road's height at each.

const SeededRng = preload("res://scripts/util/seeded_rng.gd")
const Terrain = preload("res://scripts/layout/terrain.gd")

const STEP := 2.0
## How far each kind of piece runs, in metres.
const LENGTH := {"straight": 70.0, "bend": 80.0, "hill_crest": 110.0, "crossroads": 70.0, "bridge": 70.0, "fog_bank": 80.0}
## What the spec's other features become, until they have their own (M7: rivers, rail, sea).
const AS := {"tunnel": "bend", "open_water": "straight"}
## Bends never take the road more than this far from the way it set out, so it can't loop back.
const MAX_HEADING := 50.0
const ROAD_WIDTH := 4.0
## The ground's half-width either side of the road.
const SIDE := 70.0
const STREAM := {"water": 2.5, "bank": 5.0}
## A river beside the road ("river_bank" scenery): its middle a little way off to one side.
const RIVER := {"water": 5.0, "bank": 8.0}
const WATER_LEVEL := -0.6
const STREAM_BED := -1.4


## The next piece after `last` (or the first, from `start` heading `heading`, if last is empty).
## segment: {"feature", "scenery", "passing"} from the spec, or {} for filler.
static func next_piece(last: Dictionary, segment: Dictionary, world_seed: int, index: int, start := Vector2.ZERO, heading := 0.0) -> Dictionary:
	var rng := SeededRng.make(world_seed, "route/%d" % index)
	var from := start
	var facing := heading
	var scenery: Array = []
	if not last.is_empty():
		from = Vector2(last["end"][0], last["end"][1])
		facing = float(last["end_heading"])
		scenery = last["scenery"]
	var feature := str(segment.get("feature", ""))
	if feature == "":
		feature = "bend" if rng.randf() < 0.45 else "straight"
	feature = AS.get(feature, feature)
	# Passing a bridge means crossing a stream.
	if segment.get("passing", []).any(func(a): return str(a).begins_with("bridge_")):
		feature = "bridge"
	if not LENGTH.has(feature):
		feature = "straight"
	var given: Array = segment.get("scenery", [])
	if not given.is_empty():
		scenery = given.map(func(s): return "river_bank" if s == "open_water" else str(s))
	if scenery.is_empty():
		scenery = ["meadow"]
	# A river alongside carries on from the last piece's (same side, same distance): it comes in
	# from nothing on its first piece and runs out on the piece after its last ("tail").
	var river := {}
	var before: Dictionary = {} if last.is_empty() else last["river"]
	var flowing: bool = not before.is_empty() and not before.get("tail", false)
	if scenery.has("river_bank"):
		river = {"side": 1.0 if rng.randf() < 0.5 else -1.0, "middle": snappedf(rng.randf_range(20.0, 26.0), 0.25), "water": RIVER["water"], "bank": RIVER["bank"], "comes_in": not flowing, "tail": false}
		if flowing:
			river["side"] = before["side"]
			river["middle"] = before["middle"]
	elif flowing:
		river = before.duplicate()
		river["comes_in"] = false
		river["tail"] = true
	var length: float = LENGTH[feature]
	var turn := 0.0
	if feature == "bend":
		var size := rng.randf_range(32.0, 50.0)
		var way := (1.0 if rng.randf() < 0.5 else -1.0) if absf(facing) < 15.0 else -signf(facing)
		turn = clampf(facing + way * size, -MAX_HEADING, MAX_HEADING) - facing
	var rise := rng.randf_range(5.0, 7.0) if feature == "hill_crest" else 0.0
	var points := []
	var heights := []
	var headings := []
	var p := from
	var count := int(length / STEP)
	for i in count + 1:
		var s := i * STEP
		var h := facing + turn * s / length
		points.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01)])
		heights.append(snappedf(rise * pow(sin(PI * s / length), 2.0), 0.01))
		headings.append(snappedf(h, 0.01))
		var mid := deg_to_rad(h + turn * STEP / length / 2.0)
		p += Vector2(cos(mid), sin(mid)) * STEP
	var piece := {
		"index": index, "feature": feature, "scenery": scenery, "passing": segment.get("passing", []),
		"length": count * STEP, "points": points, "heights": heights, "headings": headings,
		"end": points[-1], "end_heading": headings[-1], "turn": snappedf(turn, 0.01),
		"bumps": [snappedf(rng.randf_range(0, 100), 0.01), snappedf(rng.randf_range(0, 100), 0.01)],
		"stream": count * STEP / 2.0 if feature == "bridge" else -1.0,
		"cross": count * STEP / 2.0 if feature == "crossroads" else -1.0,
		"river": river,
		"conceals": feature == "bend" or feature == "hill_crest" or feature == "fog_bank",
		"seed": world_seed,
	}
	return piece


## A piece that hides what's after it: a bend through woods, or a hill crest (fog in fog).
static func concealing(last: Dictionary, weather: String, world_seed: int, index: int) -> Dictionary:
	var rng := SeededRng.make(world_seed, "route/hide/%d" % index)
	if weather == "fog":
		return next_piece(last, {"feature": "fog_bank", "scenery": ["woods"]}, world_seed, index)
	if rng.randf() < 0.5:
		return next_piece(last, {"feature": "hill_crest", "scenery": ["hills"]}, world_seed, index)
	return next_piece(last, {"feature": "bend", "scenery": ["woods"]}, world_seed, index)


## The road's middle at s along a piece, its height, and its heading: {"at", "y", "heading"}.
static func along(piece: Dictionary, s: float) -> Dictionary:
	var points: Array = piece["points"]
	var f := clampf(s / STEP, 0.0, points.size() - 1.0)
	var i := mini(int(f), points.size() - 2)
	var t := f - i
	var a := Vector2(points[i][0], points[i][1])
	var b := Vector2(points[i + 1][0], points[i + 1][1])
	return {
		"at": a.lerp(b, t),
		"y": lerpf(float(piece["heights"][i]), float(piece["heights"][i + 1]), t),
		"heading": lerpf(float(piece["headings"][i]), float(piece["headings"][i + 1]), t),
	}


## Where (s, lat) is on the ground: its position in x, z.
static func spot(piece: Dictionary, s: float, lat: float) -> Vector2:
	var here := along(piece, s)
	var h := deg_to_rad(float(here["heading"]))
	return (here["at"] as Vector2) + Vector2(-sin(h), cos(h)) * lat


## The ground's height at (s, lat): the road's own height, the scenery's hills and bumps away from
## it (level again at each end of the piece, so pieces meet), and a stream's channel.
static func height(piece: Dictionary, s: float, lat: float) -> float:
	var road := float(along(piece, s)["y"])
	var length := float(piece["length"])
	var away := absf(lat)
	var ends := smoothstep(0.0, 20.0, s) * smoothstep(0.0, 20.0, length - s)
	var bumps := 0.5 + 0.5 * Terrain.noise(Vector2(s + float(piece["bumps"][0]), lat + float(piece["bumps"][1])) * 0.06)
	var rise := 1.2
	for scenery in piece["scenery"]:
		rise = maxf(rise, {"hills": 11.0, "moor": 4.0, "woods": 2.0}.get(scenery, 1.2))
	var h := road + smoothstep(6.0, 50.0, away) * rise * bumps * ends
	var river: Dictionary = piece["river"]
	if not river.is_empty():
		var off := absf(lat * float(river["side"]) - float(river["middle"])) if signf(lat) == float(river["side"]) else INF
		if off < float(river["bank"]) + 2.0:
			var depth := lerpf(STREAM_BED, 0.0, smoothstep(float(river["water"]) - 1.5, float(river["bank"]) + 2.0, off))
			h = minf(h, road + depth * river_flow(piece, s))
	var stream := float(piece["stream"])
	if stream >= 0.0:
		var d := absf(s - stream)
		if d < STREAM["bank"] + 2.0:
			var dip := lerpf(STREAM_BED, 0.0, smoothstep(STREAM["water"] - 1.0, STREAM["bank"] + 2.0, d))
			if away < ROAD_WIDTH:
				dip = lerpf(STREAM_BED, 0.0, smoothstep(STREAM["water"] + 0.2, STREAM["water"] + 0.7, d))
			h = minf(h, road + dip)
	return h



## How much of the river beside the road there is at s (0 to 1): it comes in and runs out gently.
static func river_flow(piece: Dictionary, s: float) -> float:
	var river: Dictionary = piece["river"]
	if river.is_empty():
		return 0.0
	var flow := 1.0
	if river.get("comes_in", false):
		flow *= smoothstep(0.0, 30.0, s)
	if river.get("tail", false):
		flow *= 1.0 - smoothstep(0.0, 30.0, s)
	return flow
