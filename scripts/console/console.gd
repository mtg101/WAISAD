extends Control
# gdlint: disable=max-line-length
## The narration console: type narration, see what the AI makes of it: the spec, whether it fits
## the schema, the rules and the words (anything named but not built, and every substitution), and
## how long it took. The world's time of day and weather carry over from one narration to the next.
## The 3D view beside it shows the place: each arrival's place is laid out and built there (from the
## seed in the top bar), seen by the traveller's slowly turning camera, and its light and weather
## follow the narration. Until the first arrival it shows the inn, built by hand. Journeys leave
## the view as it is (M5). Ctrl+Enter narrates. "Save as fixture" keeps a good real reply in
## data/canned/, for the fake AI and the tests to replay.
## After  --  on Godot's command line, --shot=<file.png> saves a screenshot and quits (tools/shot.py),
## and --narrate="..." narrates that first.

const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Atmosphere = preload("res://scripts/look/atmosphere.gd")
const Painterly = preload("res://scripts/look/painterly.gd")
const InnPlace = preload("res://scripts/sketch/inn_place.gd")
const PlaceBuilder = preload("res://scripts/build/place_builder.gd")
const CameraRig = preload("res://scripts/look/camera_rig.gd")

const FIXTURES := "res://data/canned"

const START_STATE := {"time_of_day": "dusk", "weather": "clear", "travel_mode": "road"}
const START_TEXT := "As night approached the carriage pulled into an inn, just as the rain started to fall. The innkeeper was a jolly old man, and his wife cooked the meals. A few other travellers were in the inn, and kept to themselves."
const BACKENDS := ["Ollama (llama3.1:8b)", "Fake AI (canned)"]
## Seconds the view takes to change to a new time of day or weather.
const CHANGE_SECONDS := 4.0

## Tests: start on the fake AI rather than Ollama.
static var start_fake := false

var state: Dictionary = START_STATE.duplicate()
var backend: Node
## The view's time of day and weather.
var atmosphere: Atmosphere
var service: NarrationService
var busy := false
var last_result := {}
var last_narration := ""
## The world as it was before the last narration (a fixture records it).
var last_state := {}
## The seed places are laid out with (the top bar's Seed).
var world_seed := 1
## The last place's plan (layout.gd), {} until the first arrival.
var plan := {}

var _backend_choice: OptionButton
var _status: Label
var _state_label: Label
var _text_box: TextEdit
var _narrate_button: Button
var _save_button: Button
var _output: RichTextLabel
var _seed_box: SpinBox
var _world: Node3D
var _place: Node3D
var _rig: CameraRig
var _shot_path := ""
var _frames := 0
var _narrating := false
var _panel: Control
var _view_title: Label
var _json_box: CheckBox
## The place on show (from the last arrival), so a new seed can lay it out again.
var _shown_place := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_shot_path = arg.trim_prefix("--shot=")
	_build_ui()
	_backend_choice.select(1 if start_fake else 0)
	await _use_backend(_backend_choice.selected)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--narrate="):
			_narrating = true
			_text_box.text = arg.trim_prefix("--narrate=")
			await narrate_text(_text_box.text)
			_frames = 0
			_narrating = false


## Lays out and builds a spec's place in the view, in place of the last one. Returns its plan.
func show_place(place: Dictionary) -> Dictionary:
	_shown_place = place
	var made := PlaceBuilder.lay_out_and_build(place, service.catalogue, world_seed)
	plan = made["plan"]
	var things: int = plan["placements"].filter(func(p): return p["from"] != "scatter").size()
	_view_title.text = "Your %s, built from the narration: %d things from your words, seed %d.  Tab hides the console." % [
		str(place.get("type", "place")).replace("_", " "), things, world_seed]
	if _place != null:
		_place.queue_free()
	_place = made["node"]
	_world.add_child(_place)
	var camera: Dictionary = plan["camera"]
	_rig.aim(Vector3(camera["at"][0], camera["at"][1], camera["at"][2]), Vector3(camera["look"][0], camera["look"][1], camera["look"][2]), camera["sweep"])
	return plan


