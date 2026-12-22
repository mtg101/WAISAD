extends Node
# gdlint: disable=max-line-length
## Inspecting a thing at a place (golden rule 6, widened 22 Dec: stopped, the view may circle a thing
## picked to inspect it; the traveller stays where they are and nothing in the story changes). A
## child of the game. Only while stopped:
##   A on the pad picks the thing under the dot in the middle of the screen, a click the thing under the
##   mouse; its name shows over it and the view glides round to circle it (SceneRide.circle).
##   The left stick circles it across and comes nearer or further up and down (the wheel too; the
##   left and right arrow keys circle); the right stick still looks round.
##   LB and RB hop to the next nearer or further thing from the traveller; B, clicking the right stick
##   or the middle button goes back to what's ridden, and so does setting off.
## Things are picked by where their pieces are on the screen (each piece of each thing drawn, as
## SceneNames names them): no colliders. Logged: `inspect`.

const SceneRide = preload("res://scripts/scene/scene_ride.gd")
const SceneNames = preload("res://scripts/scene/scene_names.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## Things further than this from the camera (m) can't be picked.
const MOST_M := 150.0
## A thing whose middle is this near the dot or the mouse (px) is picked if nothing's under it.
const PICK_PX := 90.0
## The dot: white with nothing to pick under it, green with something (Russell, 22 Dec).
const DOT_FREE := Color(1, 1, 1, 0.7)
const DOT_ON := Color(0.35, 0.95, 0.35, 0.95)
## How often the dot looks for what's under it (s): finding it measures every piece on screen.
const DOT_EVERY := 0.1

var game: Node
var ride: SceneRide
## The piece being inspected (one piece of a thing: one cottage of three), and its thing's words.
var held: Node3D = null
var held_words := ""
var _label := Label3D.new()
var _dot := ColorRect.new()
var _dot_wait := 0.0


func _ready() -> void:
	game = get_parent()
	if ride == null and game.get("ride") is SceneRide:
		ride = game.ride
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.fixed_size = true
	_label.pixel_size = 0.0014
	_label.font_size = 30
	_label.outline_size = 12
	_label.visible = false
	add_child(_label)
	var layer := CanvasLayer.new()
	add_child(layer)
	_dot.size = Vector2(6, 6)
	_dot.color = DOT_FREE
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.visible = false
	layer.add_child(_dot)


func _process(delta: float) -> void:
	if ride == null:
		return
	var stopped := ride.stopped() and not ride.scenes.is_empty()
	_dot.visible = stopped and not Input.get_connected_joypads().is_empty()  # inspecting too: look round to put it on the next thing
	_dot.position = get_viewport().get_visible_rect().size * 0.5 - _dot.size * 0.5
	_dot_wait -= delta
	if _dot.visible and _dot_wait <= 0.0:
		_dot_wait = DOT_EVERY
		_dot.color = dot_colour()
	if held == null:
		return
	if not stopped:
		let_go()  # setting off: back behind what's ridden
		return
	if not is_instance_valid(held):
		_find_again()
		if held == null:
			return
	var box := SceneNames._box(held)
	ride.orbit_centre = box.get_center()
	_label.global_position = Vector3(box.get_center().x, box.end.y + 0.8, box.get_center().z)
	var turn: float = game.look_stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y).x if game.has_method("look_stick") else 0.0
	if _keys_free():
		turn += (1.0 if Input.is_key_pressed(KEY_RIGHT) else 0.0) - (1.0 if Input.is_key_pressed(KEY_LEFT) else 0.0)
	ride.orbit_turn = clampf(turn, -1.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if ride == null or not event.is_pressed() or _menu_open():
		return
	var done := true
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A:
		done = pick_at(get_viewport().get_visible_rect().size * 0.5)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		done = pick_at(event.position)
	elif (event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_B, JOY_BUTTON_RIGHT_STICK]) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE):
		done = held != null
		let_go()
	elif event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		done = held != null and hop(1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
	else:
		done = false
	if done:
		get_viewport().set_input_as_handled()


## Inspects the thing at a point on the screen, if stopped and there's one there: whether it did.
func pick_at(point: Vector2) -> bool:
	if not ride.stopped():
		return false
	var piece := under(point)
	if piece == null:
		return false
	hold(piece)
	return true


## The dot's colour: green when A would pick something new under it, else white.
func dot_colour() -> Color:
	var piece := under(get_viewport().get_visible_rect().size * 0.5)
	return DOT_ON if piece != null and piece != held else DOT_FREE


## The piece at a point on the screen: the smallest whose box covers it on screen, else the nearest
## middle within PICK_PX; null if none.
func under(point: Vector2) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	for piece in pieces():
		var rect := _on_screen(piece)
		if rect.size == Vector2.ZERO:
			continue
		var score := INF
		if rect.has_point(point):
			score = rect.get_area()
		elif rect.get_center().distance_to(point) < PICK_PX:
			score = 1e9 + rect.get_center().distance_to(point)  # only if nothing's under the point
		if score < best_score:
			best_score = score
			best = piece
	return best


## Inspects a piece: the view circles it, its name over it.
func hold(piece: Node3D) -> void:
	held = piece
	held_words = _words(piece)
	_label.text = held_words
	_label.visible = true
	ride.circle(SceneNames._box(piece).get_center())
	RunLog.write("inspect", {"what": held_words})


## The next thing further from the traveller (1) or nearer (-1), round to the first: whether there was one.
func hop(by: int) -> bool:
	var all := pieces()
	if all.size() < 2:
		return false
	var at := ride.vehicle.global_position
	all.sort_custom(func(x: Node3D, y: Node3D) -> bool: return SceneNames._box(x).get_center().distance_to(at) < SceneNames._box(y).get_center().distance_to(at))
	hold(all[posmod(all.find(held) + by, all.size())])
	return true


## Back to the view behind what's ridden.
func let_go() -> void:
	held = null
	held_words = ""
	_label.visible = false
	ride.orbit_turn = 0.0
	ride.orbiting = false


## Every piece of every thing drawn, near enough the camera to pick.
func pieces() -> Array[Node3D]:
	var found: Array[Node3D] = []
	var eye := ride.camera.global_position
	for scene in ride.scenes:
		var made := (scene["node"] as Node).get_node_or_null("Made")
		if made == null:
			continue
		for thing in made.get_meta("placed", []):
			if not is_instance_valid(thing):
				continue
			for piece in (thing as Node3D).get_children():
				if piece is Node3D and not piece is Label3D:
					var box := SceneNames._box(piece)
					if box.size != Vector3.ZERO and box.get_center().distance_to(eye) < MOST_M:
						found.append(piece)
	return found


## A piece's box on the screen (zero if any of it is behind the camera).
func _on_screen(piece: Node3D) -> Rect2:
	var box := SceneNames._box(piece)
	var rect := Rect2()
	for i in 8:
		var corner := box.get_endpoint(i)
		if ride.camera.is_position_behind(corner):
			return Rect2()
		var at := ride.camera.unproject_position(corner)
		rect = Rect2(at, Vector2.ZERO) if i == 0 else rect.expand(at)
	return rect


## The piece drawn again (a design or made shape came): the same thing's piece nearest where it was.
func _find_again() -> void:
	var was := ride.orbit_centre
	var best: Node3D = null
	for piece in pieces():
		if _words(piece) == held_words and (best == null or SceneNames._box(piece).get_center().distance_to(was) < SceneNames._box(best).get_center().distance_to(was)):
			best = piece
	if best == null:
		let_go()
	else:
		held = best


static func _words(piece: Node3D) -> String:
	return str(piece.get_parent().get_meta("what", "")) if piece.get_parent() != null else ""


func _keys_free() -> bool:
	return not game.has_method("keys_free") or game.keys_free()


func _menu_open() -> bool:
	var options = game.get("_options")
	return options is Dictionary and not options.is_empty() and options["panel"].visible
