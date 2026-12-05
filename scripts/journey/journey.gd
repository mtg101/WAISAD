extends Node3D
# gdlint: disable=max-line-length
## The journey: the traveller rides along a road (seen from the carriage, on rails) that is built
## ahead of them as they go and taken away behind. What the narration says the road does (bends,
## hill crests, a crossroads, a bridge, things passed) is queued and built in order; when nothing's
## been said, the road carries on by itself.
##
## An arrival is built out of sight: laid out on a worker thread, then built a few things a frame,
## all hidden. Only when it's ready does the road get a piece that hides what's after it (a bend in
## woods, a hill crest, a fog bank) with the place beyond; so if the model or the build is slow,
## the journey just goes on longer. As the carriage comes round, the place rises out of the ground,
## nearest first, and the carriage slows and stops where the traveller looks round.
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
const RunLog = preload("res://scripts/util/run_log.gd")

## Metres a second (a brisk carriage), and how far ahead the road is built and behind it's kept.
const SPEED := 10.0
const AHEAD := 130.0
const BEHIND := 80.0
## The traveller's eye above the road, on the carriage's seat.
const EYE := 2.4
## Milliseconds a frame the building may take.
const BUDGET_MS := 6.0
## How long each thing takes to rise, and the gap between one feature and the next.
const RISE_SECONDS := 1.8
const RISE_GAP := 0.3
## Seconds for the traveller's slow look round, once there.
const LOOK_PERIOD := 48.0

var catalogue := {}
var world_seed := 1
## The weather now: in fog, places hide behind fog banks.
var weather := "clear"
## Off in tests: the place is laid out straight away instead of on a worker thread.
var threaded := true
var camera: Camera3D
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
var _look := Vector3.ZERO
var _horizon: MeshInstance3D


## Sets out from the origin along +x, with the first stretch of road built straight away.
func begin(the_catalogue: Dictionary, the_seed: int) -> void:
	catalogue = the_catalogue
	world_seed = the_seed
	Footprint.of(catalogue.get("assets", [{}])[0], 0)  # loads the saved footprints before any thread needs them
	camera = Camera3D.new()
	camera.name = "Eye"
	camera.fov = 62.0
	camera.far = 2000.0
	add_child(camera)
	_horizon = _make_horizon()
	add_child(_horizon)
	_path_points.append(Vector3(0, EYE, 0))
	_path_dist.append(0.0)
	_extend()
	finish_work()
	_place_camera(0.0)


## The narration says the journey goes on (or sets off again): its segments join the queue.
func travel(segments: Array) -> void:
	if place_state == "arrived":
		depart()
	_segments.append_array(segments)


## The narration arrives somewhere: lays it out (with the place's own seed; the world's if it has
## none) and builds it, out of sight. False if a place is already on its way (the traveller has to
## get there first).
func arrive(spec_place: Dictionary, place_seed := -1) -> bool:
	if place_state == "arrived":
		depart()
	if place_state != "":
		return false
	var layout_seed := world_seed if place_seed < 0 else place_seed
	place = {"spec": spec_place, "seed": layout_seed, "started": Time.get_ticks_msec()}
	place_state = "laying_out"
	if threaded:
		WorkerThreadPool.add_task(func():
			var made := _lay_out_now(spec_place, layout_seed)
			_laid_out.call_deferred(made[0], made[1]))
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
	place_state = ""
	stop_at = INF
	speed = 0.5
	_pieces.append({"node": place["node"], "end": place["end"], "kind": "place"})
	place = {}


## Runs one frame's worth: building, moving, the reveal, the look round.
func step(delta: float) -> void:
	_do_work(BUDGET_MS)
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
	if stop_at != INF:
		target = SPEED * clampf((stop_at - travelled) / 22.0, 0.12, 1.0)
	speed = move_toward(speed, target, delta * 3.0)
	if stop_at != INF and travelled >= stop_at - 0.05:
		travelled = stop_at
		speed = 0.0
		if place_state == "revealing" or place_state == "attached":
			_finish_reveal()
			place_state = "arrived"
			_look_time = 0.0
			RunLog.write("arrived", {"type": place["plan"]["type"], "ms_since_narrated": Time.get_ticks_msec() - int(place["started"])})
			arrived.emit(place["plan"])
		return
	travelled += speed * delta
	if place_state == "attached" and travelled >= _reveal_at:
		_start_reveal()


## Builds road ahead until there's enough; puts a ready place in, behind something that hides it.
func _extend() -> void:
	while path_length() - travelled < AHEAD and stop_at == INF:
		# The place comes after any road already narrated.
		if place_state == "ready" and _segments.is_empty():
			_attach_place()
			return
		var segment: Dictionary = _segments.pop_front() if not _segments.is_empty() else {}
		_add_piece(Route.next_piece(_last_piece, segment, world_seed, _index))


func _add_piece(piece: Dictionary) -> void:
	_index += 1
	_last_piece = piece
	var start := path_length()
	var points: Array = piece["points"]
	for i in range(1, points.size()):
		_append_path(Vector3(points[i][0], float(piece["heights"][i]) + EYE, points[i][1]))
	history.append({"index": piece["index"], "feature": piece["feature"], "scenery": piece["scenery"], "passing": piece["passing"]})
	var record := {"piece": piece, "node": null, "start": start, "end": path_length(), "kind": "piece"}
	_pieces.append(record)
	_work.append(func():
		var node := Scenery.build_ground(piece)
		Painterly.paint(node)
		add_child(node)
		record["node"] = node
		var items := Scenery.plan(piece, catalogue)
		for k in range(0, items.size(), 6):
			_work.append(func():
				if not is_instance_valid(node):
					return
				for item in items.slice(k, k + 6):
					var thing := Scenery.build_item(item, catalogue, world_seed)
					Painterly.paint(thing)
					node.add_child(thing, true)))
	RunLog.write("road", {"index": piece["index"], "feature": piece["feature"], "scenery": piece["scenery"], "passing": piece["passing"], "at": piece["points"][0]})


