extends PanelContainer
# gdlint: disable=max-line-length
## What could happen next, always on the game's screen while it's being tried out (typing's a
## pain, and speaking isn't always possible): short narrations the storyteller writes from where
## the traveller is (suggestions.gd), made again after each narration, when the storyteller's free:
## four on the way, eight stopped at a place (5 to 8 with the left shoulder button held with the
## d-pad). 1 to 8 (with the box empty), the d-pad (up, right, down, left) or a click picks one:
## `picked`, and the game puts it in the box and sends it after a moment, as it does what whisper
## heard, unless it's changed. The one picked is shown picked, the rest go, and nothing more can be
## picked until the next set; a set made for where the traveller no longer is isn't shown. Logged:
## `suggested` (each set, its time and its problems) and `suggestion_picked`.

signal picked(text: String)

const Suggestions = preload("res://scripts/narration/suggestions.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const OptionsPanel = preload("res://scripts/game/options_panel.gd")
const PADS := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT]
const MARKS := ["1  ▲", "2  ▶", "3  ▼", "4  ◀", "5  LB ▲", "6  LB ▶", "7  LB ▼", "8  LB ◀"]
const KEYS := [[KEY_1, KEY_KP_1], [KEY_2, KEY_KP_2], [KEY_3, KEY_KP_3], [KEY_4, KEY_KP_4], [KEY_5, KEY_KP_5], [KEY_6, KEY_KP_6], [KEY_7, KEY_KP_7], [KEY_8, KEY_KP_8]]

## The game it suggests for. Set before it's added. It answers: can_suggest() (the storyteller's
## free to ask), suggest_context() (Suggestions' context), suggest_backend() (who to ask),
## at_place() (round a place: 5 to 8 too) and keys_free() (1 to 8 aren't being typed).
var game: Node
## The latest set: [{"kind", "text"}] (in Suggestions' order; at a place, eight).
var options: Array = []
## Whether the latest set was made stopped at a place.
var here := false
## "" (none yet), "thinking", "ready", or what went wrong.
var doing := ""
## How long the last set took (ms).
var took_ms := 0
## The suggestion picked from this set ({} if none yet): the set's used up.
var taken := {}
var _due := true
var _title: Label
var _lines: Array[Label] = []


func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.08, 0.55)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(12)
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	_title = OptionsPanel.label(14, Color(1, 1, 1, 0.6))
	column.add_child(_title)
	for i in MARKS.size():
		var line := OptionsPanel.label(16, Color(0.92, 0.92, 0.9))
		# Clicked to pick, lit under the mouse.
		line.mouse_filter = Control.MOUSE_FILTER_STOP
		line.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		line.gui_input.connect(_on_line_input.bind(i))
		line.mouse_entered.connect(_light.bind(line, true))
		line.mouse_exited.connect(_light.bind(line, false))
		column.add_child(line)
		_lines.append(line)
	RunLog.watchers.append(_on_logged)
	_show()


func _exit_tree() -> void:
	RunLog.watchers.erase(_on_logged)


## A new set's due after each narration's been understood (or not), and on arriving at a place or
## leaving it.
func _on_logged(line: Dictionary) -> void:
	if str(line.get("event", "")) in ["game_narration", "arrived", "left_place", "language"]:
		_due = true


func _process(_delta: float) -> void:
	if _due and doing != "thinking" and can_ask():
		refresh()


## The storyteller's free (the game says).
func can_ask() -> bool:
	return game != null and game.can_suggest()


func refresh() -> void:
	_due = false
	doing = "thinking"
	_show()
	var context: Dictionary = game.suggest_context()
	var at := Suggestions.at_place(context)
	var started := Time.get_ticks_msec()
	var reply: Dictionary = await game.suggest_backend().ask_json(Suggestions.messages(context), Suggestions.schema(at))
	took_ms = Time.get_ticks_msec() - started
	var got := Suggestions.parse(str(reply.get("text", "")), at) if reply.get("ok", false) else []
	RunLog.write("suggested", {"ok": not got.is_empty(), "ms": took_ms, "options": got.map(func(o): return o["text"]), "problems": Suggestions.problems(got, context),
		"error": str(reply.get("error", "")), "context": context})
	if got.is_empty():
		doing = "couldn't: %s" % (reply.get("error", "") if str(reply.get("error", "")) != "" else "nothing usable came back")
	else:
		options = got
		here = at
		taken = {}
		doing = "ready"
	_show()


