extends RefCounted
# gdlint: disable=max-line-length
## The way ahead, as data: a journey is a chain of pieces, each one of the spec's segments (a
## straight, a bend, a hill crest, a crossroads, a bridge, a tunnel, a fog bank, open water) or
## filler when nothing's been said. Each piece carries on from where the last one ended, in the
## direction it was heading. Everything is numbers, so tests can check it and the same seed gives
## the same way.
##
## Each piece has a mode, the way of travelling (M7):
## - road: by carriage. Bends, hill crests, crossroads, a bridge over a stream; a river alongside.
## - river: by boat, along a river's channel. Meanders (bends), under a bridge; hills give a gorge.
## - rail: by train, on a track. Gentle bends, a cutting (for a hill crest; it hides what's after
##   it), a tunnel through a hill, a viaduct over a valley (for a bridge), a level crossing.
## - sea: by boat, on open water with islands, in gentle bends; fog banks.
## Where the mode changes from land to water (or back), the new piece starts at the water's edge,
## by a jetty; to or from the railway, by a platform. An arrival by water ends at a landing, and by
## rail at a halt, at the edge of the place (arrival()).
##
## Coordinates: the way starts at the origin heading along +x. A heading is in degrees, with the
## direction (cos, sin) in (x, z). Along a piece, s is the distance from its start and lat the
## distance to the side: the side is n = (-sin, cos), so a positive lat is on the right going +x
## (+z). A piece's points are every STEP metres, with the way's height at each ("heights": the
## ground under the middle) and the traveller's eye there ("eyes").

const SeededRng = preload("res://scripts/util/seeded_rng.gd")
const Terrain = preload("res://scripts/layout/terrain.gd")

const STEP := 2.0
const MODES := ["road", "river", "rail", "sea"]
const WET := ["river", "sea"]
## How far each kind of piece runs, in metres.
const LENGTH := {"straight": 70.0, "bend": 80.0, "hill_crest": 110.0, "crossroads": 70.0, "bridge": 70.0, "fog_bank": 80.0,
	"cutting": 90.0, "tunnel": 110.0, "viaduct": 90.0, "landing": 50.0, "halt": 50.0}
## What the spec's features become in each mode (those not listed stay as they are).
const AS := {
	"road": {"tunnel": "bend", "open_water": "straight"},
	"river": {"hill_crest": "bend", "crossroads": "straight", "tunnel": "bend", "open_water": "straight"},
	"rail": {"hill_crest": "cutting", "bridge": "viaduct", "open_water": "viaduct"},
	"sea": {"hill_crest": "straight", "crossroads": "straight", "bridge": "straight", "tunnel": "straight", "open_water": "straight"},
}
## The kinds of piece each mode has.
const FEATURES := {
	"road": ["straight", "bend", "hill_crest", "crossroads", "bridge", "fog_bank"],
	"river": ["straight", "bend", "bridge", "fog_bank"],
	"rail": ["straight", "bend", "cutting", "tunnel", "viaduct", "crossroads", "fog_bank"],
	"sea": ["straight", "bend", "fog_bank"],
}
## How far a bend turns, by mode: [least, most] degrees. A train can't turn sharply.
const BENDS := {"road": [32.0, 50.0], "river": [35.0, 50.0], "rail": [12.0, 22.0], "sea": [10.0, 25.0]}
## The traveller's eye above the way: on the carriage's seat, low in a boat, in a train's seat.
const EYE := {"road": 2.4, "river": 0.95, "rail": 2.3, "sea": 1.2}
## Bends never take the way more than this far from the way it set out, so it can't loop back.
const MAX_HEADING := 50.0
const ROAD_WIDTH := 4.0
## How far either side of the middle is the way itself, which nothing may stand on.
const HALF := {"road": 2.0, "river": 6.5, "rail": 2.4, "sea": 2.0}
## The ground's half-width either side of the way.
const SIDE := 70.0
const STREAM := {"water": 2.5, "bank": 5.0}
## A river beside the road ("river_bank" scenery): its middle a little way off to one side.
const RIVER := {"water": 5.0, "bank": 8.0}
## The river travelled along (narrow enough for the kit's bridges to span).
const CHANNEL := {"water": 4.0, "bank": 6.5}
const WATER_LEVEL := -0.6
const STREAM_BED := -1.4
const RIVER_BED := -2.0
const SEA_BED := -4.5
## Where land meets water at a change of mode: the water opens (or closes) over these metres.
const SHORE := [4.0, 16.0]
## A tunnel's bore, and how high its hill rises.
const BORE := 4.5
const TUNNEL_HILL := 15.0
const VALLEY := 14.0
const CUTTING := 7.0
## A bridge over the river is high enough for a boat to pass under: its deck's height.
const BRIDGE_DECK := 2.6


