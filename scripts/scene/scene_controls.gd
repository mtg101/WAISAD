extends CanvasLayer
# gdlint: disable=max-line-length
## What the controls do, on screen: only what works now (travelling, stopped, or inspecting a thing),
## for the pad when one's connected, else the keys and mouse. A child of the game, in the top left under the frame rate, on a dark backing.
## The suggestions say their own ("Click, 1-4 or the d-pad"), so they aren't here.

const SceneInspect = preload("res://scripts/scene/scene_inspect.gd")
const Backing = preload("res://scripts/util/backing.gd")
const SceneMap = preload("res://scripts/scene/scene_map.gd")

## How often it's looked at again (s).
const EVERY := 0.25

var game: Node
var label := Label.new()
## The menu as a button in the top right, for the mouse (Russell, 22 Dec): what Esc or Start opens.
var menu_button := Button.new()
var _due := 0.0


func _ready() -> void:
	game = get_parent()
	layer = 5
	Backing.on(label)
	label.position = Vector2(10, 52)  # under the frame rate (scene_frames.gd)
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	menu_button.text = "Esc  Menu"
	menu_button.focus_mode = Control.FOCUS_NONE  # never takes the pad's or the typing's focus
	menu_button.add_theme_font_size_override("font_size", 15)
	menu_button.add_theme_stylebox_override("normal", Backing.style())
	menu_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	menu_button.offset_left = -SceneMap.MINI - 16 - 96  # left of the map (scene_map.gd), level with its top
	menu_button.offset_right = -SceneMap.MINI - 16 - 8
	menu_button.offset_top = 16
	menu_button.pressed.connect(_open_menu)
	add_child(menu_button)


func _process(delta: float) -> void:
	_due -= delta
	if _due > 0.0:
		return
	_due = EVERY
	var ride: Node = game.get("ride")
	var inspect: Node = _inspect()
	var inspecting: bool = inspect != null and inspect.held != null
	var stopped: bool = ride != null and not ride.scenes.is_empty() and ride.stopped()
	label.text = "\n".join(PackedStringArray(lines(not Input.get_connected_joypads().is_empty(), stopped, inspecting, _talks())))


## The lines for now: with a pad or not, stopped at a place or not, inspecting a thing or not, and
## whether holding a button talks.
static func lines(pad: bool, stopped: bool, inspecting: bool, talks: bool) -> Array:
	var out := []
	if inspecting:
		out += ["Left stick: round it, nearer and further", "Right stick: look round", "A: inspect the thing under the dot instead", "LB / RB: the next thing", "B or click the right stick: back to the carriage"] if pad \
			else ["← →: round it  ·  wheel: nearer and further", "Right-drag: look round", "Click another thing: inspect it", "Middle click: back to the carriage"]
		return out
	if stopped:
		out.append("A: inspect the thing under the dot" if pad else "Click a thing: inspect it")
	out += ["Right stick: look round  ·  click: look ahead", "Left stick: view in and out  ·  click: back"] if pad \
		else ["Right-drag: look round  ·  middle click: look ahead", "Wheel: view in and out"]
	if talks:
		out.append("Hold Y: talk" if pad else "Hold Alt: talk")
	out += ["X: names over things", "View: the map", "Start: menu"] if pad else ["F3: names over things", "Tab: the map", "Esc: menu"]
	return out


func _inspect() -> Node:
	for child in game.get_children():
		if child is SceneInspect:
			return child
	return null


func _talks() -> bool:
	var settings = game.get("settings")
	return game.get("voice") != null and settings is ConfigFile and str(settings.get_value("voice", "narration", "")) == "push"


func _open_menu() -> void:
	if game.has_method("_show_options"):
		game._show_options(true)