## Where the traveller is, for the storyteller: the world's state, the place, the last narrations.
static func context_of(the_game: Node) -> Dictionary:
	var now: Dictionary = the_game.state
	var context := {"time_of_day": now.get("time_of_day", "day"), "weather": now.get("weather", "clear"), "travel_mode": now.get("travel_mode", ""), "where": now.get("where", "")}
	var place: Dictionary = the_game.journey.arrival_progress() if the_game.journey != null else {}
	var type := str(place.get("type", ""))
	if str(place.get("state", "")) == "arrived" and type != "":
		context["place"] = "arrived at the %s, looking round" % type
	elif str(place.get("state", "")) != "" and type != "":
		context["place"] = "on the way to the %s, not there yet" % type
	if the_game.journey != null and the_game.journey.place_state == "arrived":
		context["things"] = the_game.journey.on_foot.things_here().map(func(t): return str(t["id"]))
		context["been_to"] = the_game.journey.on_foot.been_to.duplicate()
	context["recent"] = the_game.story.slice(-3).map(func(e): return str(e["said"]))
	return context


## The suggestion on line i (1 to 8 is 0 to 7): {} if there's none, or the set was made for where
## the traveller no longer is (at a place since left, or on the way before arriving).
func option(i: int) -> Dictionary:
	var kinds: Array = Suggestions.kinds_for(here)
	if not taken.is_empty() or i < 0 or i >= kinds.size() or (game != null and game.at_place() != here):
		return {}
	for each in options:
		if each["kind"] == kinds[i]:
			return each
	return {}


func _input(event: InputEvent) -> void:
	var n := -1
	if event is InputEventKey and event.pressed and not event.echo and not (event.shift_pressed or event.ctrl_pressed or event.alt_pressed) and game != null and game.keys_free():
		for i in KEYS.size():
			if (event as InputEventKey).keycode in KEYS[i]:
				n = i
	elif event is InputEventJoypadButton and event.pressed:
		n = PADS.find((event as InputEventJoypadButton).button_index)
		if n >= 0 and Input.is_joy_button_pressed(event.device, JOY_BUTTON_LEFT_SHOULDER):
			n += PADS.size()
	if pick(n):
		get_viewport().set_input_as_handled()


## Picks the suggestion on line n (0 to 7), if there's one to pick. Returns whether it did.
func pick(n: int) -> bool:
	var chosen := option(n)
	if chosen.is_empty():
		return false
	RunLog.write("suggestion_picked", {"n": n + 1, "kind": chosen["kind"], "text": chosen["text"]})
	taken = chosen
	_show()
	picked.emit(str(chosen["text"]))
	return true


func _on_line_input(event: InputEvent, n: int) -> void:
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and pick(n):
		accept_event()


func _light(line: Label, on: bool) -> void:
	var spent := not taken.is_empty() or line.text == ""
	line.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35) if on and not spent else Color(0.92, 0.92, 0.9))


func _show() -> void:
	if _title == null:
		return
	var status: String = {"": "", "thinking": "  · thinking of more…", "ready": ""}.get(doing, "  · " + doing)
	if not taken.is_empty():
		_title.text = "Picked, and on its way: new suggestions once the storyteller's done%s" % status
		for i in _lines.size():
			_lines[i].text = "✔  %s" % taken["text"] if i == 0 else ""
			_lines[i].visible = i == 0
			_lines[i].modulate = Color(1.0, 0.85, 0.35) if i == 0 else Color.WHITE
		return
	_title.text = "What happens next? Click, 1-4 or the d-pad%s%s" % ["; 5-8 or LB and the d-pad" if here else "", status]
	for i in _lines.size():
		var each := option(i)
		_lines[i].text = "%s   %s" % [MARKS[i], each["text"]] if not each.is_empty() else ""
		_lines[i].visible = _lines[i].text != ""
		_lines[i].modulate = Color(1, 1, 1, 0.55 if doing == "thinking" else 1.0)

