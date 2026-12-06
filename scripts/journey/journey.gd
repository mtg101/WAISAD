extends Node3D
# gdlint: disable=max-line-length
## The journey: the traveller rides along a way (seen from the carriage, a boat or a train's
## window, on rails) that is built ahead of them as they go and taken away behind. Each stretch
## has a mode (road, river, rail, sea: route.gd), and the vehicle round the camera follows it. What the narration says the road does (bends,
## hill crests, a crossroads, a bridge, things passed) is queued and built in order; when nothing's
## been said, the road carries on by itself.
##
## An arrival is built out of sight: laid out on a worker thread, then built a few things a frame,
## all hidden. Only when it's ready does the road get a piece that hides what's after it (a bend in
## woods, a hill crest, a fog bank) with the place beyond; so if the model or the build is slow,
## the journey just goes on longer. As the carriage comes round, the place rises out of the ground,
## nearest first, and the carriage slows and stops where the traveller looks round. By water the
## boat comes in to a landing at the place's edge, and by rail the train to a halt, and the
## traveller goes on into the place on foot; a fog bank (always, at sea) brings its own fog, and
## the place rises inside it, a silhouette first.
##
## Coordinates as route.gd: the road sets out from the origin along +x.

signal arrived(plan: Dictionary)
signal revealing

