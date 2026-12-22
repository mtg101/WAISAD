extends Node
# gdlint: disable=max-line-length
## A horizon with things on it (Russell, 22 Dec; draft 46): what the storyteller says is seen far off
## past the scene (`far_off`: blue hills, a cathedral spire, smoke over a village), drawn as soft
## silhouettes against the sky, so the world is bigger than what's built. Each stands where it's said,
## by the hand it's on from where the traveller ends (as a thing's `at` at stretch -1), as wide and
## tall as said; one said further off than the view reaches is drawn nearer and smaller, the same size
## to the eye. Its shape is only its width and height (a soft hump, ragged when it's wide); what it is
## stays words, never a kind picked in code (golden rule 3). Unlit, its colour as said, darkened as the
## sun goes down like the far land. The newest scene's skyline only, as there's one sky. A child of
## SceneDaylight, which says how high the sun is now (`sun`).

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
var _due := 0.0
var _shade := INF


func _process(delta: float) -> void:
	_due -= delta
	if _due > 0.0:
		return
	_due = EVERY
	step()


## The newest scene gets its skyline (drawn once), older ones lose theirs, and it's shaded for the sun now.
func step() -> void:
	if ride == null or ride.scenes.is_empty():
		return
	for k in ride.scenes.size():
		var node := ride.scenes[k]["node"] as Node3D
		if not is_instance_valid(node):
			continue
		var old := node.get_node_or_null("FarOff")
		if k < ride.scenes.size() - 1:
			if old != null:
				old.queue_free()
			continue
		if old == null:
			old = skyline(ride.scenes[k]["answer"], node.get_meta("way", {}))
			node.add_child(old)
			_shade = INF
		var shade := darkness(sun)
		if absf(shade - _shade) > 0.01:
			_shade = shade
			for each in old.get_children():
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
	for far in SceneDrawer._dicts(answer.get("far_off", [])):
		var said_m := maxf(SceneDrawer._num(far.get("distance_m", 0.0)), 1.0)
		var at_m := clampf(said_m, NEAREST_M, FARTHEST_M)
		var shrink := at_m / said_m  # the same size to the eye, wherever it's drawn
		var spot: Vector3 = SceneDrawer.place_of({"stretch": -1, "bearing_deg": far.get("bearing_deg", 0.0), "distance_m": at_m}, way)[0]
		var width := maxf(SceneDrawer._num(far.get("width_m", 0.0)) * shrink, 1.0)
		var height := maxf(SceneDrawer._num(far.get("height_m", 0.0)) * shrink, 1.0)
		var drawn := MeshInstance3D.new()
		drawn.mesh = silhouette(width, height, hash(str(far.get("what", ""))))
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		var colour := SceneDrawer._colour(far.get("colour", ""), SceneDrawer.UNSAID)
		paint.albedo_color = colour
		drawn.material_override = paint
		drawn.set_meta("colour", colour)
		drawn.set_meta("what", str(far.get("what", "")))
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
