extends Node
# gdlint: disable=max-line-length
## North, and a compass (Russell, 22 Dec: a narration went "south", so the world needs a north). The
## storyteller says which way the traveller faces at the end of each narration, as a compass bearing
## (`heading_deg`, draft 46); the world's north is then the way that makes that so, where the said
## scene's way ends (kept in the journey as `north`, radians in the world's own turn, the way headings
## turn: right is more). Each narration's own says it again: nothing here corrects it (golden rule 4).
## From it, the storyteller's told which way they're heading now, in words (state "heading": "north-
## east"), and the map shows N. A child of the map (scene_map.gd), which draws it (`north`).

const RunLog = preload("res://scripts/util/run_log.gd")
## The compass's eight points, in order round from north (the words the storyteller's told).
const POINTS := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]  # list-check: not content (the compass's points)
## How often it looks (s).
const EVERY := 0.5

var game: Node
var _said := -1
var _due := 0.0


func _ready() -> void:
	game = get_parent().game if get_parent().get("game") != null else get_parent()


func _process(delta: float) -> void:
	_due -= delta
	if _due > 0.0:
		return
	_due = EVERY
	step()


## A newly said answer sets north from its heading; the heading now is told the storyteller.
func step() -> void:
	var ride = game.get("ride")
	if ride == null or ride.scenes.is_empty():
		return
	var newest: int = ride.newest_said()
	if newest >= 0 and newest != _said:
		_said = newest
		var said: Dictionary = ride.scenes[newest]
		var heading = said["answer"].get("heading_deg")
		if heading is float or heading is int:
			var at_end := end_angle(said["node"])
			game.world.data["north"] = north_from(at_end, float(heading))
			RunLog.write("north", {"heading_deg": float(heading), "north": snappedf(float(game.world.data["north"]), 0.001)})
	if game.world.data.has("north") and game.get("state") is Dictionary:
		game.state["heading"] = words(bearing(facing_angle(ride), float(game.world.data["north"])))


## Which way north is in the world (radians, as atan2(z, x) turns), from the way's end facing at_end
## and the compass bearing said for it.
static func north_from(at_end: float, heading_deg: float) -> float:
	return wrapf(at_end - deg_to_rad(heading_deg), -PI, PI)


## The compass bearing (degrees, 0 to 360) of a world way (radians) with north where it is.
static func bearing(angle: float, north: float) -> float:
	return fposmod(rad_to_deg(angle - north), 360.0)


## A bearing in the compass's words, to the nearest of its eight points.
static func words(bearing_deg: float) -> String:
	return POINTS[int(round(fposmod(bearing_deg, 360.0) / 45.0)) % POINTS.size()]


## Which way a scene's way faces at its end, in the world (radians, as atan2(z, x)).
static func end_angle(node: Node3D) -> float:
	var way: Dictionary = node.get_meta("way", {})
	var h := deg_to_rad(float(way.get("headings", [0.0])[-1]))
	var dir := node.global_basis * Vector3(cos(h), 0.0, sin(h))
	return atan2(dir.z, dir.x)


## Which way what's ridden faces now, in the world (radians).
static func facing_angle(ride: Node) -> float:
	var ahead: Vector3 = ride.vehicle.global_basis * Vector3.RIGHT  # what's ridden faces along its +x
	return atan2(ahead.z, ahead.x)