## The next piece after `last` (or the first, from `start` heading `heading`, if last is empty).
## segment: {"feature", "scenery", "passing", "mode"} from the spec, or {} for filler (in the last
## piece's mode, or `mode` at the start).
static func next_piece(last: Dictionary, segment: Dictionary, world_seed: int, index: int, start := Vector2.ZERO, heading := 0.0, mode := "road") -> Dictionary:
	var rng := SeededRng.make(world_seed, "route/%d" % index)
	var from := start
	var facing := heading
	var scenery: Array = []
	var from_mode := mode
	if not last.is_empty():
		from = Vector2(last["end"][0], last["end"][1])
		facing = float(last["end_heading"])
		scenery = last["scenery"]
		from_mode = str(last.get("mode", "road"))
	var way := str(segment.get("mode", from_mode))
	if not MODES.has(way):
		way = "road"
	var feature := str(segment.get("feature", ""))
	if feature == "":
		feature = "bend" if rng.randf() < 0.45 else "straight"
	feature = AS[way].get(feature, feature)
	# Passing a bridge means crossing a stream (on a viaduct by rail, under it by river).
	if segment.get("passing", []).any(func(a): return str(a).begins_with("bridge_")) and way != "sea":
		feature = {"rail": "viaduct"}.get(way, "bridge")
	if not FEATURES[way].has(feature) and feature != "landing" and feature != "halt":
		feature = "straight"
	var given: Array = segment.get("scenery", [])
	if not given.is_empty():
		scenery = given.map(func(s): return "river_bank" if s == "open_water" else str(s))
	if scenery.is_empty() or scenery == ["open_water"]:
		scenery = ["meadow"]
	# A river alongside carries on from the last piece's (same side, same distance): it comes in
	# from nothing on its first piece and runs out on the piece after its last ("tail"). Not on
	# the water, where the river (or sea) is the way itself.
	var river := {}
	var before: Dictionary = {} if last.is_empty() else last["river"]
	var flowing: bool = not before.is_empty() and not before.get("tail", false)
	if scenery.has("river_bank") and not WET.has(way):
		river = {"side": 1.0 if rng.randf() < 0.5 else -1.0, "middle": snappedf(rng.randf_range(20.0, 26.0), 0.25), "water": RIVER["water"], "bank": RIVER["bank"], "comes_in": not flowing, "tail": false}
		if flowing:
			river["side"] = before["side"]
			river["middle"] = before["middle"]
	elif flowing and not WET.has(way):
		river = before.duplicate()
		river["comes_in"] = false
		river["tail"] = true
	var length: float = LENGTH[feature]
	var turn := 0.0
	if feature == "bend":
		var size := rng.randf_range(BENDS[way][0], BENDS[way][1])
		var side := (1.0 if rng.randf() < 0.5 else -1.0) if absf(facing) < 15.0 else -signf(facing)
		turn = clampf(facing + side * size, -MAX_HEADING, MAX_HEADING) - facing
	elif feature == "cutting":
		turn = _cutting_turn(facing, rng)
	var rise := rng.randf_range(5.0, 7.0) if feature == "hill_crest" else 0.0
	# Changing mode: from land to water ("embark"), water to land ("ashore"); a platform to or
	# from the railway.
	var change := ""
	if WET.has(way) and not WET.has(from_mode):
		change = "embark"
	elif not WET.has(way) and WET.has(from_mode):
		change = "ashore"
	var platform := way != from_mode and (way == "rail" or from_mode == "rail")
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
		"conceals": ["bend", "hill_crest", "fog_bank", "cutting", "tunnel"].has(feature),
		"seed": world_seed,
		"mode": way, "from_mode": from_mode, "change": change, "platform": platform,
		"islands": _islands(way, segment.get("passing", []), count * STEP, world_seed, index),
	}
	piece["eyes"] = _eyes(piece)
	return piece


## A cutting bends too, so it hides what's after it (more than a train's usual bend).
static func _cutting_turn(facing: float, rng: RandomNumberGenerator) -> float:
	var side := (1.0 if rng.randf() < 0.5 else -1.0) if absf(facing) < 15.0 else -signf(facing)
	return clampf(facing + side * rng.randf_range(18.0, 26.0), -MAX_HEADING, MAX_HEADING) - facing


