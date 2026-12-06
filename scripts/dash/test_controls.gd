extends VBoxContainer
# gdlint: disable=max-line-length
## The dashboard's buttons for testing (dashboard.gd): say something (typed, or one of the bench's
## test narrations in a click), make a shape now instead of waiting for the quiet, let go of the
## game's models, ride faster, copy a narration's whole chain, take a picture of the game, open
## the logs. Each is a signal; the game does it (game.gd).

## Narrate this, as if typed in the game.
signal narrate(text: String)
## Make the next queued shape now, without waiting for the quiet.
signal shape_now
## Let go of every model the game loaded.
signal let_go
## Ride at this many times the speed (1, 2 or 4).
signal speed(times: float)
## Copy the narration picked in the dashboard, in full, to the clipboard.
signal copy_chain
## Save a picture of the game's window.
signal screenshot
## Open the run logs' folder.
signal open_logs

const DashStyle = preload("res://scripts/dash/dash_style.gd")
const NARRATIONS := "res://data/test_narrations.json"
const SPEEDS := [1.0, 2.0, 4.0]

## What the last button did, for a moment ("Copied 2,340 characters").
var said: Label
var _box: LineEdit
var _picker: OptionButton
var _tests: Array = []


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	add_child(row)
	_box = LineEdit.new()
	_box.placeholder_text = "Say what happens next (Enter)"
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.text_submitted.connect(func(text):
		if text.strip_edges() != "":
			narrate.emit(text)
			_box.text = "")
	row.add_child(_box)
	_picker = OptionButton.new()
	_picker.custom_minimum_size = Vector2(300, 0)
	_picker.fit_to_longest_item = false
	_picker.add_item("A test narration…")
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(NARRATIONS)) if FileAccess.file_exists(NARRATIONS) else null
	if parsed is Dictionary:
		_tests = parsed.get("narrations", [])
	for each in _tests:
		_picker.add_item(str(each.get("id", "?")).replace("_", " "))
	_picker.item_selected.connect(func(i):
		if i > 0:
			_box.text = str(_tests[i - 1].get("narration", ""))
			_box.grab_focus())
	row.add_child(_picker)
	var buttons := HFlowContainer.new()
	buttons.add_theme_constant_override("h_separation", 6)
	add_child(buttons)
	_button(buttons, "Shape now", "Make the next queued shape now, without waiting for 15 s of quiet", func(): shape_now.emit())
	_button(buttons, "Let go of models", "Let go of every model the game loaded (the storyteller, the embedder, the shape-maker)", func(): let_go.emit())
	for times in SPEEDS:
		_button(buttons, "%d×" % int(times), "Ride at %d× the speed (everything: the road, the waits, the quiet before shaping)" % int(times), func(): speed.emit(times))
	_button(buttons, "Copy chain", "Copy the picked narration's whole chain, raw reply and all, to paste somewhere", func(): copy_chain.emit())
	_button(buttons, "Screenshot", "Save a picture of the game's window in reports/shots/play", func(): screenshot.emit())
	_button(buttons, "Open logs", "Open the run logs' folder", func(): open_logs.emit())
	said = Label.new()
	said.add_theme_color_override("font_color", DashStyle.TEXT_QUIET)
	said.add_theme_font_size_override("font_size", DashStyle.SMALL)
	add_child(said)


func _button(row: Container, text: String, tip: String, pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.pressed.connect(pressed)
	row.add_child(button)