func _append_path(p: Vector3) -> void:
	var last := _path_points[_path_points.size() - 1]
	_path_dist.append(_path_dist[_path_dist.size() - 1] + last.distance_to(p))
	_path_points.append(p)


## The place's plan and ground are ready: build each thing on it, hidden, a few a frame.
func _laid_out(plan: Dictionary, node: Node3D) -> void:
	if place.is_empty():
		node.free()
		return
	place["plan"] = plan
	place["laid_out_ms"] = Time.get_ticks_msec() - int(place["started"])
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
		place["built_ms"] = Time.get_ticks_msec() - int(place["started"]))


## The road gets a piece that hides what's after it, then the place, then the road beyond it.
func _attach_place() -> void:
	var cover := Route.concealing(_last_piece, weather, world_seed, _index)
	var cover_start := path_length()
	_add_piece(cover)
	var plan: Dictionary = place["plan"]
	var terrain: Dictionary = plan["terrain"]
	var road: Array = terrain["road"]["points"]
	var heading := deg_to_rad(float(cover["end_heading"]))
	var turned := Basis(Vector3.UP, -heading)
	var end := Vector3(cover["end"][0], 0.0, cover["end"][1])
	var origin := end - turned * Vector3(road[0][0], 0.0, road[0][1])
	var to_world := Transform3D(turned, origin)
	var node: Node3D = place["node"]
	node.transform = to_world
	node.visible = true
	add_child(node)
	# The road through the place, to where the traveller stops, and on to the far edge.
	var along_start := path_length()
	for i in range(1, road.size()):
		var local := Vector2(road[i][0], road[i][1])
		_append_path(to_world * Vector3(local.x, Terrain.height(terrain, local) + EYE, local.y))
	var exit_local := Vector3(Terrain.HALF, EYE, float(road[-1][1]))
	if float(road[-1][0]) < Terrain.HALF - 0.5:
		_append_path(to_world * exit_local)
	var stand := Vector2(terrain["camera"][0], terrain["camera"][1])
	stop_at = along_start + float(Terrain.nearest(road, stand)["along"])
	# Just after the place comes into view: over the crest, or partway round the bend.
	_reveal_at = cover_start + float(cover["length"]) * (0.5 if cover["feature"] == "hill_crest" else 0.55) + 15.0
	var look: Array = plan["camera"]["look"]
	_look = to_world * Vector3(look[0], look[1], look[2])
	place["to_world"] = to_world
	place["end"] = path_length()
	place_state = "attached"
	# The road beyond, so there's something there to see and somewhere to go next.
	var exit := to_world * exit_local
	_add_piece(Route.next_piece({}, {}, world_seed, _index, Vector2(exit.x, exit.z), rad_to_deg(heading)))
	RunLog.write("place_attached", {"type": plan["type"], "hidden_by": cover["feature"], "laid_out_ms": place["laid_out_ms"], "built_ms": place["built_ms"], "stop_at": stop_at})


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
	if stop_at != INF and _look != Vector3.ZERO:
		ahead = ahead.lerp(_look, 1.0 - smoothstep(0.0, 45.0, stop_at - travelled))
	if place_state == "arrived":
		_look_time += delta
		var yaw := deg_to_rad(float(place["plan"]["camera"]["sweep"])) * sin(TAU * _look_time / LOOK_PERIOD)
		ahead = eye + (_look - eye).rotated(Vector3.UP, yaw)
	if eye.distance_to(ahead) < 0.01:
		return
	var want := Transform3D.IDENTITY.translated(eye).looking_at(ahead, Vector3.UP)
	if delta <= 0.0:
		camera.global_transform = want
	else:
		var smooth := 1.0 - exp(-delta * 4.0)
		camera.global_transform = Transform3D(camera.global_transform.basis.slerp(want.basis, smooth).orthonormalized(), eye)
	_horizon.global_position = Vector3(eye.x, -0.25, eye.z)


## A ring of level grass just below the ground, from a little way out to the horizon, round the
## traveller: the ground's far edges show grass (fogged) rather than sky. It's a ring, not a disc,
## so it doesn't cover the river channels close by.
func _make_horizon() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_color(Scenery.GROUND["meadow"].darkened(0.12).srgb_to_linear())
	var sides := 48
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var inner_a := Vector3(cos(a), 0, sin(a)) * 110.0
		var inner_b := Vector3(cos(b), 0, sin(b)) * 110.0
		var outer_a := Vector3(cos(a), 0, sin(a)) * 1800.0
		var outer_b := Vector3(cos(b), 0, sin(b)) * 1800.0
		for v in [inner_a, outer_b, outer_a, inner_a, inner_b, outer_b]:
			tool.add_vertex(v)
	var horizon := MeshInstance3D.new()
	horizon.name = "Horizon"
	horizon.mesh = tool.commit()
	horizon.material_override = Painterly.painted(PlaceBuilder.vertex_coloured())
	horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return horizon
