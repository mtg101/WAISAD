extends CanvasLayer
# gdlint: disable=max-line-length
## Arriving feels like arriving (Russell, 22 Dec): as the traveller stops at a place, its name fades up
## over the view for a moment ("Market Town"), then away. Once a stop: staying there and saying more
## doesn't show it again; a name the place is given just after (scene_place_names.gd: "the large
## village" becomes "Ravensby") takes its place while it's showing. A child of the game.

## How long the name takes to come up, stays, and goes (s).
const RISE := 1.0
const STAY := 3.0
const FADE := 1.5
## How often it looks at the ride (s).
const EVERY := 0.25

var game: Node
var label := Label.new()
## The place the name was shown for ("" while travelling), and how long ago it came up.
var at := ""
var since := INF
var _due := 0.0


func _ready() -> void:
	game = get_parent()
	layer = 4
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.offset_top = 140
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 52)
	label.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	label.add_theme_constant_override("outline_size", 10)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.modulate.a = 0.0
	add_child(label)


func _process(delta: float) -> void:
	since += delta
	label.modulate.a = shown(since)
	_due -= delta
	if _due > 0.0:
		return
	_due = EVERY
	look(_stopped_at())


## What it does with where the traveller's stopped now ("" travelling): a new stop shows its name; a
## rename while it's showing changes the words; leaving forgets the stop.
func look(place: String) -> void:
	if place == "":
		at = ""
		return
	if at == "":
		label.text = place
		since = 0.0
	elif place != at and since < RISE + STAY + FADE:
		label.text = place  # named just after arriving
	at = place


## How much the name shows, this long after it came up: rising, staying, fading.
static func shown(after: float) -> float:
	if after < RISE:
		return after / RISE
	if after < RISE + STAY:
		return 1.0
	return clampf(1.0 - (after - RISE - STAY) / FADE, 0.0, 1.0)


## The place the traveller's stopped at, as it's called now (the world's last place, renamed or not);
## "" travelling, or stopped somewhere the storyteller gave no place (pulled up by a gate).
func _stopped_at() -> String:
	var ride: Node = game.get("ride")
	var world = game.get("world")
	if ride == null or world == null or ride.scenes.is_empty() or not ride.stopped():
		return ""
	var newest: int = ride.newest_said()
	var answer: Dictionary = ride.scenes[newest]["answer"] if newest >= 0 else {}
	if str(answer.get("place", "")).strip_edges() == "":
		return ""
	return str(world.data.get("last", ""))
