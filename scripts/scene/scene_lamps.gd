extends Node
# gdlint: disable=max-line-length
## Lights as things (Russell, 22 Dec; draft 47): what the storyteller says gives light (a lamp over a
## door, a glowing window, a brazier, a forge's fire: `gives_light`) glows in its own colours and casts
## its light (`light_colour`); "now" from the start, "from dusk" each of its ones at its own moment as
## the sun goes down past DUSK_FROM_DEG to DUSK_TO_DEG (seeded by its words, so the same each play),
## one by one down a village. One that hangs on another (`hangs_on`: a lit window, a lamp on a wall)
## goes on that one's wall facing the way, at its said height up it, where a ray meets the model (the
## box round a building stands out past its walls by the eaves), several spread across it. Its light
## is the scene's child, not the piece's (a made piece is stretched unevenly: a light under it was
## sheared). Nothing here decides what gives light: the answer says (golden rules 3 and 4). Draft
## 46's lit windows were rectangles at guessed spots on buildings whose windows are only painted on.
## A child of SceneDaylight, which says how high the sun is now (`sun`).

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const SceneNames = preload("res://scripts/scene/scene_names.gd")
const Language = preload("res://scripts/narration/language.gd")
## Lights from dusk come on between these heights of the sun (degrees), each of its ones at its own.
const DUSK_FROM_DEG := 6.0
const DUSK_TO_DEG := -4.0
## How often it looks (s), and at most how many lights cast light at once (the nearest the traveller).
const EVERY := 0.5
const MOST := 32
## A light whose colour isn't said.
const WARM := Color(1.0, 0.72, 0.38)

var ride: Node
## How high the sun is now (degrees), set by SceneDaylight; INF before it's known (no dusk lights).
var sun := INF
var _due := 0.0
## Each lit piece and its light: [piece, OmniLight3D], the light freed when its piece goes.
var _lights: Array = []


func _process(delta: float) -> void:
	_due -= delta
	if _due > 0.0:
		return
	_due = EVERY
	step()


## Lights and puts out every scene's lights as said, the nearest MOST casting light.
func step() -> void:
	if ride == null:
		return
	_lights = _lights.filter(func(pair: Array) -> bool:
		if is_instance_valid(pair[0]):
			return true
		if is_instance_valid(pair[1]):
			(pair[1] as Node).queue_free()
		return false)
	var glow := brightness(sun)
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
			if is_instance_valid(placed[i]) and things[i] is Dictionary and str(things[i].get("gives_light", "")) in [Language.LIT_NOW, Language.LIT_FROM_DUSK]:
				shown.append_array(_lit_ones(placed[i], things[i], _whole(things, placed, things[i]), node, glow))
	var at: Vector3 = ride.vehicle.global_position
	shown.sort_custom(func(x: Node3D, y: Node3D) -> bool: return x.global_position.distance_to(at) < y.global_position.distance_to(at))
	for k in shown.size():
		var light: OmniLight3D = shown[k]
		light.visible = k < MOST and glow > 0.02
		light.light_energy = 1.5 * glow


## The group a thing hangs on (its `hangs_on` id), or null.
static func _whole(things: Array, placed: Array, thing: Dictionary) -> Node3D:
	var id := str(thing.get("hangs_on", "")).strip_edges()
	for k in things.size():
		if id != "" and things[k] is Dictionary and str(things[k].get("id", "")) == id and is_instance_valid(placed[k]):
			return placed[k]
	return null


## A thing's ones: hung on their whole once, glowing or not as they're lit now; the lights of those lit.
func _lit_ones(group: Node3D, thing: Dictionary, whole: Node3D, scene_node: Node3D, glow: float) -> Array:
	var ones := _pieces(group)
	var walls := _pieces(whole) if whole != null else []
	var colour := SceneDrawer._colour(thing.get("light_colour", ""), WARM)
	var out := []
	for k in ones.size():
		var piece: Node3D = ones[k]
		var wall: Node3D = walls[k % walls.size()] if not walls.is_empty() else null
		var shape := SceneNames._box(wall).size if wall != null else Vector3.ZERO
		var on_now := "%d %s %s" % [wall.get_instance_id(), shape.snapped(Vector3.ONE * 0.1), SceneNames._box(piece).size.snapped(Vector3.ONE * 0.1)] if wall != null else ""
		if wall != null and shape.y >= 0.5 and str(piece.get_meta("hung", "")) != on_now:  # hung again as what it's on takes its made shape and as both grow in
			var per := ceili(float(ones.size()) / walls.size())
			if hang(piece, wall, SceneDrawer._num(_at(thing).get("height_m", 0.0)), floori(float(k) / walls.size()), per, scene_node):
				piece.set_meta("hung", on_now)
		var on := lit(k, str(thing.get("gives_light", "no")), sun, thing)
		_glow(piece, colour, glow if on else 0.0)
		if on:
			out.append(_light_of(piece, colour, scene_node))
	return out


static func _at(thing: Dictionary) -> Dictionary:
	return thing.get("at", {}) if thing.get("at", {}) is Dictionary else {}


static func _pieces(group: Node3D) -> Array:
	return group.get_children().filter(func(c: Node) -> bool: return c is Node3D and not c is Label3D)


## Whether the k-th one of a thing is lit: all of one lit now, and one lit from dusk once the sun's
## gone below its own moment.
static func lit(k: int, gives: String, sun_deg: float, thing: Dictionary) -> bool:
	return gives == Language.LIT_NOW or (gives == Language.LIT_FROM_DUSK and sun_deg < moment(thing, k))


## The height of the sun (degrees) the k-th one of a thing is lit at: between DUSK_FROM_DEG and
## DUSK_TO_DEG, its own, the same each play.
static func moment(thing: Dictionary, k: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(thing.get("what", "")) + "#" + str(k))
	return lerpf(DUSK_FROM_DEG, DUSK_TO_DEG, rng.randf())