const Route = preload("res://scripts/journey/route.gd")
const Scenery = preload("res://scripts/journey/scenery.gd")
const Layout = preload("res://scripts/layout/layout.gd")
const Terrain = preload("res://scripts/layout/terrain.gd")
const Footprint = preload("res://scripts/layout/footprint.gd")
const PlaceBuilder = preload("res://scripts/build/place_builder.gd")
const Painterly = preload("res://scripts/look/painterly.gd")
const Vehicles = preload("res://scripts/journey/vehicles.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const OnFoot = preload("res://scripts/journey/on_foot.gd")

## Metres a second (a brisk carriage), and how far ahead the road is built and behind it's kept
## (ahead: it was 130 m, but a piece is added whole once there's less, so there was often 200 m in
## hand, and a place waited behind it all: M8).
const SPEED := 10.0
const AHEAD := 100.0
const BEHIND := 80.0
## Once a place is built and waiting, the traveller hurries along the road that isn't narrated (this
## many times as fast), easing back to the usual speed this far before it comes into view, so the
## reveal isn't rushed. Braking to a stop there, metres a second each second.
const HURRY := 1.7
const EASE_BEFORE := 45.0
const BRAKE := 2.0
## The traveller's eye above the road, on the carriage's seat (other modes: Route.EYE).
const EYE := 2.4
## Milliseconds a frame the building may take.
const BUDGET_MS := 6.0
## How long each thing takes to rise, and the gap between one feature and the next.
const RISE_SECONDS := 1.8
const RISE_GAP := 0.3
## Seconds for the traveller's slow look round, once there.
const LOOK_PERIOD := 48.0
## On the train, how far the traveller looks out of the window (to the right) as it goes.
const WINDOW_TURN := 28.0
## Looking round (a controller's right stick): on rails it's the only freedom there is, so the
## head turns as far as you like and stays where it's left (relative to the vehicle). How fast it
## turns at the stick's edge (degrees a second; slower nearer the middle, for small adjustments),
## how far up or down it can look, and how quickly recentre() brings it back to the way ahead.
const LOOK_TURN := 140.0
const LOOK_TILT := 90.0
const LOOK_MOST_PITCH := 80.0
const LOOK_RECENTRE := 6.0

var catalogue := {}
var world_seed := 1
## The weather now: in fog, places hide behind fog banks.
var weather := "clear"
## Off in tests: the place is laid out straight away instead of on a worker thread.
var threaded := true
var camera: Camera3D
## Which way the traveller's turning their head: x left (-1) to right (1), y up (-1) to down (1),
## as a stick gives it. The game sets it each frame.
var look_input := Vector2.ZERO
## How far along the road the traveller has come, and how fast they're going.
var travelled := 0.0
var speed := SPEED
## Where on the road the traveller stops (INF: they don't).
var stop_at := INF
## "", "laying_out", "building", "ready", "attached", "revealing", "arrived".
var place_state := ""
var place := {}
## Every piece built (what it was, not its points), for tests and the log.
var history: Array = []
## What the traveller rides in, following the way's mode.
var vehicle: Node3D
## Walking round a place on foot, away from the carriage (M10): on_foot.gd.
var on_foot := OnFoot.new(self)

var _path_points := PackedVector3Array()
var _path_dist := PackedFloat32Array()
var _segments: Array = []
var _last_piece := {}
var _index := 0
var _pieces: Array = []
var _work: Array = []
var _rising: Array = []
var _reveal_at := INF
var _reveal_time := 0.0
var _look_time := 0.0
## The traveller's looked round with the stick since arriving: the place's slow sweep stops (it
## felt like the stick drifting: M8).
var _looked := false
var _look := Vector3.ZERO
var _horizon: MeshInstance3D
var _sea_horizon: MeshInstance3D
## Where each mode starts along the path: [[distance, mode]].
var _modes: Array = [[0.0, "road"]]
var _vehicle_mode := ""
## Work on worker threads not yet waited for (it has to be, before the journey goes).
var _tasks: Array[int] = []
## Each narration's journey is numbered (travel() returns it), so how far along it is can be told.
var _said_next := 0
## The way the journey looks (smoothed), and the head turned from it (yaw, pitch in radians).
var _base := Basis.IDENTITY
var _head := Vector2.ZERO
var _recentring := false
var _arrive_mode := ""


## Sets out from the origin along +x, with the first stretch of road built straight away.
func begin(the_catalogue: Dictionary, the_seed: int) -> void:
	catalogue = the_catalogue
	world_seed = the_seed
	Footprint.of(catalogue.get("assets", [{}])[0], 0)  # loads the saved footprints before any thread needs them
	Scenery.GroundCover.prepare()  # the ground's carpet of tufts and pebbles, loaded and painted here, not on a thread
	camera = Camera3D.new()
	camera.name = "Eye"
	camera.fov = 62.0
	camera.far = 2000.0
	add_child(camera)
	_horizon = _make_horizon(Scenery.GROUND["meadow"].darkened(0.12), -0.25, 110.0)
	add_child(_horizon)
	_sea_horizon = _make_horizon(Color(0.16, 0.3, 0.36), Route.WATER_LEVEL - 0.02, 40.0)
	_sea_horizon.visible = false
	add_child(_sea_horizon)
	vehicle = Node3D.new()
	add_child(vehicle)
	_path_points.append(Vector3(0, EYE, 0))
	_path_dist.append(0.0)
	_extend()
	finish_work()
	_place_camera(0.0)


## The narration says the journey goes on (or sets off again): its segments join the queue, by
## `mode` (road, river, rail, sea; "" for each segment's own, or the way's as it is). Returns its
## number, for progress().
func travel(segments: Array, mode := "") -> int:
	if place_state == "arrived":
		depart()
	var said := _said_next
	_said_next += 1
	for segment in segments:
		var each: Dictionary = segment.duplicate()
		if mode != "" and not each.has("mode"):
			each["mode"] = mode
		each["said"] = said
		_segments.append(each)
	return said


## How far along a narrated journey is (its number from travel()): {"state": "queued" (after the
## way already built, "metres" to the end of that), "ahead" ("metres" to its start), "here" (being
## ridden) or "passed"}.
func progress(said: int) -> Dictionary:
	var queued := _segments.any(func(s): return int(s.get("said", -1)) == said)
	var records := _pieces.filter(func(r): return int(r.get("said", -1)) == said)
	if records.is_empty():
		if queued:
			return {"state": "queued", "metres": maxf(0.0, path_length() - travelled)}
		return {"state": "passed"}
	var start := float(records[0]["start"])
	if travelled < start:
		return {"state": "ahead", "metres": start - travelled}
	if queued or travelled <= float(records[-1]["end"]):
		return {"state": "here"}
	return {"state": "passed"}


## How far along the arrival is: {"state": place_state, "metres": to where it comes into view, once
## it's in the way (INF before), "built" and "things": how many of its things are built so far, of
## how many, "type": what it is, "road": metres of road built before it and "after_road": whether that's
## narrated road it waits for (while it's ready)}.
func arrival_progress() -> Dictionary:
	var out := {"state": place_state, "metres": _reveal_at - travelled if place_state == "attached" else INF, "built": 0, "things": 0, "type": "", "road": 0.0}
	if place.has("plan"):
		out["things"] = (place["plan"]["placements"] as Array).size()
		out["built"] = (place.get("things", []) as Array).size()
		out["type"] = str(place["plan"]["type"]).replace("_", " ")
	if place_state == "ready":
		out["road"] = maxf(0.0, path_length() - travelled)
		out["after_road"] = has_road_queued() or _riding_narrated()
	return out


## The way's mode at a distance along the path.
func mode_at(d: float) -> String:
	var out := "road"
	for mark in _modes:
		if float(mark[0]) <= d:
			out = mark[1]
	return out


## The mode the way's in at its far end (what filler and an arrival carry on in).
func mode_ahead() -> String:
	if not _segments.is_empty() and _segments[-1].has("mode"):
		return str(_segments[-1]["mode"])
	return str(_last_piece.get("mode", "road"))


## The narration arrives somewhere: lays it out (with the place's own seed; the world's if it has
## none) and builds it, out of sight. `mode`: how it's reached ("" the way as it is). False if a
## place is already on its way (the traveller has to get there first).
func arrive(spec_place: Dictionary, place_seed := -1, mode := "") -> bool:
	if place_state == "arrived" and on_foot.stroll.away():
		on_foot.walk_back(func(): arrive(spec_place, place_seed, mode))
		return true
	if place_state == "arrived":
		depart()
	if place_state != "":
		return false
	_arrive_mode = mode
	var layout_seed := world_seed if place_seed < 0 else place_seed
	place = {"spec": spec_place, "seed": layout_seed, "started": Time.get_ticks_msec()}
	place_state = "laying_out"
	if threaded:
		_tasks.append(WorkerThreadPool.add_task(func():
			var made := _lay_out_now(spec_place, layout_seed)
			_laid_out.call_deferred(made[0], made[1])))
	else:
		_laid_out.callv(_lay_out_now(spec_place, layout_seed))
	return true


## The plan, and the place's ground (the slow part of building it: thousands of heights), made off
## the main thread: [plan, ground node].
func _lay_out_now(spec_place: Dictionary, layout_seed: int) -> Array:
	var plan := Layout.plan(spec_place, catalogue, layout_seed)
	return [plan, PlaceBuilder.build_ground(plan, false)]


## Leaves the place the traveller's at: the road carries on past it.
func depart() -> void:
	if place_state != "arrived":
		return
	if on_foot.stroll.away():
		on_foot.walk_back(depart)
		return
	place_state = ""
	stop_at = INF
	speed = 0.5
	_pieces.append({"node": place["node"], "end": place["end"], "kind": "place"})
	place = {}
	on_foot.been_to.clear()
	RunLog.write("left_place", {})


## Waits for the work still on worker threads (they use the journey), before it goes.
func _exit_tree() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()


## Runs one frame's worth: building, moving, the reveal, the look round.
func step(delta: float) -> void:
	if not _tasks.is_empty() and WorkerThreadPool.is_task_completed(_tasks[0]):
		WorkerThreadPool.wait_for_task_completion(_tasks.pop_front())
	_do_work(BUDGET_MS)
	on_foot.walk(delta)
	_move(delta)
	_extend()
	_forget_behind()
	_rise(delta)
	_place_camera(delta)


func _process(delta: float) -> void:
	if camera != null:
		step(delta)


## Does all the building that's waiting (at the start, and in tests).
func finish_work() -> void:
	_do_work(INF)


func work_left() -> int:
	return _work.size()


## Where the camera's road is at a distance along it.
func path_point(d: float) -> Vector3:
	if _path_points.size() == 1:
		return _path_points[0]
	var hi := _path_dist.bsearch(d)
	if hi <= 0:
		return _path_points[0]
	if hi >= _path_points.size():
		var last := _path_points.size() - 1
		var dir := (_path_points[last] - _path_points[last - 1]).normalized()
		return _path_points[last] + dir * (d - _path_dist[last])
	var lo := hi - 1
	var t := (d - _path_dist[lo]) / maxf(_path_dist[hi] - _path_dist[lo], 0.0001)
	return _path_points[lo].lerp(_path_points[hi], t)


func path_length() -> float:
	return _path_dist[_path_dist.size() - 1]


## The pieces of road built so far (data), oldest first, for tests and the log.
func pieces() -> Array:
	return _pieces.filter(func(p): return p["kind"] == "piece").map(func(p): return p["piece"])


func _move(delta: float) -> void:
	var target := SPEED
	if hurrying():
		target = SPEED * HURRY
	if stop_at != INF:
		target = minf(target, maxf(sqrt(2.0 * BRAKE * maxf(stop_at - travelled, 0.0)), 0.8))
	speed = move_toward(speed, target, delta * 3.0)
	if stop_at != INF and travelled >= stop_at - 0.05:
		travelled = stop_at
		speed = 0.0
		if place_state == "revealing" or place_state == "attached":
			_finish_reveal()
			place_state = "arrived"
			_look_time = 0.0
			_looked = false
			RunLog.write("arrived", {"type": place["plan"]["type"], "ms_since_narrated": Time.get_ticks_msec() - int(place["started"])})
			arrived.emit(place["plan"])
		return
	travelled += speed * delta
	if place_state == "attached" and travelled >= _reveal_at:
		_start_reveal()


## Whether the traveller's hurrying on to a place that's ready: on road nobody narrated, and not
## yet near where it comes into view.
func hurrying() -> bool:
	if place_state == "ready":
		return not _riding_narrated()
	if place_state == "attached":
		return travelled < _reveal_at - EASE_BEFORE and not _riding_narrated()
	return false


func _riding_narrated() -> bool:
	for record in _pieces:
		if record["kind"] == "piece" and float(record["start"]) <= travelled and travelled < float(record["end"]):
			return int(record.get("said", -1)) >= 0
	return false


## Whether there's narrated road still to be built (it's ridden after the place, if one's in the way).
func has_road_queued() -> bool:
	return not _segments.is_empty()


## Builds road ahead until there's enough; puts a ready place in, behind something that hides it.
func _extend() -> void:
	while path_length() - travelled < AHEAD and stop_at == INF:
		# The place comes after any road already narrated.
		if place_state == "ready" and _segments.is_empty():
			_attach_place()
			return
		# Onto the water, or changing the way of travelling, starts from the land's level.
		if not _segments.is_empty() and Route.needs_level(_last_piece, _segments[0]):
			_add_piece(Route.levelling(_last_piece, world_seed, _index))
			continue
		var segment: Dictionary = _segments.pop_front() if not _segments.is_empty() else {}
		_add_piece(Route.next_piece(_last_piece, segment, world_seed, _index), int(segment.get("said", -1)))


func _add_piece(piece: Dictionary, said := -1) -> void:
	_index += 1
	_last_piece = piece
	var start := path_length()
	var points: Array = piece["points"]
	for i in range(1, points.size()):
		_append_path(Vector3(points[i][0], float(piece["eyes"][i]), points[i][1]))
	_mark_mode(start, str(piece["mode"]))
	history.append({"index": piece["index"], "feature": piece["feature"], "scenery": piece["scenery"], "passing": piece["passing"], "mode": piece["mode"]})
	var record := {"piece": piece, "node": null, "start": start, "end": path_length(), "kind": "piece", "said": said}
	_pieces.append(record)
	# The ground (thousands of heights; a tunnel's or viaduct's stonework) and what stands on it
	# are worked out on a worker thread; then the things are built a few a frame.
	if threaded:
		_tasks.append(WorkerThreadPool.add_task(func():
			var ground := Scenery.build_ground(piece)
			var planned := Scenery.plan(piece, catalogue)
			_ground_ready.call_deferred(record, ground, planned)))
	else:
		_work.append(func(): _ground_ready(record, Scenery.build_ground(piece), Scenery.plan(piece, catalogue)))
	RunLog.write("road", {"said": said, "index": piece["index"], "feature": piece["feature"], "mode": piece["mode"], "scenery": piece["scenery"], "passing": piece["passing"], "at": piece["points"][0]})


## A piece's ground is made: it goes in, and its things are queued to be built.
func _ground_ready(record: Dictionary, node: Node3D, items: Array) -> void:
	if not is_inside_tree():
		node.free()
		return
	Painterly.paint(node)
	add_child(node)
	record["node"] = node
	for k in range(0, items.size(), 6):
		_work.append(func():
			if not is_instance_valid(node):
				return
			for item in items.slice(k, k + 6):
				var thing := Scenery.build_item(item, catalogue, world_seed)
				Painterly.paint(thing)
				node.add_child(thing, true))


func _mark_mode(d: float, mode: String) -> void:
	if str(_modes[-1][1]) != mode:
		_modes.append([d, mode])


func _append_path(p: Vector3) -> void:
	var last := _path_points[_path_points.size() - 1]
	_path_dist.append(_path_dist[_path_dist.size() - 1] + last.distance_to(p))
	_path_points.append(p)


## The place's plan and ground are ready: build each thing on it, hidden, a few a frame.
func _laid_out(plan: Dictionary, node: Node3D) -> void:
	if place.is_empty() or not is_inside_tree():
		node.free()
		return
	place["plan"] = plan
	place["laid_out_ms"] = Time.get_ticks_msec() - int(place["started"])
	RunLog.write("place_laid_out", {"type": plan["type"], "things": (plan["placements"] as Array).size(), "ms": place["laid_out_ms"]})
	place_state = "building"
	node.visible = false
	Painterly.paint(node)
	place["node"] = node
	place["things"] = []
	var placements: Array = plan["placements"]
	for k in range(0, placements.size(), 3):
		_work.append(func():
			for placement in placements.slice(k, k + 3):
				var thing := PlaceBuilder.build_placement(placement, plan, catalogue)
				Painterly.paint(thing)
				thing.visible = false
				for smoke in thing.find_children("Smoke", "GPUParticles3D", true, false):
					(smoke as GPUParticles3D).emitting = false
				node.add_child(thing, true)
				place["things"].append({"node": thing, "placement": placement}))
	_work.append(func():
		place_state = "ready"
		place["built_ms"] = Time.get_ticks_msec() - int(place["started"])
		RunLog.write("place_built", {"type": plan["type"], "ms": place["built_ms"], "after_road": has_road_queued()}))


## The way gets a piece that hides what's after it (and by water or rail, a landing or a halt),
## then the place, then the road beyond it.
func _attach_place() -> void:
	var mode := _arrive_mode if _arrive_mode != "" else str(_last_piece.get("mode", "road"))
	var cover := Route.concealing(_last_piece, weather, world_seed, _index, mode)
	var cover_start := path_length()
	_add_piece(cover)
	var approach := Route.arrival(cover, mode, world_seed, _index)
	if not approach.is_empty():
		_add_piece(approach)
	var plan: Dictionary = place["plan"]
	var terrain: Dictionary = plan["terrain"]
	var road: Array = terrain["road"]["points"]
	var heading := deg_to_rad(float(_last_piece["end_heading"]))
	var turned := Basis(Vector3.UP, -heading)
	var end := Vector3(_last_piece["end"][0], 0.0, _last_piece["end"][1])
	var origin := end - turned * Vector3(road[0][0], 0.0, road[0][1])
	var to_world := Transform3D(turned, origin)
	var node: Node3D = place["node"]
	node.transform = to_world
	node.visible = true
	add_child(node)
	# The road through the place, to where the traveller stops, and on to the far edge.
	var along_start := path_length()
	_mark_mode(along_start, "road")
	for i in range(1, road.size()):
		var local := Vector2(road[i][0], road[i][1])
		_append_path(to_world * Vector3(local.x, Terrain.height(terrain, local) + EYE, local.y))
	var exit_local := Vector3(Terrain.HALF, EYE, float(road[-1][1]))
	if float(road[-1][0]) < Terrain.HALF - 0.5:
		_append_path(to_world * exit_local)
	var stand := Vector2(terrain["camera"][0], terrain["camera"][1])
	stop_at = along_start + float(Terrain.nearest(road, stand)["along"])
	# Just after the place comes into view: over the crest, partway round the bend, out of the
	# tunnel; in a fog bank, while it's still thick (so it shows as a silhouette first).
	_reveal_at = cover_start + float(cover["length"]) * (0.5 if cover["feature"] == "hill_crest" else 0.55) + 15.0
	if cover["feature"] == "tunnel":
		_reveal_at = cover_start + float(Route.bore(cover)[1]) - 6.0
	elif cover["feature"] == "fog_bank":
		_reveal_at = cover_start + 25.0
	var look: Array = plan["camera"]["look"]
	_look = to_world * Vector3(look[0], look[1], look[2])
	place["to_world"] = to_world
	place["end"] = path_length()
	place_state = "attached"
	# The road beyond, so there's something there to see and somewhere to go next.
	var exit := to_world * exit_local
	_add_piece(Route.next_piece({}, {}, world_seed, _index, Vector2(exit.x, exit.z), rad_to_deg(heading)))
	RunLog.write("place_attached", {"type": plan["type"], "mode": mode, "hidden_by": cover["feature"], "in_view_in": _reveal_at - travelled, "laid_out_ms": place["laid_out_ms"], "built_ms": place["built_ms"], "stop_at": stop_at})


## The place rises out of the ground: features nearest the traveller first, scatter alongside.
func _start_reveal() -> void:
	place_state = "revealing"
	_reveal_time = 0.0
	var stand := to_local_point(path_point(stop_at))
	var things: Array = place["things"].duplicate()
	things.sort_custom(func(a, b): return _distance(a, stand) < _distance(b, stand))
	var k := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	for thing in things:
		var node: Node3D = thing["node"]
		var start := k * RISE_GAP
		if thing["placement"]["from"] == "scatter":
			start = rng.randf_range(0.2, 2.5)
		else:
			k += 1
		_rising.append({"node": node, "start": start, "y": node.position.y, "scale": node.scale, "depth": maxf(Footprint.bounds(node).end.y, 1.0)})
	revealing.emit()
	RunLog.write("reveal", {"type": place["plan"]["type"], "things": things.size()})


func to_local_point(p: Vector3) -> Vector3:
	return (place["to_world"] as Transform3D).affine_inverse() * p


func _distance(thing: Dictionary, stand: Vector3) -> float:
	var at: Array = thing["placement"]["at"]
	return Vector2(at[0], at[2]).distance_to(Vector2(stand.x, stand.z))


func _rise(delta: float) -> void:
	if _rising.is_empty():
		return
	_reveal_time += delta
	var still := []
	for each in _rising:
		var node: Node3D = each["node"]
		if not is_instance_valid(node):
			continue
		var t := clampf((_reveal_time - float(each["start"])) / RISE_SECONDS, 0.0, 1.0)
		node.visible = t > 0.0
		var ease_out := 1.0 - pow(1.0 - t, 3.0)
		node.position.y = float(each["y"]) - (1.0 - ease_out) * float(each["depth"])
		var base: Vector3 = each["scale"]
		node.scale = Vector3(base.x, base.y * maxf(lerpf(0.3, 1.0, ease_out), 0.01), base.z)
		if t >= 1.0:
			for smoke in node.find_children("Smoke", "GPUParticles3D", true, false):
				(smoke as GPUParticles3D).emitting = true
		else:
			still.append(each)
	_rising = still


func _finish_reveal() -> void:
	if place_state == "attached":
		_start_reveal()
	_reveal_time += 1000.0
	_rise(0.0)


func _do_work(budget: float) -> void:
	var started := Time.get_ticks_usec()
	while not _work.is_empty() and (Time.get_ticks_usec() - started) / 1000.0 < budget:
		var job: Callable = _work.pop_front()
		job.call()


## Takes away road (and places) well behind the traveller.
func _forget_behind() -> void:
	var kept := []
	for each in _pieces:
		if float(each["end"]) < travelled - BEHIND and each["node"] != null:
			(each["node"] as Node).queue_free()
			continue
		kept.append(each)
	_pieces = kept


func _place_camera(delta: float) -> void:
	if camera == null:
		return
	var eye := path_point(travelled)
	var bob := sin(travelled * 1.7) * 0.03 * clampf(speed / SPEED, 0.0, 1.0)
	eye.y += bob
	var ahead := path_point(travelled + 16.0)
	ahead.y -= 0.6
	# On the train, looking out of the window a little, until there's somewhere to look at.
	if mode_at(travelled) == "rail":
		ahead = eye + (ahead - eye).rotated(Vector3.UP, -deg_to_rad(WINDOW_TURN))
	if stop_at != INF and _look != Vector3.ZERO:
		ahead = ahead.lerp(_look, 1.0 - smoothstep(0.0, 45.0, stop_at - travelled))
	if place_state == "arrived":
		_looked = _looked or look_input != Vector2.ZERO
		if not _looked:
			_look_time += delta
		var yaw := deg_to_rad(float(place["plan"]["camera"]["sweep"])) * sin(TAU * _look_time / LOOK_PERIOD)
		ahead = eye + (_look - eye).rotated(Vector3.UP, yaw)
	if on_foot.stroll.away():
		eye = on_foot.stroll.eye()
		ahead = on_foot.stroll.ahead()
	if eye.distance_to(ahead) < 0.01:
		return
	var want := Transform3D.IDENTITY.translated(eye).looking_at(ahead, Vector3.UP)
	if delta <= 0.0:
		_base = want.basis
	else:
		_base = _base.slerp(want.basis, 1.0 - exp(-delta * 4.0)).orthonormalized()
		_turn_head(delta)
	camera.global_transform = Transform3D((Basis(Vector3.UP, _head.x) * _base * Basis(Vector3.RIGHT, _head.y)).orthonormalized(), eye)
	_horizon.global_position = Vector3(eye.x, -0.25, eye.z)
	_sea_horizon.global_position = Vector3(eye.x, -0.25, eye.z)
	_place_vehicle()


## Turns the head by the stick (faster the further it's pushed), or eases it back to the way ahead.
func _turn_head(delta: float) -> void:
	if look_input != Vector2.ZERO:
		_recentring = false
		var rate := look_input * look_input.length()
		_head.x = wrapf(_head.x - rate.x * deg_to_rad(LOOK_TURN) * delta, -PI, PI)
		_head.y = clampf(_head.y - rate.y * deg_to_rad(LOOK_TILT) * delta, -deg_to_rad(LOOK_MOST_PITCH), deg_to_rad(LOOK_MOST_PITCH))
	elif _recentring:
		_head = _head.lerp(Vector2.ZERO, 1.0 - exp(-delta * LOOK_RECENTRE))
		if _head.length() < 0.002:
			_head = Vector2.ZERO
			_recentring = false


## Looks back at the way ahead (eased; turning the head again stops it).
func recentre() -> void:
	_recentring = true


## Fog from a fog bank at the traveller (0 to 1): thickening as they go in, thinning towards its end.
func fog_amount() -> float:
	for each in _pieces:
		if each["kind"] == "piece" and travelled >= float(each["start"]) and travelled < float(each["end"]):
			var piece: Dictionary = each["piece"]
			if piece["feature"] != "fog_bank":
				return 0.0
			var s := travelled - float(each["start"])
			var length := float(piece["length"])
			return smoothstep(0.0, 20.0, s) * (1.0 - smoothstep(length - 35.0, length, s))
	return 0.0


## The vehicle round the camera: the mode's own, set on the way under the traveller.
func _place_vehicle() -> void:
	var mode := mode_at(travelled)
	if mode != _vehicle_mode:
		_vehicle_mode = mode
		for child in vehicle.get_children():
			child.queue_free()
		var made := Vehicles.make(mode, catalogue)
		Painterly.paint(made)
		vehicle.add_child(made)
		_horizon.visible = mode != "sea"
		_sea_horizon.visible = mode == "sea"
	var here := path_point(travelled)
	var ahead := path_point(travelled + 3.0)
	ahead.y = here.y
	here.y -= float(Route.EYE.get(mode, EYE))
	ahead.y = here.y
	# A boat only shows on the water (not as the traveller steps ashore, or before they're afloat).
	vehicle.visible = not (Route.WET.has(mode) and here.y > Route.WATER_LEVEL + 0.3)
	if here.distance_to(ahead) < 0.01:
		return
	vehicle.global_transform = Transform3D.IDENTITY.translated(here).looking_at(ahead, Vector3.UP)


## A ring of level ground (or sea) just below the ground, from a little way out to the horizon,
## round the traveller: the ground's far edges show grass (fogged) rather than sky. It's a ring,
## not a disc, so it doesn't cover the river channels close by.
func _make_horizon(colour: Color, y: float, inner: float) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_color(colour.srgb_to_linear())
	var sides := 48
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var inner_a := Vector3(cos(a), 0, sin(a)) * inner
		var inner_b := Vector3(cos(b), 0, sin(b)) * inner
		var outer_a := Vector3(cos(a), 0, sin(a)) * 1800.0
		var outer_b := Vector3(cos(b), 0, sin(b)) * 1800.0
		for v in [inner_a, outer_b, outer_a, inner_a, inner_b, outer_b]:
			tool.add_vertex(v + Vector3(0, y + 0.25, 0))
	var horizon := MeshInstance3D.new()
	horizon.name = "Horizon"
	horizon.mesh = tool.commit()
	horizon.material_override = Painterly.painted(PlaceBuilder.vertex_coloured())
	horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return horizon



## A thing that rises now, as a place's things do on arriving (on_foot.gd: a new one walked up to).
func _rise_later(entry: Dictionary) -> void:
	entry["start"] = _reveal_time
	_rising.append(entry)
