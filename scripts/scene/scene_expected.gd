extends Node
# gdlint: disable=max-line-length
## What's expected filled in (from expected draft 10, tools/expected_drafts/e10.py): what anyone would expect round a scene that
## wasn't said (a village's other houses, a wood's undergrowth, what people have left mid-job, small life going about, lanes, forks,
## crossroads and brooks meeting the road), asked of the
## storyteller after the scene's own reading, with the narration and a short account of what was
## drawn. Kept apart from the reading (the measured prompt stays as it is) and it only adds: other
## things in the language's own thing, scatter on the ground beside the way, and side ways (drawn by
## the drawer). Golden rules 3 and 4: the model says what's there, in its own words; this only asks
## and merges, never a list of what goes where.
##
## A child of the game. It waits until the newest said scene is settled (nothing being read, no
## second look still to come) so the player never waits on it, asks on its own Ollama, and stops
## asking the moment a new narration's read (asked again after). Logged: `expected`.

## The language's lamps in windows (draft 46), left out of the things expected (`tools/expected_drafts/e10.py` too).
const LAMPS_LEFT_OUT := ["gives_light", "light_colour"]  # list-check: not content (the answer's field names)
const RunLog = preload("res://scripts/util/run_log.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const Language = preload("res://scripts/narration/language.gd")

const TITLE := "expected"
const ASK := """A player narrates a journey and a game builds what they say. A narration says only what's worth saying; the rest anyone would expect is left unsaid. Below is a narration and what the game drew for it. Say what else anyone would expect to see there that wasn't said, so the scene looks right and full, in one list of things, each saying first which of these it is:
- left at work: wherever people live or work, one or two things that show someone in the middle of a job, beside what the job is on: a woodpile half split with the axe in the block by a mountain hut, a ladder against an orchard tree with a full basket under it, a half-painted boat on trestles with a paint pot by it, a hide stretched on a frame outside a tent. Never a signboard or a notice: what's left mid-job. None in wild country.
- life: a few small living things going about, only what belongs there, each moving as it does (never still): pigeons going round over a square, a cat crossing a yard, goats wandering across a hillside, a heron flying off a pond.
- another kind of thing: other kinds of thing, not more of what's drawn: a town with a castle has streets of houses, a market cross, a horse trough; a beech wood has holly, brambles and saplings of other kinds under the beeches, a fallen bough; a railway station has a signal, a water tower, benches.
- side ways: wherever people live or farm, other ways meet the road now and then, each its own kind: one crosses it (side both: a crossroads, a stream under a bridge), one bears off at a slant (a fork), one joins from a side (a drove road, a sunken lane), and water is a way too (a ditch, a brook, a mill race). A village or town has its streets meeting the road. Give one or two along the way; none in wild country, where nobody goes. Its angle is how far it turns from the way ahead, always from 10 to 170, whichever side it goes: a crossroads 90, a fork 25, never 0 (that runs along the road) and never below 0.
- what's scattered on the ground, if it's not there yet.
Never anything the narration rules out: "empty", "lone", "nothing else" or "nothing but" mean nothing more is there. Nothing already drawn, nothing far-fetched: only the ordinary and expected. Sizes in metres, colours as #rrggbb.

The answer's fields:
{guide}

Narration: "{narration}"
What's drawn: {drawn}
"""

var game: Node
var backend: Node
## The scene being asked about (its node), or null.
var asking: Node3D = null
var _stopped := false


func _ready() -> void:
	game = get_parent()
	backend = FakeBackend.new() if game.get("backend") is FakeBackend else game._ollama()
	add_child(backend)


func _process(_delta: float) -> void:
	if asking != null:
		if game.reading and not _stopped:
			_stopped = true
			backend.stop()  # what's said comes first: asked again once it's read
		return
	var ride: Node = game.get("ride")
	if ride == null or game.reading or not game.get("_waiting").is_empty() or game._unsure():
		return
	var i: int = ride.newest_said()
	if i < 0 or ride.scenes[i]["answer"].has("expected") or game.get("_story").is_empty():
		return
	ask_about(ride.scenes[i]["node"], str(game.get("_story")[-1]), ride.scenes[i]["answer"])


## Asks what's expected round a scene, and merges it in where the scene is.
func ask_about(node: Node3D, narration: String, answer: Dictionary) -> void:
	asking = node
	_stopped = false
	var started := Time.get_ticks_msec()
	var reply: Dictionary = await backend.ask_json([{"role": "user", "content": prompt(narration, answer)}], schema())  # list-check: not content (a chat message's keys)
	asking = null
	if _stopped or not is_instance_valid(node):
		return  # stopped for a new narration, or the scene's gone: asked again when it's the newest
	var parsed = JSON.parse_string(str(reply.get("text", ""))) if reply.get("ok", false) else null
	var extra: Dictionary = parsed if parsed is Dictionary else {}
	var ride: Node = game.get("ride")
	var better := merged(answer, extra)
	RunLog.write("expected", {"said": narration, "ok": reply.get("ok", false), "error": str(reply.get("error", "")), "ms": Time.get_ticks_msec() - started,
		"things": better["expected"]["things"], "sizes": _dicts(extra.get("things", [])).map(func(t: Dictionary) -> Variant: return t.get("size_m", [])),
		"scatter": better["expected"]["scatter"], "side_ways": better["expected"]["side_ways"]})
	var added: Dictionary = better["expected"]
	if added["things"].is_empty() and added["scatter"].is_empty() and added["side_ways"].is_empty():
		for each in ride.scenes.filter(func(s: Dictionary) -> bool: return s["node"] == node):
			each["answer"]["expected"] = added  # nothing to add: drawn as it is, and not asked again
		return
	game._want(better, narration)  # its new things designed and made like any other; first, so what's kept is drawn as it is (shaped, made) at once
	var said: Dictionary = ride.correct(node, better)
	if said.get("corrected", false):
		if game.get("world") != null:
			game.world.keep_expected(better)  # kept with the place: drawn at once on a reopen or a return
		_log_side_ways(ride)


## Where each side way was drawn, and the camera then (side ways weren't seen in the first playtest).
func _log_side_ways(ride: Node) -> void:
	var strips := []
	for scene in ride.scenes:
		if is_instance_valid(scene["node"]):
			for strip in (scene["node"] as Node3D).find_children("SideWay*", "MeshInstance3D", false, false):
				var at: Vector3 = (strip as Node3D).global_position
				strips.append([snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1)])
	var eye: Vector3 = ride.camera.global_position
	RunLog.write("side_ways_drawn", {"at": strips, "camera": [snappedf(eye.x, 0.1), snappedf(eye.y, 0.1), snappedf(eye.z, 0.1)]})


