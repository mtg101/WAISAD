extends RefCounted
# gdlint: disable=max-line-length
## The way ahead, as data: a journey is a chain of pieces, each one of the spec's segments (a
## straight, a bend, a hill crest, a crossroads, a bridge, a tunnel, a fog bank, open water) or
## filler when nothing's been said. Each piece carries on from where the last one ended, in the
## direction it was heading. Everything is numbers, so tests can check it and the same seed gives
## the same way.
##
## A bend, fork or turn goes the way the spec's segment says ("side": left or right), or either.
## A fork and a turn are junctions: the way runs straight to the junction and then curves off, and
## the way not taken is a road of its own running off to the ground's edge ("branches"): at a fork,
## off to the other side; at a turn, straight on (and at a crossroads turned at, the lane to the
## other side as well). A turn is as tight as the ground allows: the strip of ground either side of
## the way can't curve tighter than it is wide.
##
## The way has a level (M8): 0 is the lie of the land, where the places, the rivers and the sea
## are. Uphill raises it and downhill lowers it, and it stays there; a valley dips down and up the
## other side; filler eases it back towards 0. The ground away from the way slopes back to the land
## (`level_away`), so up high the way's on a ridge looking down, and down low it's between valley
## sides. A piece that has to be at the land's level (on the water, changing the way of travelling,
## hiding a place) gets there first: `needs_level()` says so, `levelling()` makes the piece that
## does it, and `concealing()` ends at 0 itself. A hill crest's rise is on top of the level and
## takes its ground with it, as before.
##
## Each piece has a mode, the way of travelling (M7):
## - road: by carriage. Bends, forks, turns, hill crests, crossroads, a bridge over a stream; a
##   river alongside. (By water and rail, a fork or a turn is a bend that way.)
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
const LENGTH := {"straight": 70.0, "bend": 80.0, "fork": 110.0, "turn": 110.0, "hill_crest": 110.0, "uphill": 110.0, "downhill": 110.0, "valley": 140.0, "crossroads": 70.0, "bridge": 70.0, "fog_bank": 80.0,
	"cutting": 90.0, "tunnel": 110.0, "viaduct": 90.0, "landing": 50.0, "halt": 50.0}
