extends Node
# gdlint: disable=max-line-length
## Far-off figures as painted cards (Russell, 22 Dec: signs of people before people). A small thing
## (no taller than SMALL_M: a walker, a dog, a cart) further than FAR_M from the view is drawn as its
## own picture, the one its shape was made from, on a card that turns to face the view, instead of
## its shape: a painted figure on a far lane, and cheaper. Nearer, it's its shape again. Which things
## is only their size and distance, never what they are (golden rule 3); a thing with no picture yet
## keeps its shape. The picture's flat background (one bright colour the picture's question let the
## image model choose) is made clear once per picture, off the game's thread (`clear`: the colour round
## its border, cleared in from the edges so the thing's own colours stay); till it's done the thing
## keeps its shape. A child of the game.

const SceneNames = preload("res://scripts/scene/scene_names.gd")
const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
## Things this tall or less (m) are drawn as cards past FAR_M (m).
const SMALL_M := 3.0
const FAR_M := 90.0
## How much of a picture's height the thing fills (it's painted with a margin round it).
const FILLS := 0.8
## How often it looks (s).
const EVERY := 0.5
## How near the background's colour a pixel must be to be cleared (as Color distance, 0 to about 1.7).
const NEAR_KEY := 0.22

## Each picture's file, cleared of its background, as a texture (kept: one per picture).
static var _cleared := {}
## Pictures being cleared: their file to [the worker's task, the image it clears].
static var _clearing := {}
## Each made shape's picture's file ("" none), as found (looked for once).
static var _pictures := {}

var game: Node
var ride: Node
var _due := 0.0


func _ready() -> void:
	game = get_parent()
	if ride == null and game.get("ride") != null:
		ride = game.ride


func _process(delta: float) -> void:
	_due -= delta
	if _due > 0.0:
		return
	_due = EVERY
	step()


## Every small thing's ones: a card past FAR_M from the view, its shape nearer.
func step() -> void:
	if ride == null:
		return
	var eye: Vector3 = ride.camera.global_position
	var designs: Dictionary = game.get("designs") if game.get("designs") is Dictionary else {}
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
			if not is_instance_valid(placed[i]) or not things[i] is Dictionary:
				continue
			var height := SceneDrawer._vec(things[i].get("size_m", []), Vector3.ONE).z
			var picture := picture_of(designs.get(str(things[i].get("what", "")), {}))
			if height > SMALL_M or picture == "":
				continue
			for piece in (placed[i] as Node3D).get_children():
				if piece is Node3D and not piece is Label3D:
					_show(piece, SceneNames._box(piece).get_center().distance_to(eye) > FAR_M, picture, height)


## The picture a design's shape was made from ("" if none yet): beside its .glb, as a .png.
static func picture_of(design: Dictionary) -> String:
	var glb := str(design.get("made", ""))
	if glb == "" or not glb.ends_with(".glb"):
		return ""
	if not _pictures.has(glb):
		var png := glb.trim_suffix(".glb").trim_suffix("_whole") + ".png"
		_pictures[glb] = png if FileAccess.file_exists(png) else ""
	return _pictures[glb]


## A piece as its card (far) or its shape (near).
func _show(piece: Node3D, far: bool, picture: String, height: float) -> void:
	var card := piece.get_node_or_null("Card") as MeshInstance3D
	if far and card == null:
		card = _card(piece, picture, height)
		if card == null:
			return
	for part in piece.get_children():
		if part is GeometryInstance3D and part != card and part.name != "Lamp":
			(part as GeometryInstance3D).visible = not far
	if card != null:
		card.visible = far


## A card of the picture, as tall as the thing with its margin, standing on the piece's base.
static func _card(piece: Node3D, picture: String, height: float) -> MeshInstance3D:
	var texture := cleared(picture)
	if texture == null:
		return null
	var tall := height / FILLS
	var card := MeshInstance3D.new()
	card.name = "Card"
	var quad := QuadMesh.new()
	quad.size = Vector2(tall * texture.get_width() / float(texture.get_height()), tall)
	card.mesh = quad
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = texture
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	paint.alpha_scissor_threshold = 0.5
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 1.0
	card.material_override = paint
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.add_child(card)
	var base := SceneNames._box(piece).position.y
	card.global_position = Vector3(piece.global_position.x, base + tall * 0.5 - tall * (1.0 - FILLS) * 0.5, piece.global_position.z)
	return card


## A picture with its background made clear, as a texture: null till it's ready (cleared on a worker,
## started the first time it's wanted), or if it can't be read.
static func cleared(picture: String) -> Texture2D:
	if _cleared.has(picture):
		return _cleared[picture]
	if not _clearing.has(picture):
		var image := Image.load_from_file(picture)
		if image == null or image.is_empty():
			_cleared[picture] = null
			return null
		image.convert(Image.FORMAT_RGBA8)
		_clearing[picture] = [WorkerThreadPool.add_task(clear.bind(image)), image]
		return null
	var task: int = _clearing[picture][0]
	if not WorkerThreadPool.is_task_completed(task):
		return null
	WorkerThreadPool.wait_for_task_completion(task)
	var texture := ImageTexture.create_from_image(_clearing[picture][1])
	_clearing.erase(picture)
	_cleared[picture] = texture
	return texture


## Clears an image's flat background in place: the colour most of its border is (`key`), cleared in
## from the edges while it stays within NEAR_KEY of it, so the same colour inside the thing stays.
static func clear(image: Image) -> void:
	var w := image.get_width()
	var h := image.get_height()
	var ground := key(image)
	var seen := PackedByteArray()
	seen.resize(w * h)
	var todo := PackedInt32Array()
	for x in w:
		todo.append(x)
		todo.append((h - 1) * w + x)
	for y in h:
		todo.append(y * w)
		todo.append(y * w + w - 1)
	while not todo.is_empty():
		var at := todo[todo.size() - 1]
		todo.resize(todo.size() - 1)
		if seen[at] == 1:
			continue
		seen[at] = 1
		var x := at % w
		var y := int(at / float(w))
		var c := image.get_pixel(x, y)
		if Vector3(c.r - ground.r, c.g - ground.g, c.b - ground.b).length() > NEAR_KEY:
			continue
		image.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
		if x > 0:
			todo.append(at - 1)
		if x < w - 1:
			todo.append(at + 1)
		if y > 0:
			todo.append(at - w)
		if y < h - 1:
			todo.append(at + w)


## The colour most of an image's border is (its flat background), by the middle value of each channel.
static func key(image: Image) -> Color:
	var reds := []
	var greens := []
	var blues := []
	var w := image.get_width()
	var h := image.get_height()
	for i in range(0, 2 * (w + h), 3):
		var c := image.get_pixel(i % w, 0) if i < w else (image.get_pixel(i - w, h - 1) if i < 2 * w else (image.get_pixel(0, (i - 2 * w) % h) if i < 2 * w + h else image.get_pixel(w - 1, (i - 2 * w - h) % h)))
		reds.append(c.r)
		greens.append(c.g)
		blues.append(c.b)
	for each in [reds, greens, blues]:
		each.sort()
	var mid := int(reds.size() / 2.0)
	return Color(reds[mid], greens[mid], blues[mid])
