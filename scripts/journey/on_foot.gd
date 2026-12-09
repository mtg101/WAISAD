extends RefCounted
# gdlint: disable=max-line-length
## Going round a place on foot (M10), for the journey (journey.gd): the place's things, for the
## storyteller; walking to one ("go to the chapel"); a new thing added where the traveller can't see
## it, rising as they come to it ("visit the forge", in a hamlet that hadn't one); and walking back
## to the carriage before leaving. The walking itself is stroll.gd.

const Stroll = preload("res://scripts/journey/stroll.gd")
const Layout = preload("res://scripts/layout/layout.gd")
const Terrain = preload("res://scripts/layout/terrain.gd")
const Footprint = preload("res://scripts/layout/footprint.gd")
const PlaceBuilder = preload("res://scripts/build/place_builder.gd")
const Painterly = preload("res://scripts/look/painterly.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## A new thing rises when the walker's this close to it (metres), or once they're there.
const RISE_NEAR := 24.0

var journey: Node3D
var stroll := Stroll.new()
## The things walked to at this place, in order (reset at the next).
var been_to: Array = []
## What to do once the walker's back at the carriage (leave, or go on to the next place).
var _after_walk := Callable()
## Things added while the traveller walks to them: each rises as they come to it (a visit's
## thing, and what comes with it).
var _to_rise: Array = []


func _init(the_journey: Node3D) -> void:
	journey = the_journey

## The place's own things (not the scatter or the props), for the storyteller: [{"id", "asset"}].
func things_here() -> Array:
	if journey.place_state != "arrived":
		return []
	return journey.place["things"].filter(func(t): return str(t["placement"]["from"]) == "feature").map(func(t): return {"id": str(t["placement"]["id"]), "asset": str(t["placement"]["asset"])})


## Walks to one of the place's things and stands facing it. False if there's no such thing here.
func walk_to(id: String) -> bool:
	if journey.place_state != "arrived":
		return false
	var found := {}
	for thing in journey.place["things"]:
		if str(thing["placement"]["id"]) == id and is_instance_valid(thing["node"]):
			found = thing
	if found.is_empty():
		return false
	var node: Node3D = found["node"]
	var box := Footprint.bounds(node)
	var centre := node.global_transform * box.get_center()
	var reach := maxf(box.size.x, box.size.z) * 0.5
	var from: Vector3 = stroll.eye() if stroll.away() else journey.path_point(journey.travelled)
	var out := Vector2(from.x - centre.x, from.z - centre.z)
	out = out.normalized() if out.length() > 0.1 else Vector2.RIGHT
	var stand := Vector3(centre.x + out.x * (reach + 3.0), 0.0, centre.z + out.y * (reach + 3.0))
	var points := Stroll.route(from, stand, _obstacles(node), _ground_height)
	var look := Vector3(centre.x, _ground_height(Vector2(centre.x, centre.z)) + clampf(box.size.y * 0.5, 1.2, 3.5), centre.z)
	stroll.go(points, look, true, id)
	if not been_to.has(id):
		been_to.append(id)
	RunLog.write("walking", {"to": id, "metres": snappedf(stroll.left(), 0.1)})
	return true


## A new thing for the place (a feature: id, asset, relations), laid out where the traveller can't
## see it, built, and kept hidden until they walk up to it (Layout.add_to). {"ok", "placement",
## "removed", "problems"}.
func add_thing(feature: Dictionary) -> Dictionary:
	if journey.place_state != "arrived":
		return {"ok": false, "placement": {}, "removed": [], "problems": ["not at a place"]}
	var from: Vector3 = journey.to_local_point(stroll.eye() if stroll.away() else journey.path_point(journey.travelled))
	var facing: Vector3 = -journey.camera.global_transform.basis.z if journey.camera != null else Vector3.RIGHT
	var local_facing := (journey.place["to_world"] as Transform3D).basis.inverse() * facing
	var added := Layout.add_to(journey.place["plan"], feature, journey.catalogue, Vector2(from.x, from.z), Vector2(local_facing.x, local_facing.z))
	if not added["ok"]:
		RunLog.write("thing_not_added", {"id": feature.get("id", ""), "problems": added["problems"]})
		return added
	var kept := []
	for thing in journey.place["things"]:
		if added["removed"].has(thing["placement"]["id"]):
			(thing["node"] as Node).queue_free()
		else:
			kept.append(thing)
	journey.place["things"] = kept
	var node := PlaceBuilder.build_placement(added["placement"], journey.place["plan"], journey.catalogue)
	Painterly.paint(node)
	node.visible = false
	(journey.place["node"] as Node3D).add_child(node, true)
	journey.place["things"].append({"node": node, "placement": added["placement"]})
	_to_rise.append({"node": node, "y": node.position.y, "scale": node.scale, "depth": maxf(Footprint.bounds(node).end.y, 1.0)})
	RunLog.write("thing_added", {"id": added["placement"]["id"], "asset": added["placement"]["asset"], "at": added["placement"]["at"], "scatter_taken_away": added["removed"].size()})
	return added


## Walks back to the carriage, then does `then`.
func walk_back(then: Callable) -> void:
	_after_walk = then
	if stroll.state == "back":
		return
	var seat: Vector3 = journey.path_point(journey.travelled)
	stroll.go(Stroll.route(stroll.eye(), seat, _obstacles(null), _ground_height), journey.path_point(journey.travelled + 16.0), false)
	RunLog.write("walking", {"to": "the carriage", "metres": snappedf(stroll.left(), 0.1)})


func walk(delta: float) -> void:
	if stroll.step(delta) and not stroll.away() and _after_walk.is_valid():
		var then := _after_walk
		_after_walk = Callable()
		then.call()
	if not _to_rise.is_empty() and stroll.away():
		for entry in _to_rise.duplicate():
			var node: Node3D = entry["node"]
			var near := is_instance_valid(node) and Vector2(stroll.eye().x, stroll.eye().z).distance_to(Vector2(node.global_position.x, node.global_position.z)) < RISE_NEAR
			if near or stroll.state == "there":
				journey._rise_later(entry)
				_to_rise.erase(entry)


## What's in the way of walking: the place's things (not flat ones), as circles round their middles.
func _obstacles(skip: Node3D) -> Array:
	var out := []
	if journey.place.is_empty():
		return out
	for thing in journey.place["things"]:
		var node: Node3D = thing["node"]
		var asset := str(thing["placement"]["asset"])
		if node == skip or not is_instance_valid(node) or asset.begins_with("ground_") or asset.begins_with("flower") or asset.begins_with("bush"):
			continue
		var box := Footprint.bounds(node)
		var c := node.global_transform * box.get_center()
		out.append({"c": Vector2(c.x, c.z), "r": maxf(box.size.x, box.size.z) * 0.5})
	return out


## The ground's height at a point in the world (the place's ground where there is one).
func _ground_height(p: Vector2) -> float:
	if journey.place.is_empty() or not journey.place.has("to_world"):
		return 0.0
	var local: Vector3 = journey.to_local_point(Vector3(p.x, 0.0, p.y))
	return Terrain.height(journey.place["plan"]["terrain"], Vector2(local.x, local.z))