## What the spec's features become in each mode (those not listed stay as they are).
const AS := {
	"road": {"open_water": "straight"},
	"river": {"hill_crest": "bend", "crossroads": "straight", "tunnel": "bend", "open_water": "straight", "fork": "bend", "turn": "bend", "uphill": "straight", "downhill": "straight", "valley": "bend"},
	"rail": {"hill_crest": "cutting", "bridge": "viaduct", "open_water": "viaduct", "fork": "bend", "turn": "bend", "valley": "viaduct"},
	"sea": {"hill_crest": "straight", "crossroads": "straight", "bridge": "straight", "tunnel": "straight", "open_water": "straight", "fork": "bend", "turn": "bend", "uphill": "straight", "downhill": "straight", "valley": "straight"},
}
## The kinds of piece each mode has.
const FEATURES := {
	"road": ["straight", "bend", "fork", "turn", "hill_crest", "uphill", "downhill", "valley", "tunnel", "crossroads", "bridge", "fog_bank"],
	"river": ["straight", "bend", "bridge", "fog_bank"],
	"rail": ["straight", "bend", "cutting", "uphill", "downhill", "tunnel", "viaduct", "crossroads", "fog_bank"],
	"sea": ["straight", "bend", "fog_bank"],
}
## How far a bend turns, by mode: [least, most] degrees. A train can't turn sharply.
const BENDS := {"road": [32.0, 50.0], "river": [35.0, 50.0], "rail": [12.0, 22.0], "sea": [10.0, 25.0]}
## The traveller's eye above the way: on the carriage's seat, low in a boat, in a train's seat.
const EYE := {"road": 2.4, "river": 0.95, "rail": 2.3, "sea": 1.2}
## Bends never take the way more than this far from the way it set out, so it can't loop back.
const MAX_HEADING := 50.0
## Nor one the narration turns: a little further, but still never back the way it came.
const SAID_HEADING := 85.0
## How far uphill or downhill takes the way's level, by mode: [least, most] metres (a train climbs
## gently); and the most it can be above or below the land.
const CLIMBS := {"road": [8.0, 12.0], "rail": [4.0, 6.0]}
const MOST_LEVEL := {"road": 16.0, "rail": 8.0}
## How deep a valley dips, at its middle.
const VALLEY_DIP := [8.0, 11.0]
## How far a turn and a fork turn the way: [least, most] degrees. A turn's tightest curve, over
## the 86 m after its junction, is a radius of about 80 m: the ground either side is 70 m wide.
const TURNS := [50.0, 60.0]
const FORKS := [24.0, 32.0]
## How far along a fork or a turn its junction is.
const JUNCTION := 24.0
## The way not taken at a fork: this far off the way's heading, to the other side.
const FORK_OTHER := 40.0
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
	var said: float = {"right": 1.0, "left": -1.0}.get(str(segment.get("side", "")), 0.0)
	# Turning left or right at a crossroads is a turn there, with the lane off to the other side.
	var crossroads: bool = feature == "crossroads" and said != 0.0
	if crossroads:
		feature = "turn"
	var length: float = LENGTH[feature]
	var turn := 0.0
	if feature == "bend":
		turn = _turning(rng.randf_range(BENDS[way][0], BENDS[way][1]), facing, said, rng)
	elif feature == "turn":
		turn = _turning(rng.randf_range(TURNS[0], TURNS[1]), facing, said, rng)
	elif feature == "fork":
		turn = _turning(rng.randf_range(FORKS[0], FORKS[1]), facing, said, rng)
	elif feature == "cutting":
		turn = _cutting_turn(facing, rng)
	var rise := rng.randf_range(5.0, 7.0) if feature == "hill_crest" else 0.0
	# The level: where the last piece left it, then up, down, or (filler) back towards the land.
	var level := 0.0 if last.is_empty() else float(last.get("end_level", 0.0))
	var level_to := level
	if feature == "uphill":
		level_to = minf(level + rng.randf_range(CLIMBS[way][0], CLIMBS[way][1]), MOST_LEVEL[way])
	elif feature == "downhill":
		level_to = maxf(level - rng.randf_range(CLIMBS[way][0], CLIMBS[way][1]), -MOST_LEVEL[way])
	elif segment.is_empty():
		level_to = 0.0 if absf(level) < 2.0 else level * 0.5
	if segment.has("level_to"):
		level_to = float(segment["level_to"])
	if WET.has(way):
		level = 0.0
		level_to = 0.0
	var dip := rng.randf_range(VALLEY_DIP[0], VALLEY_DIP[1]) if feature == "valley" else 0.0
	# Changing mode: from land to water ("embark"), water to land ("ashore"); a platform to or
	# from the railway.
	var change := ""
	if WET.has(way) and not WET.has(from_mode):
		change = "embark"
	elif not WET.has(way) and WET.has(from_mode):
		change = "ashore"
	var platform := way != from_mode and (way == "rail" or from_mode == "rail")
	var junction := JUNCTION if feature == "fork" or feature == "turn" else 0.0
	var points := []
	var heights := []
	var levels := []
	var headings := []
	var p := from
	var count := int(length / STEP)
	for i in count + 1:
		var s := i * STEP
		var h := facing + turn * _turned(s, length, junction)
		points.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01)])
		var at_level := lerpf(level, level_to, smoothstep(0.0, length, s)) - dip * pow(sin(PI * s / length), 2.0)
		levels.append(snappedf(at_level, 0.01))
		heights.append(snappedf(at_level + rise * pow(sin(PI * s / length), 2.0), 0.01))
		headings.append(snappedf(h, 0.01))
		var mid := deg_to_rad(facing + turn * (_turned(s, length, junction) + _turned(s + STEP, length, junction)) / 2.0)
		p += Vector2(cos(mid), sin(mid)) * STEP
	var others := []
	if feature == "turn":
		others = [0.0, -signf(turn) * 90.0] if crossroads else [0.0]
	elif feature == "fork":
		others = [-signf(turn) * FORK_OTHER]
	var piece := {
		"index": index, "feature": feature, "scenery": scenery, "passing": segment.get("passing", []), "made": segment.get("made", []),
		"length": count * STEP, "points": points, "heights": heights, "levels": levels, "end_level": levels[-1], "headings": headings,
		"end": points[-1], "end_heading": headings[-1], "turn": snappedf(turn, 0.01),
		"bumps": [snappedf(rng.randf_range(0, 100), 0.01), snappedf(rng.randf_range(0, 100), 0.01)],
		"stream": count * STEP / 2.0 if feature == "bridge" else -1.0,
		"cross": count * STEP / 2.0 if feature == "crossroads" else -1.0,
		"junction": junction if junction > 0.0 else -1.0,
		"branches": _branches(junction, turn, count * STEP, others, from, facing),
		"river": river,
		"conceals": ["bend", "hill_crest", "fog_bank", "cutting", "tunnel"].has(feature),
		"seed": world_seed, "mood": str(segment.get("mood", "")),
		"mode": way, "from_mode": from_mode, "change": change, "platform": platform,
		"islands": _islands(way, segment.get("passing", []), count * STEP, world_seed, index),
	}
	piece["eyes"] = _eyes(piece)
	return piece