## The ask: the narration and what was drawn for it.
static func prompt(narration: String, answer: Dictionary) -> String:
	return ASK.format({"guide": "\n".join(PackedStringArray(Language.guide(schema()))), "narration": narration, "drawn": drawn(answer)})


## The answer's fields: things (the language's own thing, each saying first which ask it answers), scatter, side ways.
static func schema() -> Dictionary:
	var scatter := {"type": "object", "description": "something many of lie scattered on the ground",
		"properties": {"where": {"type": "string", "enum": ["everywhere", "left", "right", "around the place"]},  # list-check: not content (the language's primitives: where ground lies)
			"what": {"type": "string"}, "per_100_m2": {"type": "number"},
			"height_m": {"type": "number", "description": "how tall one of them is, in metres, at its real size"}},
		"required": ["where", "what", "per_100_m2", "height_m"]}  # list-check: not content (the answer's field names)
	var thing := Language._thing([])
	for field in LAMPS_LEFT_OUT:  # the lights make every answer longer: asked with draft 46's lamps it fell from 20 to 12 of 28, two running out
		thing["properties"].erase(field)
		thing["required"].erase(field)
	var which := {"type": "string", "enum": ["left at work", "life", "another kind of thing"],  # list-check: not content (the question's own three asks, each thing saying which it answers)
		"description": "which it is: what people have left mid-job (never a signboard; none in wild country), small life going about (moving as it does, never still), or another kind of thing"}
	var props := {"which": which}
	props.merge(thing["properties"])
	thing["properties"] = props
	thing["required"] = ["which"] + thing["required"]
	return {"title": TITLE, "type": "object", "properties": {
		"things": {"type": "array", "items": thing, "description": "what anyone would expect there, not said and not drawn: left at work and life first, then other kinds of thing"},
		"scatter": {"type": "array", "items": scatter},
		"side_ways": {"type": "array", "items": Language._side_way()}},
		"required": ["things", "scatter", "side_ways"]}  # list-check: not content (the answer's field names)