## How bright a light shows for the sun's height: not at all by day (above about 15°), full in the dark.
static func brightness(sun_deg: float) -> float:
	return 1.0 - clampf(sin(deg_to_rad(sun_deg if sun_deg < INF else 40.0)) * 4.0, 0.0, 1.0)


## A piece put on its whole's wall facing the way, `up` metres up it, the k-th of `per` on that wall
## spread across it, turned out from the wall. Whether a wall was met.
static func hang(piece: Node3D, whole: Node3D, up: float, k: int, per: int, scene_node: Node3D) -> bool:
	var box := SceneNames._box(whole)
	var centre := box.get_center()
	var toward := _toward_way(centre, scene_node)
	var side_way := toward.cross(Vector3.UP).normalized()
	var half := absf(toward.x) * box.size.x * 0.5 + absf(toward.z) * box.size.z * 0.5
	var across := absf(side_way.x) * box.size.x + absf(side_way.z) * box.size.z
	var y := clampf(box.position.y + up, box.position.y + 0.3, box.end.y - 0.3)
	var from := Vector3(centre.x, y, centre.z) + toward * (half + 2.0) + side_way * across * 0.7 * ((k + 0.5) / maxi(per, 1) - 0.5)
	var hit := on_wall(whole, from, -toward)
	if hit.is_empty():
		return false
	var out: Vector3 = hit["normal"]
	out = Vector3(out.x, 0.0, out.z).normalized() if Vector2(out.x, out.z).length() > 0.3 else toward
	var turned := (piece.get_parent() as Node3D).global_basis.orthonormalized().inverse() * Basis(Vector3.UP, -atan2(out.z, out.x))
	piece.basis = turned * Basis.from_scale(piece.scale)  # its front (+x) out from the wall, in its group (which grows in)
	var own := SceneNames._box(piece)
	var depth := absf(out.x) * own.size.x + absf(out.z) * own.size.z
	piece.global_position += (hit["position"] as Vector3) + out * (depth * 0.5 + 0.02) - own.get_center()
	return true


## A piece glowing in its own colours (or its light's, with no picture), as bright as given: 0 dark.
static func _glow(piece: Node3D, colour: Color, glow: float) -> void:
	if not piece.has_meta("glows"):
		var glows := []
		var meshes := piece.find_children("*", "MeshInstance3D", true, false)
		if piece is MeshInstance3D:
			meshes.append(piece)
		for each in meshes:
			var mesh := each as MeshInstance3D
			if mesh.material_override != null:  # one for the whole mesh (a block's colour): it wins over a surface's
				mesh.material_override = _lit_up(mesh.material_override, colour)
				glows.append(mesh.material_override)
				continue
			for s in mesh.get_surface_override_material_count():
				var lit_up := _lit_up(mesh.get_active_material(s), colour)
				mesh.set_surface_override_material(s, lit_up)
				glows.append(lit_up)
		piece.set_meta("glows", glows)
	for each in piece.get_meta("glows"):
		(each as StandardMaterial3D).emission_energy_multiplier = 0.3 + 1.7 * glow if glow > 0.0 else 0.0


## A copy of a material that can glow: in its own picture's colours, or the light's with none.
static func _lit_up(was: Material, colour: Color) -> StandardMaterial3D:
	var lit_up := (was as StandardMaterial3D).duplicate() as StandardMaterial3D if was is StandardMaterial3D else StandardMaterial3D.new()
	lit_up.emission_enabled = true
	lit_up.emission = Color.WHITE if lit_up.albedo_texture != null else colour
	lit_up.emission_texture = lit_up.albedo_texture
	return lit_up


## A lit piece's light, made once: the scene's child, just out from the piece, its said colour.
func _light_of(piece: Node3D, colour: Color, scene_node: Node3D) -> OmniLight3D:
	if piece.has_meta("light") and is_instance_valid(piece.get_meta("light")):
		return piece.get_meta("light")
	var box := SceneNames._box(piece)
	var light := OmniLight3D.new()
	light.light_color = colour
	light.omni_range = clampf(box.get_longest_axis_size() * 6.0, 3.0, 12.0)
	scene_node.add_child(light)
	light.global_position = box.get_center() + (piece.global_basis.x.normalized() if piece.has_meta("hung") else Vector3.UP) * 0.6
	piece.set_meta("light", light)
	_lights.append([piece, light])
	return light


## Where a ray from a point along a way first meets a piece's own surface: {"position", "normal"} in
## the world, {} when it meets nothing. Each mesh's triangles are found once (Godot keeps them).
static func on_wall(piece: Node3D, from: Vector3, way: Vector3) -> Dictionary:
	var best := {}
	var nearest := INF
	var meshes := piece.find_children("*", "MeshInstance3D", true, false)
	if piece is MeshInstance3D:
		meshes.append(piece)
	for each in meshes:
		var mesh := each as MeshInstance3D
		if mesh.mesh == null:
			continue
		var faces := mesh.mesh.generate_triangle_mesh()
		if faces == null:
			continue
		var back := mesh.global_transform.affine_inverse()
		var hit := faces.intersect_ray(back * from, back.basis * way)
		if hit.is_empty():
			continue
		var at: Vector3 = mesh.global_transform * (hit["position"] as Vector3)
		if at.distance_to(from) < nearest:
			nearest = at.distance_to(from)
			var normal: Vector3 = (mesh.global_transform.basis.inverse().transposed() * (hit["normal"] as Vector3)).normalized()
			best = {"position": at, "normal": normal if normal.dot(way) < 0.0 else -normal}
	return best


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
