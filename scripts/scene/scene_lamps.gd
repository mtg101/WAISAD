extends Node
# gdlint: disable=max-line-length
## Signs of people before people (Russell, 22 Dec; draft 46): lamps lit in windows. Each thing says how
## many of its ones have a lamp lit now (`lit_windows`) and whether its people light lamps as it gets
## dark (`lit_at_dusk`); the first lit_windows of its ones glow from the start, and as the sun goes
## down past DUSK_FROM_DEG to DUSK_TO_DEG each of the rest lights at its own moment (seeded by the
## thing's words, so the same each play), one by one down a village. A lamp is two warm windows on the
## side of the thing that faces the way and a little light spilling from them, brighter the darker it
## is. Nothing here decides what has lamps: the answer says (golden rules 3 and 4). A child of
## SceneDaylight, which says how high the sun is now (`sun`).

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const SceneNames = preload("res://scripts/scene/scene_names.gd")
## Lamps come on between these heights of the sun (degrees), each of its ones at its own.
const DUSK_FROM_DEG := 6.0
const DUSK_TO_DEG := -4.0
## How often it looks (s), and at most how many lamps are lit at once (the nearest the traveller).
const EVERY := 0.5
const MOST := 32
const WARM := Color(1.0, 0.72, 0.38)

var ride: Node
## How high the sun is now (degrees), set by SceneDaylight; INF before it's known (no dusk lamps).
var sun := INF
var _due := 0.0


func _process(delta: float) -> void:
	_due -= delta
	if _due > 0.0:
		return
	_due = EVERY
	step()


## Lights and puts out every scene's lamps as said, the nearest MOST of them.
func step() -> void:
	if ride == null:
		return
	var shown := []
	for scene in ride.scenes:
		var node := scene["node"] as Node3D
		var made := node.get_node_or_null("Made") if is_instance_valid(node) else null
		if made == null:
			continue
		var placed: Array = made.get_meta("placed", [])
		var things: Array = scene["answer"].get("things", [])
		if placed.size() != things.size():
			continue
		for i in placed.size():
			if is_instance_valid(placed[i]) and things[i] is Dictionary:
				shown.append_array(_lit_ones(placed[i], things[i], node))
	var at: Vector3 = ride.vehicle.global_position
	shown.sort_custom(func(x: Node3D, y: Node3D) -> bool: return x.global_position.distance_to(at) < y.global_position.distance_to(at))
	var glow := brightness(sun)
	for k in shown.size():
		var lamp: Node3D = shown[k]
		lamp.visible = k < MOST
		_brighten(lamp, glow)


## A thing's ones lit now: their lamps (made where missing), the rest put out.
func _lit_ones(group: Node3D, thing: Dictionary, scene_node: Node3D) -> Array:
	var now := int(SceneDrawer._num(thing.get("lit_windows", 0)))
	var at_dusk := bool(thing.get("lit_at_dusk", false))
	var out := []
	var k := 0
	for piece in group.get_children():
		if not piece is Node3D or piece is Label3D:
			continue
		var on := lit(k, now, at_dusk, sun, thing)
		k += 1
		var lamp := (piece as Node3D).get_node_or_null("Lamp") as Node3D
		if on and lamp == null:
			lamp = _lamp(piece, scene_node)
		if lamp != null:
			lamp.visible = on
			if on:
				out.append(lamp)
	return out


## Whether the k-th one of a thing has its lamp lit: one of the first `now` said lit, or it lights at
## dusk and the sun's gone below its own moment.
static func lit(k: int, now: int, at_dusk: bool, sun_deg: float, thing: Dictionary) -> bool:
	return k < now or (at_dusk and sun_deg < moment(thing, k))


## The height of the sun (degrees) the k-th one of a thing lights its lamp at: between DUSK_FROM_DEG
## and DUSK_TO_DEG, its own, the same each play.
static func moment(thing: Dictionary, k: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(thing.get("what", "")) + "#" + str(k))
	return lerpf(DUSK_FROM_DEG, DUSK_TO_DEG, rng.randf())


## How bright a lamp shows for the sun's height: faint by day, full in the dark.
static func brightness(sun_deg: float) -> float:
	var up := clampf(sin(deg_to_rad(sun_deg if sun_deg < INF else 40.0)) * 3.0, 0.0, 1.0)
	return lerpf(1.0, 0.15, up)


## Two warm windows on the side of a piece that faces its scene's way, and light spilling from them;
## a child of the piece, so it goes where the piece goes.
func _lamp(piece: Node3D, scene_node: Node3D) -> Node3D:
	var box := SceneNames._box(piece)
	var centre := box.get_center()
	var toward := _toward_way(centre, scene_node)
	var half := absf(toward.x) * box.size.x * 0.5 + absf(toward.z) * box.size.z * 0.5
	var lamp := Node3D.new()
	lamp.name = "Lamp"
	piece.add_child(lamp)
	var face := centre + toward * (half + 0.05)
	face.y = box.position.y + box.size.y * 0.35
	lamp.global_transform = Transform3D(Basis.looking_at(-toward, Vector3.UP), face)  # its +z out from the face
	var across := maxf(minf(box.size.x, box.size.z), 1.0)
	for side in [-1.0, 1.0]:
		var window := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(clampf(across * 0.14, 0.4, 1.0), clampf(box.size.y * 0.18, 0.5, 1.2))
		window.mesh = quad
		var glass := StandardMaterial3D.new()
		glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		glass.albedo_color = WARM
		window.material_override = glass
		window.position = Vector3(side * across * 0.22, 0.0, 0.0)
		window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_child(window)
	var spill := OmniLight3D.new()
	spill.light_color = WARM
	spill.omni_range = clampf(box.size.y * 1.5, 4.0, 12.0)
	spill.position = Vector3(0.0, 0.0, 1.0)
	lamp.add_child(spill)
	return lamp


static func _brighten(lamp: Node3D, glow: float) -> void:
	for part in lamp.get_children():
		if part is OmniLight3D:
			(part as OmniLight3D).light_energy = 1.5 * glow
		elif part is MeshInstance3D:
			((part as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = WARM.darkened(0.55 * (1.0 - glow))


## The flat way from a point to the nearest of its scene's way (out to the side when it's on it).
static func _toward_way(from: Vector3, scene_node: Node3D) -> Vector3:
	var way: Dictionary = scene_node.get_meta("way", {})
	var best := Vector3.ZERO
	var best_d := INF
	var points: Array = way.get("points", [])
	for i in range(0, points.size(), 5):
		var p := scene_node.to_global(points[i])
		var d := Vector2(p.x - from.x, p.z - from.z).length()
		if d < best_d:
			best_d = d
			best = p
	var toward := Vector3(best.x - from.x, 0.0, best.z - from.z)
	return toward.normalized() if toward.length() > 0.01 else Vector3.FORWARD
