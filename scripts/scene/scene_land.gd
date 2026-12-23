extends RefCounted
## The land's shape (the plan's "Land with shape drawn", Russell, 22 and 23 Dec): ground that isn't
## flat, as the storyteller says it. Each ground says how far the land rises from the way to its far
## side (`rise_m`, draft 46; negative falls away), so ground beside the way climbs to a brow or drops
## into a hollow, the way itself stays as it runs, and what stands on the ground (scattered things,
## things, their own patches) stands on the slope. Only the number is drawn: the ground's `lie` (its
## words, "undulating") isn't read by code (golden rule 2).
##
## The land is level for VERGE either side of the way, then rises smoothly to rise_m at the ground's
## far side: ACROSS from the way (the ground's strip, SceneDrawer.MARGIN), or PLACE_ACROSS round
## where the traveller ends (SceneDrawer.PLACE_REACH). Over a scene's first BLEND metres each side
## eases from the rise the scene before left off with on that side (from_before), so a hill doesn't
## end in a cliff where the next scene begins.
##
## How rolling the land is round here (the answer's `swells_m`, draft 49: a world fact, like the weather)
## rolls the land past the verge in gentle swells about that high, SWELL_M apart, laid over the world
## (the scene's place in it, `land_from`'s "at" and "heading") so they run on from one scene into the next.

## Level either side of the way's middle (m): the verge, where the way and its edges lie.
const VERGE := 6.0
## How far a ground beside the way reaches (m), as the drawer's ground strip does (SceneDrawer.MARGIN).
const ACROSS := 160.0
## How far a ground round where the traveller ends reaches (m) (SceneDrawer.PLACE_REACH).
const PLACE_ACROSS := 70.0
## The most the land is drawn rising or falling (m), whatever's said.
const MOST := 400.0
## How far along a scene's way the land eases from the scene before's (m).
const BLEND := 60.0
## About how far apart the land's swells are (m), and how far past the verge they grow to their height.
const SWELL_M := 90.0
const SWELL_IN := 24.0

static var _swells: FastNoiseLite = null


## How far above the way's height at its nearest point the land at v is, on `ground` (one of the
## answer's grounds, as SceneDrawer.ground_at finds it; {} for none). near: the way's nearest point
## to v, if known. Water lies flat (the drawer's own level).
static func rise(v: Vector3, ground: Dictionary, way: Dictionary, near := -1) -> float:
	var points: Array = way["points"]
	if points.is_empty():
		return 0.0
	near = near if near >= 0 else nearest(v, points)
	var p: Vector3 = points[near]
	var across := PLACE_ACROSS if str(ground.get("where", "")) == "around the place" else ACROSS
	var off := Vector2(v.x - p.x, v.z - p.z).length() - VERGE
	var out := _smooth(off / (across - VERGE))  # off the verge and onto the brow
	var from: Dictionary = way.get("land_from", {})
	var swell := _smooth(off / SWELL_IN) * _swell(v, from) if (ground.get("surface", {}) as Dictionary).get("water", false) != true else 0.0
	var here := out * _said(ground) + swell * _height(way.get("swells", 0.0))
	var along := near * float(way.get("step", 2.0))
	if from.is_empty() or along >= BLEND:
		return here
	var h := deg_to_rad(float(way["headings"][near]))
	var side := "right" if (v.x - p.x) * -sin(h) + (v.z - p.z) * cos(h) > 0.0 else "left"
	var was := out * clampf(float(from.get(side, 0.0)), -MOST, MOST) + swell * _height(from.get("swells", 0.0))
	return lerpf(was, here, _smooth(along / BLEND))


## The swells' shape at v (-0.5 to 0.5 or so), laid over the world: v is in the scene's own frame, put
## where the scene is ("at" [x, z] and "heading" in from; none: the scene's frame).
static func _swell(v: Vector3, from: Dictionary) -> float:
	if _swells == null:
		_swells = FastNoiseLite.new()
		_swells.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_swells.frequency = 1.0 / SWELL_M
		_swells.fractal_octaves = 2
	var at = from.get("at", [0.0, 0.0])
	var h := -deg_to_rad(float(from.get("heading", 0.0)))
	var world := Vector2(v.x * cos(h) + v.z * sin(h), -v.x * sin(h) + v.z * cos(h))  # turned as the scene is (its rotation.y)
	if at is Array and at.size() == 2:
		world += Vector2(float(at[0]), float(at[1]))
	return _swells.get_noise_2d(world.x, world.y) * 0.5


## A height said (m), within MOST; 0 if it isn't a number.
static func _height(said) -> float:
	return clampf(float(said), 0.0, MOST) if said is float or said is int else 0.0


## What the land rose to on each side where the last scene ended ({"left", "right"}, m), carried on to
## the answer as "land_from" for the scene that follows it to ease from.
static func from_before(last: Dictionary, answer: Dictionary) -> Dictionary:
	var before := {}
	for g in last.get("ground", []) if last.get("ground", []) is Array else []:
		if g is Dictionary:
			before[str(g.get("where", ""))] = g
	var out := answer.duplicate()
	out["land_from"] = {"swells": _height(last.get("swells_m", 0.0))}
	for side in ["left", "right"]:  # list-check: not content (the language's sides)
		out["land_from"][side] = _said(before.get(side, before.get("everywhere", {})))
	return out


## The answer told where its scene is drawn in the world ([x, z] and its heading), for the swells.
static func placed(answer: Dictionary, at: Vector3, heading: float) -> Dictionary:
	var out := answer.duplicate()
	out["land_from"] = (answer.get("land_from", {}) as Dictionary).merged({"at": [at.x, at.z], "heading": heading}, true)
	return out


## The rise a ground says (m), within MOST; water lies flat, 0.
static func _said(ground: Dictionary) -> float:
	var said = ground.get("rise_m", 0.0)
	var surface = ground.get("surface", {})
	if not (said is float or said is int) or (surface is Dictionary and surface.get("water", false) == true):
		return 0.0
	return clampf(float(said), -MOST, MOST)


static func _smooth(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## The way's point nearest v (on the level).
static func nearest(v: Vector3, points: Array) -> int:
	var best := 0
	var best_d := INF
	for i in points.size():
		var d := Vector2(v.x - points[i].x, v.z - points[i].z).length_squared()
		if d < best_d:
			best_d = d
			best = i
	return best
