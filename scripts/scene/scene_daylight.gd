extends Node
# gdlint: disable=max-line-length
## The light moves on, and a clock (Russell, 22 Dec: the last of "the world going on while you look
## round"; then: the sun moves, so time passes, and a narration still sets it). Each said answer's
## light sets the clock (`hour_of`: its sun's height and which way it's going, draft 46's `sun_going`,
## on a day whose sun climbs to NOON_DEG at noon and is as far below at midnight), and from there time
## goes on by itself, an hour every HOUR_S seconds, travelling or stopped; the sun is where the clock
## says (`light_at`), and the sky, the sun's light and the dark are drawn again from it as the drawer
## draws any light, on the newest scene, said or more of the same. The next narration is told the time
## as it's got to (`Language.time_told`), and its answer's light sets the clock again ("night falls":
## a night clock). The clock in words (`clock`: "about 6 in the evening") goes in the game's state for
## the map to show. An answer with no `sun_going` (before draft 46) keeps its light and has no clock:
## nothing here guesses which way the sun goes. A child of the game; the lamps in windows (SceneLamps)
## and the far-off skyline (SceneHorizon) are its children, told how high the sun is.

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const SceneRide = preload("res://scripts/scene/scene_ride.gd")
const Language = preload("res://scripts/narration/language.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneLamps = preload("res://scripts/scene/scene_lamps.gd")
const SceneHorizon = preload("res://scripts/scene/scene_horizon.gd")
## How long an hour on the clock takes (seconds): 4 minutes, so a stay shows the sun move (about 4
## degrees a minute near the horizon; the real sun's is 15 an hour).
const HOUR_S := 240.0
## How high the sun is at noon, and as far below at midnight (degrees).
const NOON_DEG := 60.0
## The light's drawn again each time the sun's moved this far (degrees): small steps, not a jump; and
## not at all while it's deeper than DEEP_DEG (night, the same dark).
const STEP_DEG := 0.25
const DEEP_DEG := -20.0

var game: Node
var ride: SceneRide
## The lamps in windows (signs of people), lit as the sun goes down: told how high it is now.
var lamps := SceneLamps.new()
## What's seen far off, as silhouettes, darkened as the sun goes down: told how high it is now.
var horizon := SceneHorizon.new()
## Hours gone on the clock since the newest said answer's light.
var hours := 0.0
## The newest said scene's node the clock was set by, the newest scene's whose light it last drew,
## and the sun's height it drew.
var _said: Node = null
var _scene: Node = null
var _drawn := INF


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
	var newest_said: int = ride.newest_said()
	if newest_said < 0:
		return
	var said: Dictionary = ride.scenes[newest_said]
	if said["node"] != _said:
		_said = said["node"]  # a new answer, or one put right: its light sets the clock
		hours = 0.0
		_drawn = INF
	var light: Dictionary = said["answer"].get("light", {}) if said["answer"].get("light", {}) is Dictionary else {}
	var start := hour_of(light)
	if start < 0.0:
		lamps.sun = SceneDrawer._num(light.get("sun_height_deg", 40.0))  # no way said: no clock, the light as it is
		horizon.sun = lamps.sun
		_say_clock("")
		return
	hours += delta / HOUR_S
	var now := light_at(light, start + hours)
	var sun := float(now["sun_height_deg"])
	lamps.sun = sun
	horizon.sun = sun
	_say_clock(clock(start + hours))
	var newest: Dictionary = ride.scenes[-1]
	var deep := sun < DEEP_DEG and _drawn < DEEP_DEG
	if newest["node"] != _scene or (absf(sun - _drawn) >= STEP_DEG and not deep):
		_scene = newest["node"]
		var was := _drawn
		_drawn = sun
		draw(newest, now, was)


## The clock's hour (0 to 24) a light's sun says: its height on the way up before noon or down after
## it; -1 if it doesn't say which way it's going.
static func hour_of(light: Dictionary) -> float:
	var way := str(light.get("sun_going", ""))
	if way != Language.CLIMBING and way != Language.GOING_DOWN:
		return -1.0
	var from_six := asin(clampf(SceneDrawer._num(light.get("sun_height_deg", 40.0)) / NOON_DEG, -1.0, 1.0)) * 12.0 / PI
	return 6.0 + from_six if way == Language.CLIMBING else 18.0 - from_six


## A light at an hour on the clock: the answer's, its sun where the clock puts it and going the way it
## goes then (climbing from midnight to noon).
static func light_at(light: Dictionary, hour: float) -> Dictionary:
	var h := fposmod(hour, 24.0)
	var out := light.duplicate()
	out["sun_height_deg"] = NOON_DEG * sin((h - 6.0) * PI / 12.0)
	out["sun_going"] = Language.CLIMBING if h < 12.0 else Language.GOING_DOWN
	return out


## The clock in words, to the nearest hour: "about noon", "about 6 in the evening".
static func clock(hour: float) -> String:
	var h := posmod(int(round(hour)), 24)
	if h == 0:
		return "about midnight"
	if h == 12:
		return "about noon"
	var on_face := h if h < 12 else h - 12
	var part := "in the night" if h < 5 else "in the morning" if h < 12 else "in the afternoon" if h < 18 else "in the evening" if h < 22 else "at night"
	return "about %d %s" % [on_face, part]


func _say_clock(words: String) -> void:
	if game.get("state") is Dictionary:
		if words == "":
			game.state.erase("clock")
		else:
			game.state["clock"] = words


## The newest scene's light drawn again as the clock has it now, and the time told on.
func draw(newest: Dictionary, now: Dictionary, was: float) -> void:
	var node: Node3D = newest["node"]
	var old := node.get_node_or_null("Light")
	if old == null:
		return
	var fresh := SceneDrawer._light(now, _land(node, newest["answer"]))
	node.remove_child(old)
	old.queue_free()
	node.add_child(fresh)
	if game.get("state") is Dictionary:
		game.state["time_of_day"] = Language.time_told(now)
	if was < INF and floorf(was) == floorf(float(now["sun_height_deg"])):
		return  # logged once a degree
	RunLog.write("light_moved", {"sun_height_deg": snappedf(now["sun_height_deg"], 0.1), "going": str(now.get("sun_going", "")), "clock": str(game.state.get("clock", "")) if game.get("state") is Dictionary else ""})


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
