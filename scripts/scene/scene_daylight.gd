extends Node
# gdlint: disable=max-line-length
## The light moves on while the traveller stays (Russell, 22 Dec: the last of "the world going on
## while you look round"). Stopped at a place, the sun goes on the way the storyteller said it was
## going (the light's `sun_going`, draft 46: climbing or going down), RATE_DEG_S degrees a second, and
## the sky, the sun's light and the dark are drawn again from it as the drawer draws any light; the
## next narration is told the time as it's got to (`Language.time_told`), and its answer's light takes over. An
## answer with no `sun_going` (before draft 46) keeps its light as it is: nothing here guesses which way
## the sun goes. Stopping between climbing to MOST_DEG and going down to LEAST_DEG (deep night).
## A child of the game; reads the ride's newest scene, and puts its Light node back drawn anew; the
## lamps in windows (SceneLamps) and the far-off skyline (SceneHorizon) are its children, told how high the sun is.

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const SceneRide = preload("res://scripts/scene/scene_ride.gd")
const Language = preload("res://scripts/narration/language.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneLamps = preload("res://scripts/scene/scene_lamps.gd")
const SceneHorizon = preload("res://scripts/scene/scene_horizon.gd")
## How fast the sun goes (degrees a second): about 4 degrees a minute, so a stay of a few minutes
## shows it (the real sun's is 15 an hour).
const RATE_DEG_S := 1.0 / 15.0
## The light's drawn again each time it's moved this far (degrees): small steps, not a jump.
const STEP_DEG := 0.25
const MOST_DEG := 60.0
const LEAST_DEG := -20.0

var game: Node
var ride: SceneRide
## The lamps in windows (signs of people), lit as the sun goes down: told how high it is now.
var lamps := SceneLamps.new()
## What's seen far off, as silhouettes, darkened as the sun goes down: told how high it is now.
var horizon := SceneHorizon.new()
## How far the sun's gone since the newest answer's light (degrees, less than 0 lower).
var moved := 0.0
## The newest scene's node it's moving the light of, and the last it drew.
var _scene: Node = null
var _drawn := 0.0


func _ready() -> void:
	game = get_parent()
	if ride == null and game.get("ride") is SceneRide:
		ride = game.ride
	lamps.ride = ride
	add_child(lamps)
	horizon.ride = ride
	add_child(horizon)


func _process(delta: float) -> void:
	if ride == null or ride.scenes.is_empty():
		return
	var newest: Dictionary = ride.scenes[-1]
	if newest["node"] != _scene:
		_scene = newest["node"]  # a new answer, or one put right: its own light
		moved = 0.0
		_drawn = 0.0
	var light: Dictionary = newest["answer"].get("light", {}) if newest["answer"].get("light", {}) is Dictionary else {}
	lamps.sun = SceneDrawer._num(light.get("sun_height_deg", 40.0)) + moved
	horizon.sun = lamps.sun
	if not ride.stopped():
		return
	moved = going(light, moved, delta)
	if absf(moved - _drawn) >= STEP_DEG:
		_drawn = moved
		draw(newest, light)


## How far the sun's gone after delta more seconds, the way the light says it's going; none if it
## doesn't say, and never past MOST_DEG or LEAST_DEG.
static func going(light: Dictionary, so_far: float, delta: float) -> float:
	var way := str(light.get("sun_going", ""))
	if way != Language.CLIMBING and way != Language.GOING_DOWN:
		return so_far
	var sun := SceneDrawer._num(light.get("sun_height_deg", 40.0))
	var by := RATE_DEG_S * delta * (1.0 if way == Language.CLIMBING else -1.0)
	return clampf(sun + so_far + by, minf(sun, LEAST_DEG), maxf(sun, MOST_DEG)) - sun


## The light as it's got to: the answer's, its sun moved on.
static func moved_on(light: Dictionary, by: float) -> Dictionary:
	var out := light.duplicate()
	out["sun_height_deg"] = SceneDrawer._num(light.get("sun_height_deg", 40.0)) + by
	return out


## The newest scene's light drawn again with the sun moved on, and the time told on.
func draw(newest: Dictionary, light: Dictionary) -> void:
	var node: Node3D = newest["node"]
	var old := node.get_node_or_null("Light")
	if old == null:
		return
	var now := moved_on(light, moved)
	var fresh := SceneDrawer._light(now, _land(node, newest["answer"]))
	node.remove_child(old)
	old.queue_free()
	node.add_child(fresh)
	if game.get("state") is Dictionary:
		game.state["time_of_day"] = Language.time_told(now)
	if floorf(moved) == floorf(moved - signf(moved) * STEP_DEG):
		return  # logged once a degree
	RunLog.write("light_moved", {"sun_height_deg": snappedf(now["sun_height_deg"], 0.1), "going": str(light.get("sun_going", ""))})


## The land far off, as the drawer colours it: the ground just past where the way ends.
static func _land(node: Node3D, answer: Dictionary) -> Color:
	var way: Dictionary = node.get_meta("way", {})
	var points: Array = way.get("points", [])
	if points.is_empty():
		return SceneDrawer.UNSAID
	var end_h := deg_to_rad(float(way["headings"][-1]))
	var beyond: Vector3 = points[-1] + Vector3(cos(end_h), 0.0, sin(end_h)) * SceneDrawer.STEP * 3.0
	var far := SceneDrawer._dict(SceneDrawer.ground_at(beyond, SceneDrawer._dicts(answer.get("ground", [])), way).get("surface", {}))
	return SceneDrawer._colour(far.get("colour", ""), SceneDrawer.UNSAID)