## Islands at sea, off to the side, and one for each thing passed: [{"s", "lat", "r", "h"}].
static func _islands(way: String, passing: Array, length: float, world_seed: int, index: int) -> Array:
	if way != "sea":
		return []
	var rng := SeededRng.make(world_seed, "route/islands/%d" % index)
	var out := []
	for k in rng.randi_range(0, 2):
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		out.append({"s": snappedf(rng.randf_range(10.0, length - 10.0), 0.1), "lat": snappedf(side * rng.randf_range(32.0, 55.0), 0.1), "r": snappedf(rng.randf_range(10.0, 18.0), 0.1), "h": snappedf(rng.randf_range(2.0, 5.0), 0.1)})
	for k in passing.size():
		out.append({"s": snappedf(length * (k + 1) / (passing.size() + 1.0), 0.1), "lat": 20.0 if k % 2 == 0 else -20.0, "r": 8.0, "h": 1.6, "passing": k})
	return out


## The traveller's eye above the middle at each point: the mode's, eased across a change between
## land and water.
static func _eyes(piece: Dictionary) -> Array:
	var out := []
	var way := str(piece["mode"])
	var from_mode := str(piece["from_mode"])
	for i in range(piece["heights"].size()):
		var s: float = i * STEP
		var land := float(piece["heights"][i])
		var here: float = land + float(EYE[way])
		if WET.has(way):
			here = WATER_LEVEL + float(EYE[way])
		if piece["change"] == "embark":
			here = lerpf(land + float(EYE[from_mode]), here, smoothstep(SHORE[0], SHORE[1], s))
		elif piece["change"] == "ashore":
			here = lerpf(WATER_LEVEL + float(EYE[from_mode]), here, smoothstep(SHORE[0] - 2.0, SHORE[1] - 2.0, s))
		elif from_mode != way:
			here = lerpf(land + float(EYE[from_mode]), here, smoothstep(0.0, 10.0, s))
		if piece["feature"] == "landing" or piece["feature"] == "halt":
			here = lerpf(here, land + EYE["road"], smoothstep(float(piece["length"]) - 10.0, float(piece["length"]), s))
		out.append(snappedf(here, 0.01))
	return out


## A piece that hides what's after it. By road: a bend through woods, or a hill crest. By river: a
## bend with trees thick on its inside. By rail: a tunnel or a cutting. At sea, and in fog: a fog
## bank, which brings its own fog.
static func concealing(last: Dictionary, weather: String, world_seed: int, index: int, mode := "") -> Dictionary:
	var rng := SeededRng.make(world_seed, "route/hide/%d" % index)
	var way := mode if mode != "" else str(last.get("mode", "road"))
	var hide := {"feature": "bend", "scenery": ["woods"], "mode": way}
	if weather == "fog" or way == "sea":
		hide = {"feature": "fog_bank", "scenery": ["woods"], "mode": way}
	elif way == "rail":
		hide = {"feature": "tunnel" if rng.randf() < 0.5 else "cutting", "scenery": ["hills"], "mode": way}
	elif way == "road" and rng.randf() < 0.5:
		hide = {"feature": "hill_crest", "scenery": ["hills"], "mode": way}
	if way == "sea":
		hide["scenery"] = ["meadow"]
	return next_piece(last, hide, world_seed, index)


## The last piece before a place reached by water or rail: a landing (the water ends at the place's
## edge, with a jetty) or a halt (a platform, and the track ends). The traveller steps off there and
## goes on into the place on foot. {} by road: the road just goes on into the place.
static func arrival(last: Dictionary, mode: String, world_seed: int, index: int) -> Dictionary:
	if WET.has(mode):
		return next_piece(last, {"feature": "landing", "scenery": ["meadow"], "mode": mode}, world_seed, index)
	if mode == "rail":
		return next_piece(last, {"feature": "halt", "scenery": ["meadow"], "mode": mode}, world_seed, index)
	return {}


## The way's middle at s along a piece, its height, and its heading: {"at", "y", "heading"}.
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


## How much the water is the way at s (0 to 1): the river's channel, or the sea. 0 on land, and
## it opens and closes where the mode changes, and at a landing.
static func water_at(piece: Dictionary, s: float) -> float:
	var length := float(piece["length"])
	var amount := 1.0 if WET.has(piece.get("mode", "road")) else 0.0
	if piece.get("change", "") == "embark":
		amount = smoothstep(SHORE[0], SHORE[1], s)
	elif piece.get("change", "") == "ashore":
		amount = 1.0 - smoothstep(SHORE[0] - 2.0, SHORE[1] - 2.0, s)
	if piece["feature"] == "landing":
		amount *= 1.0 - smoothstep(length - 22.0, length - 6.0, s)
	return amount


## Whether the water at s is the sea's (or, coming ashore, was).
static func is_sea(piece: Dictionary) -> bool:
	return piece.get("mode", "road") == "sea" or (piece.get("change", "") == "ashore" and piece.get("from_mode", "") == "sea")