func _process(_delta: float) -> void:
	if _shot_path == "" or _narrating:
		return
	_frames += 1
	if _frames == 60:
		DirAccess.make_dir_recursive_absolute(_shot_path.get_base_dir())
		get_viewport().get_texture().get_image().save_png(_shot_path)
		print("Saved %s" % _shot_path)
		get_tree().quit()


## Narrates text (as the button does) and shows the result. Returns the result.
func narrate_text(text: String) -> Dictionary:
	if busy or text.strip_edges() == "":
		return {}
	busy = true
	_narrate_button.disabled = true
	_status.text = "Thinking (%s)..." % backend.describe()
	_save_button.disabled = true
	last_narration = text.strip_edges()
	last_state = state.duplicate()
	var result: Dictionary = await service.narrate(text, state)
	if result["ok"]:
		state = NarrationService.state_after(state, result["spec"])
		if str(result["spec"].get("kind", "")) == "arrive":
			_status.text = "Building the place..."
			await get_tree().process_frame
			await get_tree().process_frame
			show_place(result["spec"]["place"])
		else:
			_view_title.text = "A journey: nothing new to build yet (journeys come in M5). Still showing the last place."
	last_result = result
	_show(result)
	_status.text = "Ready: %s" % backend.describe()
	_state_label.text = _describe_state()
	atmosphere.set_state(state["time_of_day"], state["weather"], CHANGE_SECONDS)
	_narrate_button.disabled = false
	_save_button.disabled = not (result["ok"] and result["source"] == "llm")
	busy = false
	return result


## Keeps the last reply as a fixture in data/canned/ (the file name from its first words).
## Returns the file's path, or "" if there's nothing worth keeping.
func save_fixture(folder: String = FIXTURES) -> String:
	if last_result.is_empty() or not last_result["ok"] or last_result["source"] != "llm":
		return ""
	var slug := "_".join(PackedStringArray(Array(last_narration.to_lower().split(" ", false)).slice(0, 5))).validate_filename()
	slug = RegEx.create_from_string("[^a-z0-9_]").sub(slug, "", true)
	var dir := ProjectSettings.globalize_path(folder)
	var file_path := dir.path_join(slug + ".json")
	var n := 2
	while FileAccess.file_exists(file_path):
		file_path = dir.path_join("%s_%d.json" % [slug, n])
		n += 1
	var fixture := {
		"source": "recorded from %s, %s" % [last_result["backend"], Time.get_date_string_from_system()],
		"narration": last_narration,
		"state": last_state,
		"spec": last_result["spec"],
	}
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		_status.text = "Couldn't save the fixture at %s" % file_path
		return ""
	file.store_line(JSON.stringify(fixture, "  ", false))
	file.close()
	_status.text = "Saved as fixture: %s" % file_path.get_file()
	_save_button.disabled = true
	return file_path


func _use_backend(index: int) -> void:
	if backend != null:
		backend.queue_free()
	if index == 1:
		backend = FakeBackend.new()
	else:
		backend = OllamaBackend.new()
	add_child(backend)
	service = NarrationService.new(backend)
	_status.text = "Loading %s..." % backend.describe()
	_narrate_button.disabled = true
	var warm: Dictionary = await backend.warm_up()
	RunLog.write("warm_up", {"backend": backend.describe(), "ok": warm["ok"], "error": warm["error"], "ms": warm["ms"]})
	if warm["ok"]:
		_status.text = "Ready: %s (loaded in %.1f s)" % [backend.describe(), warm["ms"] / 1000.0]
	else:
		_status.text = "Not ready: %s" % warm["error"]
	_narrate_button.disabled = false


