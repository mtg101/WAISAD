extends Node3D
# gdlint: disable=max-line-length
## The traveller's ride through scenes drawn from the language: each narration's scene is drawn
## where the last one's way ends, facing on, and the camera rides along the ways in turn. Still
## travelling and nothing more said, the way goes on (the last scene's ground and way, nothing
## else); stopped, the traveller brakes to a halt at the way's end and waits for what's said next.
##
##   ride.designs = the_designs     # {words: design}, shared with whoever asks for them
##   ride.add(answer)               # draws it on the end of the way: the scene's node
##   ride.redraw(scene)             # its things drawn again, with the designs there are now
##
## Only geometry here: what anything is stays the drawer's key to its design.

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

const SPEED := 10.0
const BRAKE := 2.0
const EYE := 2.4
const LOOK_AHEAD := 16.0
## Stopped, the traveller looks at the ground this far ahead (from EYE up, about 17° down).
const STOPPED_LOOK := 8.0
## Less than this much way left and nothing new said: the way goes on by GOES_ON metres.
const LEFT := 40.0
const GOES_ON := 50.0
## Scenes kept behind the one the traveller's in.
const KEEP_BEHIND := 3
const STILL_TRAVELLING := "still travelling"

var camera := Camera3D.new()
## How far along the whole way the traveller is, and the way so far (global points every STEP).
var along := 0.0
var path: Array = []
var stop_at := INF
var world_seed := 1
var designs := {}
## The scenes on the way, oldest first: {node, answer, start (distance along), filler, seed}.
var scenes: Array = []

var _end := Vector3.ZERO
var _heading := 0.0
var _speed := SPEED
var _added := 0


func _ready() -> void:
	camera.fov = 70.0
	camera.far = 4000.0
	add_child(camera)
	path = [Vector3.ZERO]


## Draws the answer's scene on the end of the way, and rides on into it.
func add(answer: Dictionary, filler := false) -> Node3D:
	_added += 1
	if not filler and not scenes.is_empty():
		answer = carried(scenes[-1]["answer"], answer)
	var node := SceneDrawer.draw(answer, designs, world_seed + _added)
	node.position = _end
	node.rotation.y = -deg_to_rad(_heading)
	if not scenes.is_empty():
		_hide(scenes[-1]["node"], "Ahead")  # this scene says what lies ahead now
		_hide(node, "Behind")
		for older in scenes:
			var light: Node = older["node"].get_node_or_null("Light")
			if light != null:
				light.queue_free()  # one sky: the newest's
	add_child(node)
	var start := (path.size() - 1) * SceneDrawer.STEP
	var way: Dictionary = node.get_meta("way")
	var points: Array = way["points"]
	for i in range(1, points.size()):
		path.append(node.to_global(points[i]))
	_end = node.to_global(points[-1])
	_heading += float(way["headings"][-1])
	scenes.append({"node": node, "answer": answer, "start": start, "filler": filler, "seed": world_seed + _added})
	stop_at = INF if str(answer.get("ends", STILL_TRAVELLING)) == STILL_TRAVELLING or filler else (path.size() - 1) * SceneDrawer.STEP
	RunLog.write("scene", {"filler": filler, "way_m": (points.size() - 1) * SceneDrawer.STEP, "things": answer.get("things", []).size(),
		"stops": stop_at < INF, "at": [snappedf(_end.x, 0.1), snappedf(_end.z, 0.1)]})
	_forget_behind()
	return node


## The answer with the ground beside the way carried on from the last scene's, where it says
## nothing of that side: what was there is still there till something's said of it.
static func carried(last: Dictionary, answer: Dictionary) -> Dictionary:
	var grounds: Array = answer.get("ground", []) if answer.get("ground", []) is Array else []
	var said := {}
	for g in grounds:
		if g is Dictionary:
			said[str(g.get("where", ""))] = true
	if said.has("everywhere"):
		return answer
	var before := {}
	for g in last.get("ground", []):
		if g is Dictionary:
			before[str(g.get("where", ""))] = g
	var kept := []
	for side in ["left", "right"]:
		if said.has(side):
			continue
		var was: Dictionary = before.get(side, before.get("everywhere", {}))
		if not was.is_empty():
			var g: Dictionary = was.duplicate(true)
			g["where"] = side
			g["stretch"] = -1
			kept.append(g)
	if kept.is_empty():
		return answer
	var out := answer.duplicate()
	out["ground"] = kept + grounds  # what's said comes after, so it's what's drawn where it's said
	return out


