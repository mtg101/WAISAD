extends Node3D
# gdlint: disable=max-line-length
## The traveller's ride through scenes drawn from the language: each narration's scene is drawn
## where the last one's way ends, facing on, and what the traveller rides in goes along the ways in
## turn, the camera behind and above it (third person: inside waits for going inside an inn). Still
## travelling and nothing more said, the way goes on (the last scene's ground and way, nothing
## else); stopped, the traveller brakes to a halt at the way's end and waits for what's said next.
##
##   ride.designs = the_designs     # {words: design}, shared with whoever asks for them
##   ride.add(answer)               # draws it on the end of the way: the scene's node
##   ride.redraw(scene, words)      # its things drawn again, with the designs there are now; those with words grow in
##   ride.correct(scene, better)    # the scene changed to a better answer (fast then right)
##
## Only geometry here: what anything is stays the drawer's key to its design.

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const SceneLand = preload("res://scripts/scene/scene_land.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Grow = preload("res://scripts/scene/grow.gd")
const SceneVehicle = preload("res://scripts/scene/scene_vehicle.gd")
const SceneWeather = preload("res://scripts/scene/scene_weather.gd")

const SPEED := 10.0
const BRAKE := 2.0
## Unsure (a bigger storyteller still to say if the newest scene's right), the traveller goes this
## much of SPEED: easing off so a stop it finds late can still be made (fast then right).
const CAUTION := 0.6
const EYE := 2.4
## The camera behind what's ridden: back from its back by this and half again its height, and up
## above its top by this (a carriage seen whole, a train's length ahead of it).
const FOLLOW_BACK := 2.0
const FOLLOW_UP := 2.5
const LOOK_AHEAD := 16.0
## Stopped, the traveller looks at the ground this far ahead (from EYE up, about 17° down).
const STOPPED_LOOK := 8.0
## Less than this much way left and nothing new said: the way goes on by GOES_ON metres, more of the
## same (a piece a frame), so the world never ends in sight; what's said takes the place of what's
## not yet reached (`add`), so it comes no later for it.
const LEFT := 300.0
const GOES_ON := 50.0
## What's said is drawn about this far ahead, into the more of the same (between this less GOES_ON and
## this): seen at once, with time to make its things before they're reached.
const SAID_AHEAD := 120.0
## Scenes kept behind the one the traveller's in.
const KEEP_BEHIND := 3
const STILL_TRAVELLING := "still travelling"
## Looking round (the right stick, or the mouse with its right button held), as the old game: degrees
## a second at full tilt, the most the head tilts, and how fast it eases back when recentred.
const LOOK_TURN := 140.0
const LOOK_TILT := 90.0
const LOOK_MOST_PITCH := 80.0
const LOOK_RECENTRE := 6.0
## Moving the view in and out from where the traveller is (the left stick, or the mouse wheel), for
## when they're put inside a thing: metres a second at full tilt, and the most forward and back.
const VIEW_RATE := 20.0
const VIEW_MOST_IN := 20.0
const VIEW_MOST_OUT := 80.0
## Inspecting a thing while stopped (SceneInspect): the view circles it at degrees a second at full
## tilt, between these distances (m), a little above it, and glides there and back in this long (s).
const ORBIT_TURN := 70.0
const ORBIT_NEAREST := 3.0
const ORBIT_FARTHEST := 120.0
const ORBIT_GLIDE := 0.6
## Going round what's ridden (the left stick across), the view looks at it rather than ahead once
## turned this far (radians), at the same rate as round a thing inspected.
const ROUND_LOOK := 0.6
## Riding feels like riding (Russell, 22 Dec): at full speed the view rises and falls BOB_M once every
## STRIDE_M ridden and rolls SWAY_DEG either way over two of them, less as it slows, none stopped.
const BOB_M := 0.05
const STRIDE_M := 3.0
const SWAY_DEG := 0.6
## Setting off, the speed comes up this fast (m/s each second): gentler than braking for a stop.
const SET_OFF := 1.5

var camera := Camera3D.new()
## What the traveller rides in, on the way under the camera.
var vehicle := SceneVehicle.new()
## The weather, falling round the camera.
var weather := SceneWeather.new()
## How far along the whole way the traveller is, and the way so far (global points every STEP).
var along := 0.0
var path: Array = []
var stop_at := INF
var world_seed := 1
var designs := {}
## The scenes on the way, oldest first: {node, answer, start (distance along), filler, seed, and the
## way's end and heading before and after it}.
var scenes: Array = []

## The newest scene may yet be put right (fast then right): the traveller eases off.
var unsure := false
## The stick (or mouse) this frame, -1 to 1 each way; the head stays where it's left.
var look_input := Vector2.ZERO
## The head's turn and tilt from the way ahead (radians).
var head := Vector2.ZERO
## The left stick this frame: across, -1 to 1, round what's ridden; up and down, -1 (pushed forward: in) to 1 (pulled back: out).
var view_input := Vector2.ZERO
## How far the view's gone round what's ridden (radians, the way orbit_angle turns; 0 behind it).
var round_angle := 0.0
## How far the view is moved back along where it looks (m; less than 0 is forward).
var view_back := 0.0
## Inspecting: the point circled, whether it is (false: back to the view behind what's ridden, glided), how far round (radians, from +x) and how far off (m),
## and this frame's turn round it (-1 to 1: the left stick across, the arrow keys).
var orbit_centre := Vector3.ZERO
var orbiting := false
var orbit_angle := 0.0
var orbit_distance := 12.0
var orbit_turn := 0.0
var _orbit := 0.0
var _seen_centre := Vector3.ZERO
var _recentring := false
var _end := Vector3.ZERO
var _heading := 0.0
var _speed := SPEED
## The cloud shadows last set: [cloud cover, how high the sun is] (_cloud_shade).
var _shade := -Vector2.ONE
var _added := 0


func _ready() -> void:
	camera.fov = 70.0
	camera.far = 4000.0
	add_child(camera)
	vehicle.name = "Vehicle"
	add_child(vehicle)
	weather.name = "Weather"
	add_child(weather)
	path = [Vector3.ZERO]


## Draws the answer's scene on the end of the way, and rides on into it.
func add(answer: Dictionary, filler := false, with_seed := -1) -> Node3D:
	if not filler:
		_cut_from(_unreached_filler())  # more of the same not yet reached gives way to what's said
	_added += 1
	var drawn_seed := world_seed + _added if with_seed < 0 else with_seed
	var end_before := _end
	var heading_before := _heading
	if not filler and not scenes.is_empty():
		answer = carried(scenes[-1]["answer"], answer)
	if not scenes.is_empty():
		answer = SceneLand.from_before(scenes[-1]["answer"], answer)  # the land eases on from where the last scene left it
	answer = SceneLand.placed(answer, _end, _heading)
	var riding := str(answer.get("riding", "")).strip_edges()
	var riding_size := SceneDrawer._vec(answer.get("riding_size_m", []), Vector3.ZERO)
	if not filler and riding != "" and (riding != vehicle.words or riding_size != vehicle.said):
		vehicle.show_for(riding, designs, riding_size)  # what they ride now (boarding a barge, the barge), at its size
	if not filler:
		weather.show_for(answer)
	var said_m := _said_length(answer)
	answer = SceneDrawer.in_sight(answer)  # a long journey ridden off-screen, its last part shown
	if said_m > SceneDrawer.SHOWN:
		RunLog.write("off_screen", {"said_m": said_m, "shown_m": SceneDrawer.SHOWN})
	var node := SceneDrawer.draw(answer, designs, drawn_seed)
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
	for each in node.get_node("Made").get_children():
		Grow.grow_in(each)  # its things grow up out of the ground, not popping in
	var start := (path.size() - 1) * SceneDrawer.STEP
	var way: Dictionary = node.get_meta("way")
	var points: Array = way["points"]
	for i in range(1, points.size()):
		path.append(node.to_global(points[i]))
	_end = node.to_global(points[-1])
	_heading += float(way["headings"][-1])
	scenes.append({"node": node, "answer": answer, "start": start, "filler": filler, "seed": drawn_seed,
		"end_before": end_before, "heading_before": heading_before, "end_after": _end, "heading_after": _heading})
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


## The scene changed to a better answer (the plan's "fast then right": a fast first reading drawn at
## once, a bigger model's answer replacing it in view). Not reached yet and the newest said, it's
## drawn again whole from the better answer, way and all (the same seed: what's unchanged stays
## put). Reached, its way keeps its shape (the traveller is on it) and everything else is the better
## answer's: what the way is, the ground, the things, and, while the traveller's still on it, the
## light and whether the journey stops at its end (the way going on past it is drawn again from it,
## and a stop is kept only if there's room to brake for it).
## {"corrected": bool, "how": "whole", "in place" or why not}.
func correct(node: Node3D, better: Dictionary) -> Dictionary:
	var i := -1
	for k in scenes.size():
		if scenes[k]["node"] == node:
			i = k
	if i < 0:
		return {"corrected": false, "how": "the scene's gone"}
	better = SceneDrawer.in_sight(better)
	var newest := newest_said() == i
	if newest and i > 0 and not scenes[i - 1]["filler"] and _stops(better) and not _stops(scenes[i]["answer"]) and _stops(scenes[i - 1]["answer"]):
		return _never_left(i, better)
	if newest and along < float(scenes[i]["start"]):
		var was_seed: int = scenes[i]["seed"]
		_cut_from(i)
		add(better, false, was_seed)
		return {"corrected": true, "how": "whole"}
	var each: Dictionary = scenes[i]
	var answer := better.duplicate(true)
	answer["stretches"] = kept_shape(each["answer"].get("stretches", []), better.get("stretches", []))
	if i > 0:
		answer = carried(scenes[i - 1]["answer"], answer)
		answer = SceneLand.from_before(scenes[i - 1]["answer"], answer)
	answer = SceneLand.placed(answer, node.position, -rad_to_deg(node.rotation.y))  # where it is in the world, for the land's swells
	var stops := str(answer.get("ends", STILL_TRAVELLING)) != STILL_TRAVELLING
	var end := float(each["start"]) + way_length(node)
	var how := "in place"
	if newest and along <= end:
		_cut_from(i + 1)  # the way that went on past it goes: it's drawn again from this scene, or stops here
		if stops and end - along >= _speed * _speed / (2.0 * BRAKE):
			stop_at = end
		elif stops:
			how = "in place; too late to stop there"
	elif newest and stops:
		how = "in place; too late to stop there"
	var fresh := SceneDrawer.draw(answer, designs, int(each["seed"]))
	fresh.position = node.position
	fresh.rotation = node.rotation
	if i > 0:
		_hide(fresh, "Behind")
	if i < scenes.size() - 1:
		_hide(fresh, "Ahead")
		var light := fresh.get_node_or_null("Light")
		if light != null:
			light.free()  # one sky: the newest's
	add_child(fresh)
	node.queue_free()
	each["node"] = fresh
	each["answer"] = answer
	RunLog.write("corrected", {"how": how, "stops": stop_at < INF, "things": answer.get("things", []).size()})
	return {"corrected": true, "how": how}


## Stopped at a place, set off, and read again as staying: it never left (Russell, 22 Dec: "night
## falls" set off, and the stop came 150 m down the road, nowhere). The way it set off on goes, the
## traveller's back where they stopped, and that place is drawn again with the better reading's sky
## (its light, weather, what falls and what's seen far off: night falls there) and the things it adds,
## round the place.
func _never_left(i: int, better: Dictionary) -> Dictionary:
	_cut_from(i)
	var there: Dictionary = scenes[i - 1]
	var stay: Dictionary = there["answer"].duplicate(true)
	for key in ["light", "weather", "particles", "far_off"]:  # list-check: not content (the language's sky fields)
		if better.has(key):
			stay[key] = better[key]
	var kept_ids: Array = (stay.get("things", []) as Array).map(func(t): return str(t.get("id", "")) if t is Dictionary else "")
	for thing in better.get("things", []) if better.get("things", []) is Array else []:
		if thing is Dictionary and not kept_ids.has(str(thing.get("id", ""))):  # what the reading adds there too ("the landlord brings out a lantern")
			var here: Dictionary = thing.duplicate(true)
			if here.get("at", {}) is Dictionary:
				here["at"]["stretch"] = -1
			stay["things"].append(here)
	along = (path.size() - 1) * SceneDrawer.STEP
	_speed = 0.0
	var said := correct(there["node"], stay)
	step(0.0)
	RunLog.write("never_left", {"place": str(stay.get("place", "")), "along": snappedf(along, 0.1)})
	return {"corrected": said["corrected"], "how": "back where it stopped", "answer": stay}


static func _stops(answer: Dictionary) -> bool:
	return str(answer.get("ends", STILL_TRAVELLING)) != STILL_TRAVELLING


## A better answer's stretches on the way already drawn: each keeps the drawn one's length, turn and
## climb, and takes the rest (what the way is, its width) from the better one at the same place.
static func kept_shape(drawn: Array, better: Array) -> Array:
	var out := []
	for k in drawn.size():
		var shape: Dictionary = drawn[k] if drawn[k] is Dictionary else {}
		var said = better[min(k, better.size() - 1)] if not better.is_empty() else {}
		var stretch: Dictionary = (said if said is Dictionary else {}).duplicate(true)
		for key in ["length_m", "turn_deg", "climb_m"]:
			if shape.has(key):
				stretch[key] = shape[key]
			else:
				stretch.erase(key)  # drawn with the default: it stays so
		out.append(stretch)
	return out


## How long the answer says its way is.
static func _said_length(answer: Dictionary) -> float:
	var total := 0.0
	for s in answer.get("stretches", []) if answer.get("stretches", []) is Array else []:
		if s is Dictionary and (s.get("length_m") is float or s.get("length_m") is int):
			total += maxf(0.0, float(s["length_m"]))
	return total


## How long a scene's way is.
static func way_length(node: Node3D) -> float:
	return (node.get_meta("way")["points"].size() - 1) * SceneDrawer.STEP


## The newest scene that was said (not a filler's way going on), or -1.
func newest_said() -> int:
	for k in range(scenes.size() - 1, -1, -1):
		if not scenes[k]["filler"]:
			return k
	return -1


## Where the more of the same that gives way to what's said begins (scenes.size() if none): the fillers
## at the end of the way beginning more than SAID_AHEAD - GOES_ON ahead of the traveller.
func _unreached_filler() -> int:
	var k := scenes.size()
	while k > 0 and scenes[k - 1]["filler"] and float(scenes[k - 1]["start"]) > along + SAID_AHEAD - GOES_ON:
		k -= 1
	return k


## The scenes from i on taken away, and the way with them: what comes next is drawn from where i began.
func _cut_from(i: int) -> void:
	if i >= scenes.size():
		return
	var first: Dictionary = scenes[i]
	path.resize(int(round(float(first["start"]) / SceneDrawer.STEP)) + 1)
	_end = first["end_before"]
	_heading = first["heading_before"]
	while scenes.size() > i:
		(scenes.pop_back()["node"] as Node3D).queue_free()
	if not scenes.is_empty():
		var ground := (scenes[-1]["node"] as Node3D).get_node_or_null("Ground")
		if ground != null and ground.get_node_or_null("Ahead") != null:
			(ground.get_node("Ahead") as Node3D).visible = true
	stop_at = INF


## A scene's things drawn again, with the designs there are now; the things with these words (the
## design or made shape that came) grow in, the rest just as they were.
func redraw(node: Node3D, grown := "") -> void:
	if node == vehicle:
		vehicle.show_for(vehicle.words, designs, vehicle.said)
		Grow.grow_in(vehicle.get_node("Ride"))
		return
	for each in scenes:
		if each["node"] == node:
			SceneDrawer.redraw_made(node, each["answer"], designs, each["seed"])
			for drawn in node.get_node("Made").get_children():
				if grown != "" and str(drawn.get_meta("what", "")) == grown:
					Grow.grow_in(drawn)


## The scenes still on the way that want a design for these words.
func wanting(words: String) -> Array:
	if words == vehicle.words:
		return [vehicle]  # what's ridden, not the scenes: they don't draw it
	return scenes.filter(func(each): return SceneDrawer.wanted_designs(each["answer"]).has(words)).map(func(each): return each["node"])


## How far ahead of the traveller the nearest scene with these words begins: 0 for the one they're
## in, INF if every scene with them is behind them (or gone).
## How far ahead each thing wanted in a scene not yet passed is (m, 0 once in it; not there: passed, or never said).
func ahead_all() -> Dictionary:
	var out := {}
	var way_end := (path.size() - 1) * SceneDrawer.STEP
	for i in scenes.size():
		var ends: float = float(scenes[i + 1]["start"]) if i + 1 < scenes.size() else way_end
		if ends < along:
			continue
		var away := maxf(float(scenes[i]["start"]) - along, 0.0)
		for words in SceneDrawer.wanted_designs(scenes[i]["answer"]):
			out[words] = minf(float(out.get(words, INF)), away)
	out[vehicle.words] = 0.0  # ridden in now
	return out


## Already where the newest scene stops, standing still (a journey carried on, at the place it
## stopped at): nothing if it doesn't stop.
func be_there() -> void:
	if stop_at < INF:
		along = stop_at
		_speed = 0.0
		step(0.0)


func stopped() -> bool:
	return stop_at < INF and along >= stop_at - 0.05


func _way_left() -> float:
	return (path.size() - 1) * SceneDrawer.STEP - along


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if scenes.is_empty():
		return
	_shade_clouds(scenes[-1]["answer"].get("light", {}))
	if _way_left() < LEFT and stop_at == INF:
		_goes_on()
	var wanted := SPEED * (CAUTION if unsure else 1.0)
	if stop_at < INF:
		wanted = minf(wanted, sqrt(2.0 * BRAKE * maxf(0.0, stop_at - along)))
	if wanted > _speed:
		_speed = move_toward(_speed, wanted, SET_OFF * delta)  # setting off: easing up to speed
	elif stop_at < INF:
		_speed = wanted  # braking for a stop: as the stop needs
	else:
		_speed = move_toward(_speed, wanted, BRAKE * delta)  # easing off: gently
	var end := (path.size() - 1) * SceneDrawer.STEP
	along = minf(along + _speed * delta, end)
	# What's ridden stands on the way, facing along it; the camera's behind it and above.
	var here := point_at(along)
	var facing := _facing()
	vehicle.position = here
	vehicle.rotation.y = atan2(-facing.z, facing.x)
	var span := vehicle.span
	var at := here - facing * (span.x * 0.5 + FOLLOW_BACK + span.y * 1.5) + Vector3.UP * (span.y + FOLLOW_UP)
	# Slowing, the traveller looks nearer and lower, at what's round where they halt.
	var still := clampf(1.0 - _speed / SPEED, 0.0, 1.0)
	var look := lerpf(LOOK_AHEAD, STOPPED_LOOK, still)
	var drop := lerpf(0.4, EYE, still)
	var ahead := point_at(along + look) + Vector3.UP * (EYE - drop)
	if along + look > end:
		ahead = here + facing * look + Vector3.UP * (EYE - drop)
	if not orbiting:
		round_angle = wrapf(round_angle + view_input.x * deg_to_rad(ORBIT_TURN) * delta, -PI, PI)
	var turned := _round_ridden(here + Vector3.UP * span.y * 0.5, at, ahead, round_angle)
	at = turned[0]
	ahead = turned[1]
	camera.look_at_from_position(at, ahead)
	var jolt := _jolt(along, _speed / SPEED)
	camera.global_position += Vector3.UP * jolt.x
	camera.rotate_object_local(Vector3.FORWARD, deg_to_rad(jolt.y))
	_circle(delta, at, ahead)
	weather.position = at + Vector3.UP * jolt.x  # round the view, rocking with it
	_turn_head(delta)
	if head != Vector2.ZERO:
		camera.global_basis = (Basis(Vector3.UP, head.x) * camera.global_basis * Basis(Vector3.RIGHT, head.y)).orthonormalized()
	move_view(view_input.y * VIEW_RATE * delta)
	camera.global_position += camera.global_basis.z * view_back  # the camera looks down -z: back is +z


## Which way the way goes where the traveller is (flat): along it, or at its end the last heading.
func _facing() -> Vector3:
	var on := point_at(along + 1.0) - point_at(along)
	if on.length() < 0.01:
		on = point_at(along) - point_at(along - 1.0)
	on.y = 0.0
	if on.length() < 0.01:
		on = Vector3(cos(deg_to_rad(_heading)), 0.0, sin(deg_to_rad(_heading)))
	return on.normalized()


## Moves the view back (m; less than 0 forward), within its limits; inspecting, nearer or further.
func move_view(back: float) -> void:
	if orbiting:
		orbit_distance = clampf(orbit_distance + back, ORBIT_NEAREST, ORBIT_FARTHEST)
		return
	view_back = clampf(view_back + back, -VIEW_MOST_IN, VIEW_MOST_OUT)


## The view back behind what's ridden, where the traveller is (the left stick's click).
func view_home() -> void:
	view_back = 0.0
	round_angle = 0.0


## [where the view is, where it looks], turned round what's ridden (its middle, centre) by an angle
## (radians, as orbit_angle turns): turned, it looks at what's ridden rather than the way ahead.
static func _round_ridden(centre: Vector3, at: Vector3, ahead: Vector3, angle: float) -> Array[Vector3]:
	if angle == 0.0:
		return [at, ahead]
	var turned := centre + (at - centre).rotated(Vector3.UP, -angle)
	return [turned, ahead.lerp(centre, smoothstep(0.0, ROUND_LOOK, absf(angle)))]


## Starts circling a point (inspecting a thing), from where the view is now; a new point while
## circling is glided over to.
func circle(centre: Vector3) -> void:
	if _orbit <= 0.0:
		_seen_centre = centre
		var from := camera.global_position - centre
		orbit_angle = atan2(from.z, from.x)
		orbit_distance = clampf(Vector2(from.x, from.z).length(), ORBIT_NEAREST, ORBIT_FARTHEST)
	orbit_centre = centre
	orbiting = true
	view_back = 0.0


## Cloud shadows drifting over the ground (shaders/ground_tiles.gdshader): the newest scene's cloud
## and how high its sun is, as the shader globals cloud_cover and cloud_sun, set when they change (_cloud_shade).
func _shade_clouds(light: Dictionary) -> void:
	var shade := _cloud_shade(light)
	if shade == _shade:
		return
	_shade = shade
	RenderingServer.global_shader_parameter_set("cloud_cover", shade.x)
	RenderingServer.global_shader_parameter_set("cloud_sun", shade.y)


## [how much of the sky's cloud (0 to 1), how high the sun is (0 down, 1 overhead)] of a scene's light.
static func _cloud_shade(light: Dictionary) -> Vector2:
	var cloud := clampf(SceneDrawer._num(light.get("cloud", 0.0)), 0.0, 1.0)
	return Vector2(cloud, clampf(sin(deg_to_rad(SceneDrawer._num(light.get("sun_height_deg", 40.0)))), 0.0, 1.0))


## The view circling the point inspected, glided to from behind what's ridden and back.
## How the view's jolted at this point of the way: [how far up (m), how far rolled (degrees)], scaled by
## how much of full speed it's going (0 stopped: still).
static func _jolt(at: float, moving: float) -> Vector2:
	var pace := clampf(moving, 0.0, 1.0)
	var phase := at * TAU / STRIDE_M
	return Vector2(sin(phase) * BOB_M * pace, sin(phase * 0.5) * SWAY_DEG * pace)


func _circle(delta: float, behind: Vector3, ahead: Vector3) -> void:
	if orbiting:
		orbit_angle = wrapf(orbit_angle + orbit_turn * deg_to_rad(ORBIT_TURN) * delta, -PI, PI)
	_orbit = move_toward(_orbit, 1.0 if orbiting else 0.0, delta / ORBIT_GLIDE)
	if _orbit <= 0.0:
		return
	_seen_centre = _seen_centre.lerp(orbit_centre, 1.0 - exp(-delta * 4.0)) if delta > 0.0 else _seen_centre
	var round_it := _seen_centre + Vector3(cos(orbit_angle), 0.0, sin(orbit_angle)) * orbit_distance + Vector3.UP * (orbit_distance * 0.35 + 1.0)
	var t := smoothstep(0.0, 1.0, _orbit)
	camera.look_at_from_position(behind.lerp(round_it, t), ahead.lerp(_seen_centre, t))


## Turns the head by the stick (faster the further it's pushed), or eases it back to the way ahead.
func _turn_head(delta: float) -> void:
	if look_input != Vector2.ZERO:
		_recentring = false
		var rate := look_input * look_input.length()
		head.x = wrapf(head.x - rate.x * deg_to_rad(LOOK_TURN) * delta, -PI, PI)
		head.y = clampf(head.y - rate.y * deg_to_rad(LOOK_TILT) * delta, -deg_to_rad(LOOK_MOST_PITCH), deg_to_rad(LOOK_MOST_PITCH))
	elif _recentring:
		head = head.lerp(Vector2.ZERO, 1.0 - exp(-delta * LOOK_RECENTRE))
		if head.length() < 0.002:
			head = Vector2.ZERO
			_recentring = false


## Turns the head by so much (radians: the mouse), left and up for negative.
func look_by(turn: Vector2) -> void:
	_recentring = false
	head.x = wrapf(head.x - turn.x, -PI, PI)
	head.y = clampf(head.y - turn.y, -deg_to_rad(LOOK_MOST_PITCH), deg_to_rad(LOOK_MOST_PITCH))


## Looks back at the way ahead (eased; turning the head again stops it).
func recentre() -> void:
	_recentring = true


## The point d metres along the whole way.
func point_at(d: float) -> Vector3:
	if path.size() < 2:
		return path[0] if not path.is_empty() else Vector3.ZERO
	var f := clampf(d / SceneDrawer.STEP, 0.0, path.size() - 1.001)
	var i := int(f)
	return (path[i] as Vector3).lerp(path[i + 1], f - i)


## Nothing more said: the way goes on as the last scene's: its way, its ground, what's heard, and what's said
## lasts till something else is (`lasting`: a forest's trees go on down the road; a waterfall
## doesn't come again).
func _goes_on() -> void:
	var last: Dictionary = scenes[-1]["answer"]
	var stretches: Array = last.get("stretches", [])
	var stretch: Dictionary = stretches[-1].duplicate(true) if not stretches.is_empty() and stretches[-1] is Dictionary else {}
	stretch.merge({"way_width_m": 4.0}, false)
	stretch["length_m"] = GOES_ON
	stretch["turn_deg"] = 0.0
	stretch["climb_m"] = 0.0
	var grounds := going_on_ground(last.get("ground", []) if last.get("ground", []) is Array else [], stretches.size() - 1)
	var answer := {"ends": STILL_TRAVELLING, "stretches": [stretch], "ground": grounds, "things": lasting(last.get("things", []) if last.get("things", []) is Array else []),
		"particles": last.get("particles", []), "light": last.get("light", {}), "heard": last.get("heard", {})}  # what's heard goes on too
	add(answer, true)


## The ground that goes on: the place's (stretch -1) and what's beside the last stretch (or the last
## one said before it), not the first stretch's (a forest giving way to meadows goes on as meadows).
static func going_on_ground(grounds: Array, last_stretch: int) -> Array:
	var beside := -1
	for ground in grounds:
		if ground is Dictionary and int(float(ground.get("stretch", -1))) <= last_stretch:
			beside = maxi(beside, int(float(ground.get("stretch", -1))))
	var out := []
	for ground in grounds:
		if ground is Dictionary and int(float(ground.get("stretch", -1))) in [-1, beside]:
			var g: Dictionary = ground.duplicate(true)
			g["stretch"] = -1
			out.append(g)
	return out


## The things that go on with the way when nothing more's said: groups laid out as a cluster or
## scattered (the storyteller's own layout, a primitive of the language), standing still, and their
## parts; each set halfway along the stretch that goes on, at the side and distance it was.
static func lasting(things: Array) -> Array:
	var out := []
	var ids := []
	for thing in things:
		if thing is Dictionary and int(float(thing.get("count", 1))) > 1 and str(thing.get("arrangement", "")) in ["cluster", "scattered"] \
				and str((thing.get("path", {}) if thing.get("path", {}) is Dictionary else {}).get("kind", "still")) == "still":  # list-check: not content (the language's primitives: how anything is laid out)
			ids.append(str(thing.get("id", "")))
	for thing in things:
		if thing is Dictionary and (ids.has(str(thing.get("id", ""))) or ids.has(str(thing.get("hangs_on", "")))):
			var going: Dictionary = thing.duplicate(true)
			var at: Dictionary = going.get("at", {}) if going.get("at", {}) is Dictionary else {}
			at["stretch"] = 0
			at["along_m"] = GOES_ON * 0.5
			going["at"] = at
			out.append(going)
	return out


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