func _show(result: Dictionary) -> void:
	var out := []
	var seconds := "%.1f s" % (int(result["ms"]) / 1000.0)
	var tries := "%d attempt%s" % [result["attempts"], "" if result["attempts"] == 1 else "s"]
	if result["ok"] and result["source"] == "fallback":
		out.append("[color=#ec7]⚠ Built from keywords[/color]: the model failed (%s) after %s (%s) from %s" % [_esc(result["error"]), seconds, tries, result["backend"]])
	elif result["ok"]:
		out.append("[color=#7c9]✓ Schema-valid spec[/color] in %s (%s) from %s" % [seconds, tries, result["backend"]])
	else:
		out.append("[color=#e87]✗ %s[/color] after %s (%s) from %s" % [_esc(result["error"]), seconds, tries, result["backend"]])
	for problem in result["schema_problems"]:
		out.append("  [color=#e87]schema:[/color] " + _esc(problem))
	for problem in result["rule_problems"]:
		out.append("  [color=#ec7]rule:[/color] " + _esc(problem))
	for problem in result["coverage_problems"]:
		out.append("  [color=#ec7]words:[/color] " + _esc(problem))
	var spec: Dictionary = result["spec"]
	if not spec.is_empty():
		out.append("")
		out.append("[b]%s[/b]  %s → %s, %s → %s" % [
			_esc(str(spec.get("kind", "?"))),
			_esc(str(spec.get("time_of_day", {}).get("from", "?"))), _esc(str(spec.get("time_of_day", {}).get("to", "?"))),
			_esc(str(spec.get("weather", {}).get("from", "?"))), _esc(str(spec.get("weather", {}).get("to", "?")))])
		var place = spec.get("place", null)
		if place is Dictionary:
			out.append("[b]Place:[/b] " + _esc(str(place.get("type", "?"))))
			for feature in place.get("features", []):
				var mark := "  [color=#9be](implied)[/color]" if feature.get("implied", false) else ""
				out.append("  %s = %s%s" % [_esc(str(feature.get("id", "?"))), _esc(str(feature.get("asset", "?"))), mark])
			for person in place.get("people_hints", []):
				out.append("  person: %s ×%s %s" % [_esc(str(person.get("role", "?"))), person.get("count", 1), _esc(str(person.get("traits", [])))])
		var travel = spec.get("travel", null)
		if travel is Dictionary:
			out.append("[b]Travel:[/b] " + _esc(str(travel.get("mode", "?"))))
			for segment in travel.get("segments", []):
				out.append("  %s %s %s" % [_esc(str(segment.get("feature", "?"))), _esc(str(segment.get("scenery", []))), _esc(str(segment.get("passing", [])))])
		if str(spec.get("twist", "")) != "":
			out.append("[b]Twist:[/b] " + _esc(str(spec["twist"])))
		for sub in result["substitutions"]:
			var how := "" if sub["how"] == "declared" else "  [color=#9be](spotted: the model didn't say)[/color]"
			out.append("[b]Substituted:[/b] asked for %s, used %s%s" % [_esc(str(sub["asked"])), _esc(str(sub["used"])), how])
		out.append("[b]Echo:[/b] " + _esc(", ".join(PackedStringArray(spec.get("narration_echo", [])))))
		if str(spec.get("kind", "")) == "arrive" and not plan.is_empty():
			var features: int = plan["placements"].filter(func(p): return p["from"] != "scatter").size()
			out.append("[b]Built:[/b] %d things from the spec, %d scattered round them (seed %d)" % [features, plan["placements"].size() - features, plan["seed"]])
			for problem in plan["problems"]:
				out.append("  [color=#ec7]layout:[/color] " + _esc(str(problem)))
		if _json_box.button_pressed:
			out.append("")
			out.append("[b]Spec[/b]")
			out.append("[code]%s[/code]" % _esc(JSON.stringify(spec, "  ", false)))
	if not result["ok"] and str(result["raw"]) != "":
		out.append("")
		out.append("[b]Raw reply[/b]")
		out.append("[code]%s[/code]" % _esc(str(result["raw"])))
	_output.text = "\n".join(PackedStringArray(out))


func _describe_state() -> String:
	var travel := str(state.get("travel_mode", ""))
	return "World now: %s, %s%s" % [state["time_of_day"], state["weather"], (", travelling by " + travel) if travel != "" else ", stopped"]