## Whether the next piece, for `segment`, has to start at the land's level and `last` didn't
## leave it there: on the water, or changing the way of travelling.
static func needs_level(last: Dictionary, segment: Dictionary) -> bool:
	if last.is_empty() or absf(float(last.get("end_level", 0.0))) < 0.05:
		return false
	var from_mode := str(last.get("mode", "road"))
	var way := str(segment.get("mode", from_mode))
	return WET.has(way) or way != from_mode


## A piece of plain way, in the last piece's mode, that brings the level back to the land's.
static func levelling(last: Dictionary, world_seed: int, index: int) -> Dictionary:
	return next_piece(last, {"feature": "straight", "scenery": [], "passing": [], "level_to": 0.0, "mode": str(last.get("mode", "road"))}, world_seed, index)


## How much of a piece's turn is done by s: evenly along a bend; along a fork or a turn, none
## before its junction and then evenly to the end.
static func _turned(s: float, length: float, junction: float) -> float:
	return clampf((s - junction) / (length - junction), 0.0, 1.0)


## How far a bend, fork or turn of `size` degrees turns the way. The way the narration said
## (`said`: 1 right, -1 left), unless that would take it back the way it came, when it goes the
## other way; or if it didn't say, either way at first and then back towards the way it set out.
static func _turning(size: float, facing: float, said: float, rng: RandomNumberGenerator) -> float:
	if said == 0.0:
		var side := (1.0 if rng.randf() < 0.5 else -1.0) if absf(facing) < 15.0 else -signf(facing)
		return clampf(facing + side * size, -MAX_HEADING, MAX_HEADING) - facing
	var turn := clampf(facing + said * size, -SAID_HEADING, SAID_HEADING) - facing
	if absf(turn) < size * 0.4:
		turn = clampf(facing - said * size, -SAID_HEADING, SAID_HEADING) - facing
	return turn


## The ways not taken at a junction, each as points every STEP metres from the junction until they
## leave the piece's ground: [[[s, lat, x, z], ...], ...]. Each is a straight road at an angle
## (degrees, as a heading) from the way's heading at the junction: 0 straight on, negative away
## from the turn. After the junction the way curves round a centre `radius` off to the turn's
## side, so a point's s and lat come from its distance and angle round that centre.
static func _branches(junction: float, turn: float, length: float, angles: Array, from: Vector2, facing: float) -> Array:
	if junction <= 0.0 or angles.is_empty() or absf(turn) < 1.0:
		return []
	var side := signf(turn)
	var radius := (length - junction) / deg_to_rad(absf(turn))
	var start := from + Vector2(cos(deg_to_rad(facing)), sin(deg_to_rad(facing))) * junction
	var out := []
	for angle in angles:
		var a := deg_to_rad(float(angle) * side)
		var way := []
		var d := 0.0
		while true:
			# Round the junction, with the turn's side as positive y.
			var q := Vector2(cos(a), sin(a)) * d
			var round_by := atan2(q.x, radius - q.y)
			var s := junction + radius * round_by
			var lat := side * (radius - Vector2(q.x, q.y - radius).length())
			if s > length or absf(lat) > SIDE - 1.0 or round_by < -0.001:
				break
			var world := start + Vector2(cos(deg_to_rad(facing) + side * a), sin(deg_to_rad(facing) + side * a)) * d
			way.append([snappedf(s, 0.01), snappedf(lat, 0.01), snappedf(world.x, 0.01), snappedf(world.y, 0.01)])
			d += STEP
		out.append(way)
	return out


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
	var hide := {"feature": "bend", "scenery": ["woods"], "mode": way, "level_to": 0.0}
	if weather == "fog" or way == "sea":
		hide = {"feature": "fog_bank", "scenery": ["woods"], "mode": way, "level_to": 0.0}
	elif way == "rail":
		hide = {"feature": "tunnel" if rng.randf() < 0.5 else "cutting", "scenery": ["hills"], "mode": way, "level_to": 0.0}
	elif way == "road" and rng.randf() < 0.5:
		hide = {"feature": "hill_crest", "scenery": ["hills"], "mode": way, "level_to": 0.0}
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
		"level": lerpf(float(piece.get("levels", piece["heights"])[i]), float(piece.get("levels", piece["heights"])[i + 1]), t),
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
	# Away from the way, the ground slopes back to the land's level (a ridge up high, a valley's
	# sides down low).
	var h := road - level_away(piece, s, away) + smoothstep(half + 4.0, 50.0, away) * rise * bumps * ends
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


## How far the ground at `away` from the way comes back towards the land's level, from the way's
## level at s: none by the way, all of it at the ground's edge.
static func level_away(piece: Dictionary, s: float, away: float) -> float:
	var level := float(along(piece, s)["level"])
	if absf(level) < 0.01:
		return 0.0
	return level * smoothstep(HALF[str(piece.get("mode", "road"))] + 6.0, SIDE - 4.0, away)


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