## A tunnel's bore runs from and to (s), where its hill is high enough.
static func bore(piece: Dictionary) -> Array:
	var length := float(piece["length"])
	return [snappedf(length * 0.25, 4.0), snappedf(length * 0.75, 4.0)]


## The height of a tunnel's hill at s (0 to TUNNEL_HILL).
static func tunnel_hill(piece: Dictionary, s: float) -> float:
	var length := float(piece["length"])
	return TUNNEL_HILL * smoothstep(0.0, length * 0.3, s) * smoothstep(0.0, length * 0.3, length - s)


## How deep the valley under a viaduct is at s.
static func valley(piece: Dictionary, s: float) -> float:
	var length := float(piece["length"])
	return VALLEY * smoothstep(length * 0.12, length * 0.32, s) * smoothstep(length * 0.12, length * 0.32, length - s)


## The ground's height at (s, lat): the way's own height, the scenery's hills and bumps away from
## it (level again at each end of the piece, so pieces meet), a stream's channel, a river alongside;
## and by mode, the river's channel or the sea, a cutting's sides, a tunnel's hill, a viaduct's valley.
static func height(piece: Dictionary, s: float, lat: float) -> float:
	var road := float(along(piece, s)["y"])
	var length := float(piece["length"])
	var away := absf(lat)
	var way := str(piece.get("mode", "road"))
	var half: float = HALF[way]
	var ends := smoothstep(0.0, 20.0, s) * smoothstep(0.0, 20.0, length - s)
	var bumps := 0.5 + 0.5 * Terrain.noise(Vector2(s + float(piece["bumps"][0]), lat + float(piece["bumps"][1])) * 0.06)
	var rise := 1.2
	for scenery in piece["scenery"]:
		rise = maxf(rise, {"hills": 11.0, "moor": 4.0, "woods": 2.0}.get(scenery, 1.2))
	var h := road + smoothstep(half + 4.0, 50.0, away) * rise * bumps * ends
	match str(piece["feature"]):
		"cutting":
			h = maxf(h, road + CUTTING * smoothstep(half + 1.0, half + 7.0, away) * smoothstep(0.0, 25.0, s) * smoothstep(0.0, 25.0, length - s))
		"tunnel":
			h = maxf(h, road + tunnel_hill(piece, s) * smoothstep(BORE, BORE + 6.5, away))
		"viaduct":
			h -= valley(piece, s) * (1.0 - smoothstep(40.0, SIDE - 2.0, away))
	var river: Dictionary = piece["river"]
	if not river.is_empty():
		var off := absf(lat * float(river["side"]) - float(river["middle"])) if signf(lat) == float(river["side"]) else INF
		if off < float(river["bank"]) + 2.0:
			var depth := lerpf(STREAM_BED, 0.0, smoothstep(float(river["water"]) - 1.5, float(river["bank"]) + 2.0, off))
			h = minf(h, road + depth * river_flow(piece, s))
	var stream := float(piece["stream"])
	if stream >= 0.0 and not WET.has(way):
		var d := absf(s - stream)
		if d < STREAM["bank"] + 2.0:
			var dip := lerpf(STREAM_BED, 0.0, smoothstep(STREAM["water"] - 1.0, STREAM["bank"] + 2.0, d))
			if away < ROAD_WIDTH:
				dip = lerpf(STREAM_BED, 0.0, smoothstep(STREAM["water"] + 0.2, STREAM["water"] + 0.7, d))
			h = minf(h, road + dip)
	var water := water_at(piece, s)
	if water > 0.0:
		if is_sea(piece):
			var bed := SEA_BED
			for island in piece["islands"]:
				var d := Vector2(s - float(island["s"]), lat - float(island["lat"])).length() / float(island["r"])
				if d < 1.0:
					bed = maxf(bed, lerpf(SEA_BED, float(island["h"]), smoothstep(1.0, 0.35, d)) + (Terrain.noise(Vector2(s, lat) * 0.2) - 0.5) * 0.8)
			h = lerpf(h, bed, water)
		else:
			var depth := lerpf(RIVER_BED, 0.0, smoothstep(CHANNEL["water"] - 1.5, CHANNEL["bank"] + 2.0, away))
			h = minf(h, road + depth * water)
			if piece["feature"] == "bridge" and absf(s - stream) < 7.0 and away > CHANNEL["water"]:
				# The banks rise to meet the bridge's ends.
				h = maxf(h, lerpf(h, road + BRIDGE_DECK, smoothstep(7.0, 3.0, absf(s - stream))))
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