## A scene's things drawn again, with the designs there are now.
func redraw(node: Node3D) -> void:
	for each in scenes:
		if each["node"] == node:
			SceneDrawer.redraw_made(node, each["answer"], designs, each["seed"])


## The scenes still on the way that want a design for these words.
func wanting(words: String) -> Array:
	return scenes.filter(func(each): return SceneDrawer.wanted_designs(each["answer"]).has(words)).map(func(each): return each["node"])


func stopped() -> bool:
	return stop_at < INF and along >= stop_at - 0.05


func way_left() -> float:
	return (path.size() - 1) * SceneDrawer.STEP - along


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if scenes.is_empty():
		return
	if way_left() < LEFT and stop_at == INF:
		_goes_on()
	var wanted := SPEED
	if stop_at < INF:
		wanted = minf(SPEED, sqrt(2.0 * BRAKE * maxf(0.0, stop_at - along)))
	_speed = move_toward(_speed, wanted, BRAKE * 2.0 * delta) if wanted > _speed else wanted
	var end := (path.size() - 1) * SceneDrawer.STEP
	along = minf(along + _speed * delta, end)
	var at := point_at(along) + Vector3.UP * EYE
	# Slowing, the traveller looks nearer and lower, at what's round where they halt.
	var still := clampf(1.0 - _speed / SPEED, 0.0, 1.0)
	var look := lerpf(LOOK_AHEAD, STOPPED_LOOK, still)
	var drop := lerpf(0.4, EYE, still)
	var ahead := point_at(along + look) + Vector3.UP * (EYE - drop)
	if along + look > end:
		var from := maxf(0.0, end - 1.0)
		var on := point_at(from + 1.0) - point_at(from)
		if on.length() < 0.01:
			on = Vector3(cos(deg_to_rad(_heading)), 0.0, sin(deg_to_rad(_heading)))
		ahead = at + on.normalized() * look - Vector3.UP * drop
	camera.look_at_from_position(at, ahead)


## The point d metres along the whole way.
func point_at(d: float) -> Vector3:
	if path.size() < 2:
		return path[0] if not path.is_empty() else Vector3.ZERO
	var f := clampf(d / SceneDrawer.STEP, 0.0, path.size() - 1.001)
	var i := int(f)
	return (path[i] as Vector3).lerp(path[i + 1], f - i)


## Nothing more said: the way goes on as the last scene's (its way and ground), with nothing else.
func _goes_on() -> void:
	var last: Dictionary = scenes[-1]["answer"]
	var stretches: Array = last.get("stretches", [])
	var stretch: Dictionary = stretches[-1].duplicate(true) if not stretches.is_empty() and stretches[-1] is Dictionary else {}
	stretch.merge({"way_width_m": 4.0}, false)
	stretch["length_m"] = GOES_ON
	stretch["turn_deg"] = 0.0
	stretch["climb_m"] = 0.0
	var grounds := []
	for ground in last.get("ground", []):
		if ground is Dictionary:
			var g: Dictionary = ground.duplicate(true)
			g["stretch"] = -1
			grounds.append(g)
	var answer := {"ends": STILL_TRAVELLING, "stretches": [stretch], "ground": grounds, "things": [], "particles": last.get("particles", []), "light": last.get("light", {})}
	add(answer, true)


func _hide(node: Node3D, part: String) -> void:
	var ground := node.get_node_or_null("Ground")
	if ground != null and ground.get_node_or_null(part) != null:
		(ground.get_node(part) as Node3D).visible = false


## Scenes long passed are let go: all but the one the traveller's in and KEEP_BEHIND before it.
func _forget_behind() -> void:
	var current := 0
	for i in scenes.size():
		if scenes[i]["start"] <= along:
			current = i
	while current > KEEP_BEHIND:
		var old: Dictionary = scenes.pop_front()
		(old["node"] as Node3D).queue_free()
		current -= 1