func _build_ui() -> void:
	var split := HSplitContainer.new()
	split.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(split)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_FILL
	margin.custom_minimum_size = Vector2(540, 0)
	_panel = margin
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	split.add_child(margin)
	_build_view(split)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	var top := HBoxContainer.new()
	column.add_child(top)
	var title := Label.new()
	title.text = "WAISAD"
	top.add_child(title)
	_backend_choice = OptionButton.new()
	for label in BACKENDS:
		_backend_choice.add_item(label)
	_backend_choice.item_selected.connect(func(i): _use_backend(i))
	top.add_child(_backend_choice)
	var seed_label := Label.new()
	seed_label.text = "Seed"
	top.add_child(seed_label)
	_seed_box = SpinBox.new()
	_seed_box.min_value = 1
	_seed_box.max_value = 99999
	_seed_box.value = world_seed
	_seed_box.tooltip_text = "The seed places are laid out with: the same seed, the same place. Changing it lays the place on show out again."
	_seed_box.value_changed.connect(_on_seed)
	top.add_child(_seed_box)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true
	_status.custom_minimum_size = Vector2(40, 0)
	top.add_child(_status)

	_state_label = Label.new()
	_state_label.text = _describe_state()
	column.add_child(_state_label)

	_text_box = TextEdit.new()
	_text_box.text = START_TEXT
	_text_box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text_box.custom_minimum_size = Vector2(0, 110)
	_text_box.gui_input.connect(_on_input_key)
	column.add_child(_text_box)

	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	_narrate_button = Button.new()
	_narrate_button.text = "Narrate (Ctrl+Enter)"
	_narrate_button.pressed.connect(func(): narrate_text(_text_box.text))
	buttons.add_child(_narrate_button)
	_save_button = Button.new()
	_save_button.text = "Save as fixture"
	_save_button.tooltip_text = "Keep this reply in data/canned/ for the fake AI and the tests"
	_save_button.disabled = true
	_save_button.pressed.connect(func(): save_fixture())
	buttons.add_child(_save_button)
	var reset := Button.new()
	reset.text = "Reset world"
	reset.pressed.connect(_reset)
	buttons.add_child(reset)
	_json_box = CheckBox.new()
	_json_box.text = "Show the JSON"
	_json_box.toggled.connect(_on_json_toggled)
	buttons.add_child(_json_box)

	_output = RichTextLabel.new()
	_output.bbcode_enabled = true
	_output.selection_enabled = true
	_output.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_output)


## The 3D view: the inn in the painterly look, its time of day and weather following the world's.
func _build_view(split: HSplitContainer) -> void:
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(side)
	_view_title = Label.new()
	_view_title.text = "Narrate an arrival and the place is built here. For now: the inn, built by hand.  Tab hides the console."
	_view_title.autowrap_mode = TextServer.AUTOWRAP_WORD
	side.add_child(_view_title)
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(holder)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_2X
	holder.add_child(view)
	_world = Node3D.new()
	view.add_child(_world)
	atmosphere = Atmosphere.new()
	atmosphere.time_of_day = state["time_of_day"]
	atmosphere.weather = state["weather"]
	_world.add_child(atmosphere)
	_place = InnPlace.build()
	_world.add_child(_place)
	Painterly.paint(_place)
	_rig = CameraRig.new()
	_rig.fov = 60
	_world.add_child(_rig)
	_rig.aim(InnPlace.EYE, InnPlace.LOOK_AT, 0.0)


func _on_input_key(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER and event.ctrl_pressed:
		_text_box.accept_event()
		narrate_text(_text_box.text)


## Tab shows and hides the console, so the place can fill the window.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		_panel.visible = not _panel.visible
		get_viewport().set_input_as_handled()


func _on_json_toggled(_on: bool) -> void:
	if not last_result.is_empty():
		_show(last_result)


func _on_seed(value: float) -> void:
	world_seed = int(value)
	if not _shown_place.is_empty() and not busy:
		show_place(_shown_place)


func _reset() -> void:
	state = START_STATE.duplicate()
	_state_label.text = _describe_state()
	atmosphere.set_state(state["time_of_day"], state["weather"], CHANGE_SECONDS)
	_output.text = ""


static func _esc(text: String) -> String:
	return text.replace("[", "[lb]")
