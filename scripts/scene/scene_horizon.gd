extends Node
# gdlint: disable=max-line-length
## A horizon with things on it (Russell, 22 Dec; draft 46): what the storyteller says is seen far off
## past the scene (`far_off`: blue hills, a cathedral spire, smoke over a village), drawn as soft
## silhouettes against the sky, so the world is bigger than what's built. Each stands where it's said,
## by the hand it's on from where the traveller ends (as a thing's `at` at stretch -1), as wide and
## tall as said; one said further off than the view reaches is drawn nearer and smaller, the same size
## to the eye. Its shape is only its width and height (a soft hump, ragged when it's wide); what it is
## stays words, never a kind picked in code (golden rule 3). Unlit, its colour as said, darkened as the
## sun goes down like the far land. The newest said scene's skyline only, as there's one sky (not
## the newest scene's: travelling, that's always more of the same, which says nothing far off, and the
## mountains said were never seen: Russell, 22 Dec); it stays till the next said scene says its own.
## Far things barely move as you go, so the skyline goes with the traveller: each stands where it's
## said from where they are now, in the same direction. A child of SceneDaylight, which says how high
## the sun is now (`sun`); the skyline itself (`FarOff`) is the ride's.

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
## How near and far a silhouette is drawn (m): past the drawn ground, inside the view (the camera's 4,000).
const NEAREST_M := 600.0
const FARTHEST_M := 3500.0
## Columns across a silhouette's top.
const COLUMNS := 32
## How often it looks (s).
const EVERY := 0.5

var ride: Node
## How high the sun is now (degrees), set by SceneDaylight; INF before it's known.
var sun := INF
## The skyline (the ride's child, from the newest said scene).
var far: Node3D = null
var _due := 0.0
var _shade := INF
## The said scene the skyline's from, and that scene's way's end where it was drawn (in the world).
var _from: Node = null
var _end := Vector3.ZERO


func _process(delta: float) -> void:
	follow()
	_due -= delta
	if _due > 0.0:
		return
	_due = EVERY
	step()


## The skyline kept about the traveller: each far thing where it's said from where they are now.
func follow() -> void:
	if far == null or not is_instance_valid(far) or ride == null or ride.get("vehicle") == null:
		return
	var at: Vector3 = ride.vehicle.global_position
	far.global_position = (far.get_meta("origin") as Vector3) + Vector3(at.x - _end.x, 0.0, at.z - _end.z)


## The newest said scene gets its skyline (drawn once, the last one gone), and it's shaded for the sun now.
func step() -> void:
	if ride == null or ride.scenes.is_empty():
		return
	var k: int = ride.newest_said() if ride.has_method("newest_said") else ride.scenes.size() - 1
	if k < 0:
		return
	var node := ride.scenes[k]["node"] as Node3D
	if node != _from and is_instance_valid(node):
		_from = node
		if far != null and is_instance_valid(far):
			far.queue_free()
		var way: Dictionary = node.get_meta("way", {})
		far = skyline(ride.scenes[k]["answer"], way)
		ride.add_child(far)
		far.global_transform = node.global_transform
		far.set_meta("origin", far.global_position)
		_end = node.to_global(way["points"][-1]) if not way.get("points", []).is_empty() else node.global_position
		_shade = INF
		follow()
	if far == null or not is_instance_valid(far):
		return
	var shade := darkness(sun)
	if absf(shade - _shade) > 0.01:
		_shade = shade
		for each in far.get_children():
			var drawn := each as MeshInstance3D
			(drawn.material_override as StandardMaterial3D).albedo_color = (drawn.get_meta("colour") as Color).darkened(shade)


## How much darker the far things are for the sun's height, as the far land is (scene_drawer.gd's light).
static func darkness(sun_deg: float) -> float:
	var up := clampf(sin(deg_to_rad(sun_deg if sun_deg < INF else 40.0)), 0.0, 1.0)
	return 0.55 * (1.0 - up)


## A scene's skyline: a FarOff node with a silhouette for each far thing its answer says.
static func skyline(answer: Dictionary, way: Dictionary) -> Node3D:
	var out := Node3D.new()
	out.name = "FarOff"
	if way.get("points", []).is_empty():
		return out
	var end: Vector3 = way["points"][-1]
	for each in SceneDrawer._dicts(answer.get("far_off", [])):
		var said_m := maxf(SceneDrawer._num(each.get("distance_m", 0.0)), 1.0)
		var at_m := clampf(said_m, NEAREST_M, FARTHEST_M)
		var shrink := at_m / said_m  # the same size to the eye, wherever it's drawn
		var spot: Vector3 = SceneDrawer.place_of({"stretch": -1, "bearing_deg": each.get("bearing_deg", 0.0), "distance_m": at_m}, way)[0]
		var width := maxf(SceneDrawer._num(each.get("width_m", 0.0)) * shrink, 1.0)
		var height := maxf(SceneDrawer._num(each.get("height_m", 0.0)) * shrink, 1.0)
		var drawn := MeshInstance3D.new()
		drawn.mesh = silhouette(width, height, hash(str(each.get("what", ""))))
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		var colour := SceneDrawer._colour(each.get("colour", ""), SceneDrawer.UNSAID)
		paint.albedo_color = colour
		drawn.material_override = paint
		drawn.set_meta("colour", colour)
		drawn.set_meta("what", str(each.get("what", "")))
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drawn.position = Vector3(spot.x, end.y, spot.z)
		var facing := Vector3(end.x - spot.x, 0.0, end.z - spot.z)
		if facing.length() > 0.01:
			drawn.basis = Basis.looking_at(-facing.normalized(), Vector3.UP)  # its face toward where the traveller is
		out.add_child(drawn)
	return out


## A flat silhouette width wide and height tall, standing on its middle bottom: a soft hump, its top
## ragged (seeded) the wider it is than tall; its foot sunk a little so it meets the land.
static func silhouette(width: float, height: float, seed_from: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_from
	var ragged := clampf((width / height - 1.0) * 0.04, 0.0, 0.2)
	var bumps := []
	for i in 4:
		bumps.append([rng.randf_range(1.0, 4.0), rng.randf_range(0.0, TAU)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foot := -height * 0.1
	for i in COLUMNS:
		var u0 := float(i) / COLUMNS * 2.0 - 1.0
		var u1 := float(i + 1) / COLUMNS * 2.0 - 1.0
		var top0 := _top(u0, height, ragged, bumps)
		var top1 := _top(u1, height, ragged, bumps)
		var a := Vector3(u0 * width * 0.5, foot, 0.0)
		var b := Vector3(u1 * width * 0.5, foot, 0.0)
		var c := Vector3(u1 * width * 0.5, top1, 0.0)
		var d := Vector3(u0 * width * 0.5, top0, 0.0)
		for v in [a, b, c, a, c, d]:
			st.add_vertex(v)
	return st.commit()


## How high the top is across a silhouette (u from -1 to 1): a soft hump, with its bumps.
static func _top(u: float, height: float, ragged: float, bumps: Array) -> float:
	var hump := pow(cos(u * PI * 0.5), 1.5)
	var rough := 0.0
	for bump in bumps:
		rough += sin(u * PI * float(bump[0]) + float(bump[1]))
	return maxf(height * hump * (1.0 + ragged * rough * 0.5), 0.0)