## What was drawn, in short: the way, the ground (and what's scattered on it), the things and where.
static func drawn(answer: Dictionary) -> String:
	var ways := []
	for s in _dicts(answer.get("stretches", [])):
		ways.append("%s %dm" % [str(_dict(s.get("way", {})).get("what", "a way")), int(float(s.get("length_m", 0)))])
	var grounds := []
	for g in _dicts(answer.get("ground", [])):
		var lying := ""
		for sc in _dicts(g.get("scatter", [])):
			lying += ", with %s scattered" % str(sc.get("what", ""))
		grounds.append("%s (%s)%s" % [str(_dict(g.get("surface", {})).get("what", "")), str(g.get("where", "")), lying])
	var things := []
	for t in _dicts(answer.get("things", [])):
		var at := _dict(t.get("at", {}))
		var bearing := float(at.get("bearing_deg", 0.0))
		things.append("%s%s at %dm along stretch %d, %s, %dm off" % [str(t.get("what", "")), (" x%d" % int(t.get("count", 1))) if int(t.get("count", 1)) > 1 else "",
			int(float(at.get("along_m", 0))), int(float(at.get("stretch", 0))), "right" if bearing > 15.0 else ("left" if bearing < -15.0 else "ahead"), int(float(at.get("distance_m", 0)))])
	return "the way: %s; the ground: %s; things: %s; the traveller ends %s." % [", then ".join(PackedStringArray(ways)) if not ways.is_empty() else "none",
		"; ".join(PackedStringArray(grounds)) if not grounds.is_empty() else "none", "; ".join(PackedStringArray(things)) if not things.is_empty() else "none", str(answer.get("ends", ""))]


## The answer with what's expected added: the things after its own, each scatter on the ground on its
## side (where it says everywhere, on every stretch of ground), the side ways; and "expected", what was
## added (so it's asked once).
static func merged(answer: Dictionary, extra: Dictionary) -> Dictionary:
	var out := answer.duplicate(true)
	var things := _dicts(extra.get("things", []))
	out["things"] = _dicts(out.get("things", [])) + things
	var scattered := []
	var grounds := _dicts(out.get("ground", []))
	for sc in _dicts(extra.get("scatter", [])):
		var where := str(sc.get("where", ""))
		for g in grounds:
			if where == "everywhere" or str(g.get("where", "")) == where:
				g["scatter"] = _dicts(g.get("scatter", [])) + [{"what": sc.get("what", ""), "per_100_m2": sc.get("per_100_m2", 0), "height_m": sc.get("height_m", 0)}]
				if not scattered.has(str(sc.get("what", ""))):
					scattered.append(str(sc.get("what", "")))
	out["ground"] = grounds
	out["side_ways"] = _dicts(out.get("side_ways", [])) + _dicts(extra.get("side_ways", []))
	out["expected"] = {"things": things.map(func(t: Dictionary) -> String: return str(t.get("what", ""))), "scatter": scattered,
		"side_ways": _dicts(extra.get("side_ways", [])).map(func(s: Dictionary) -> String: return str(s.get("what", "")))}
	return out


static func _dict(x: Variant) -> Dictionary:
	return x if x is Dictionary else {}


static func _dicts(x: Variant) -> Array:
	return (x as Array).filter(func(e: Variant) -> bool: return e is Dictionary) if x is Array else []
