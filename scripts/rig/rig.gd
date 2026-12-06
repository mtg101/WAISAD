extends Control
# gdlint: disable=max-line-length
## The make-anything rig (M11): for testing whether the storyteller can make anything. Type
## anything, or pick a test (data/make_tests.json); the storyteller designs it (Designer: the scene,
## then each thing as a family and its parts), and it's built here (MadeScene) to look at from all
## round. Beside it, how it was made, stage by stage as it happens. Below, a verdict (good, close,
## bad, and a note), kept with the design so the judgements can be turned into checks later.
##
## Every run is kept in reports/rig/ (its design and a picture); a judged one also goes in
## tests/data/made/ (committed). The runs before can be gone back through.
##
## Keys: Enter makes what's typed; with the box not in use, 1 good, 2 close, 3 bad, V thing or
## scene, L daylight or its look, [ and ] earlier and later runs, R again with a new seed.
## Controller: d-pad up and down through the tests, A makes it; Y good, X close, B bad; LB and RB
## earlier and later runs; the right stick turns the view, the left stick's click switches
## thing or scene.

const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const Designer = preload("res://scripts/make/designer.gd")
const MadeScene = preload("res://scripts/make/made_scene.gd")
const Atmosphere = preload("res://scripts/look/atmosphere.gd")
const Painterly = preload("res://scripts/look/painterly.gd")
const DashStyle = preload("res://scripts/dash/dash_style.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

const TESTS := "res://data/make_tests.json"
const RUNS := "res://reports/rig"
const JUDGED := "res://tests/data/made"
const VERDICTS := {"good": DashStyle.GOOD, "close": DashStyle.WARNING, "bad": DashStyle.CRITICAL}

## Set before it's added (tests): a backend to use instead of Ollama, and folders for the runs.
var backend: Node
var runs_folder := RUNS
var judged_folder := JUDGED
var busy := false
## The run on show: {"id", "prompt", "seed", "made", "verdict", "note", "at"}.
var shown := {}
## Every run, newest first.
var runs: Array = []
var alone := true
var its_look := false
var seed_n := 1

var _tests := {}
var _prompt: LineEdit
var _make: Button
var _list: ItemList
var _status: Label
var _details: RichTextLabel
var _note: LineEdit
var _verdict_label: Label
var _history_label: Label
var _view_box: SubViewportContainer
var _viewport: SubViewport
var _camera: Camera3D
var _atmosphere: Atmosphere
var _made: MadeScene
var _look_at := Vector3.ZERO
var _reach := 20.0
var _yaw := 0.6
var _pitch := 0.35
var _zoom := 1.0
var _spin := true
var _dragging := false
var _making := ""
var _view_toggle: Button
var _look_toggle: Button


func _ready() -> void:
	RunLog.folder = ProjectSettings.globalize_path("res://logs")
	RunLog.new_file()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(runs_folder))
	_tests = JSON.parse_string(FileAccess.get_file_as_string(TESTS)).get("tests", {})
	_build_ui()
	_load_runs()
	if backend == null:
		backend = OllamaBackend.new()
		add_child(backend)
		_status.text = "Waking the storyteller…"
		var warm: Dictionary = await backend.warm_up()
		_status.text = "Ready: type anything, or pick a test." if warm.get("ok", false) else "The storyteller isn't answering: %s" % warm.get("error", "")
	else:
		_status.text = "Ready: type anything, or pick a test."
	if not runs.is_empty():
		_show_run(0)


## Designs and builds `prompt` (nothing if one's being made already).
func make(prompt: String) -> void:
	prompt = prompt.strip_edges()
	if busy or prompt == "":
		return
	busy = true
	_making = prompt
	_make.disabled = true
	_make.text = "Making…"
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_details.text = ""
	var started := Time.get_ticks_msec()
	backend.set("options", {"temperature": 0.4, "seed": seed_n})
	RunLog.write("rig_make", {"prompt": prompt, "seed": seed_n})
	var made: Dictionary = await Designer.design(backend, prompt, _on_stage)
	var run := {"id": Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_") + "_" + _slug(prompt),
		"prompt": prompt, "seed": seed_n, "made": made, "verdict": "", "note": "", "at": Time.get_datetime_string_from_system(false, true),
		"seconds": snappedf((Time.get_ticks_msec() - started) / 1000.0, 0.1)}
	RunLog.write("rig_made", {"prompt": prompt, "seconds": run["seconds"], "problems": made.get("problems", {})})
	runs.push_front(run)
	_save(run)
	busy = false
	_making = ""
	_make.disabled = false
	_make.text = "Make it"
	_list.mouse_filter = Control.MOUSE_FILTER_STOP
	_show_run(0)
	_picture.call_deferred(run)


## Judges the run on show: "good", "close" or "bad", with the note in the box.
func judge(verdict: String) -> void:
	if shown.is_empty() or not VERDICTS.has(verdict):
		return
	shown["verdict"] = verdict
	shown["note"] = _note.text.strip_edges()
	_save(shown)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(judged_folder))
	FileAccess.open(ProjectSettings.globalize_path(judged_folder).path_join(str(shown["id"]) + ".json"), FileAccess.WRITE).store_string(JSON.stringify(shown, "  ", false))
	RunLog.write("rig_verdict", {"prompt": shown["prompt"], "verdict": verdict, "note": shown["note"]})
	_show_verdict()
	_status.text = "Judged %s: kept in tests/data/made/." % verdict


func _on_stage(what: String) -> void:
	_status.text = "Making \"%s\": %s" % [_short(_making, 50), what]
	_details.append_text("[color=#9c9c9c]· %s[/color]\n" % what)


func _show_run(i: int) -> void:
	if runs.is_empty():
		return
	i = clampi(i, 0, runs.size() - 1)
	shown = runs[i]
	_history_label.text = "Run %d of %d · %s · seed %d" % [runs.size() - i, runs.size(), shown.get("at", ""), int(shown.get("seed", 1))]
	_note.text = str(shown.get("note", ""))
	_show_verdict()
	_details.text = ""
	_details.append_text(_describe(shown))
	_rebuild()


func _rebuild() -> void:
	if shown.is_empty():
		return
	var made: Dictionary = shown["made"]
	var scene: Dictionary = made.get("scene", {})
	if its_look:
		var time := str(scene.get("time_of_day", "day"))
		_atmosphere.set_state("dusk" if time == "dawn" else time, str(scene.get("weather", "clear")), 0.0)
	else:
		_atmosphere.set_state("day", "clear", 0.0)
	var framed := _made.show_made(made, alone)
	Painterly.paint(_made)
	_look_at = framed["middle"]
	_reach = framed["reach"]
	_zoom = 1.0
	_place_camera()


func _process(delta: float) -> void:
	var turn := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if turn.length() > 0.2:
		_spin = false
		_yaw += turn.x * delta * 1.8
		_pitch = clampf(_pitch + turn.y * delta * 1.2, -0.1, 1.4)
	elif _spin:
		_yaw += delta * 0.25
	_place_camera()


func _place_camera() -> void:
	if _camera == null:
		return
	var far := _reach * 1.5 * _zoom
	var from := _look_at + Vector3(cos(_pitch) * sin(_yaw), sin(_pitch), cos(_pitch) * cos(_yaw)) * far
	_camera.look_at_from_position(from, _look_at)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
				var at := _list.get_selected_items()[0] if _list.is_anything_selected() else -1
				at = clampi(at + (1 if event.button_index == JOY_BUTTON_DPAD_DOWN else -1), 0, _list.item_count - 1)
				_list.select(at)
				_list.ensure_current_is_visible()
			JOY_BUTTON_A:
				if _list.is_anything_selected():
					_pick(_list.get_selected_items()[0])
			JOY_BUTTON_Y:
				judge("good")
			JOY_BUTTON_X:
				judge("close")
			JOY_BUTTON_B:
				judge("bad")
			JOY_BUTTON_LEFT_SHOULDER:
				_step(1)
			JOY_BUTTON_RIGHT_SHOULDER:
				_step(-1)
			JOY_BUTTON_LEFT_STICK:
				_toggle_alone()
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if _prompt.has_focus() or _note.has_focus():
		return
	match event.keycode:
		KEY_1:
			judge("good")
		KEY_2:
			judge("close")
		KEY_3:
			judge("bad")
		KEY_V:
			_toggle_alone()
		KEY_L:
			_toggle_look()
		KEY_BRACKETLEFT:
			_step(1)
		KEY_BRACKETRIGHT:
			_step(-1)
		KEY_R:
			_again()
		_:
			return
	get_viewport().set_input_as_handled()


func _view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			_spin = false
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom = maxf(0.2, _zoom * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom = minf(4.0, _zoom * 1.1)
	elif event is InputEventMouseMotion and _dragging:
		_yaw -= event.relative.x * 0.008
		_pitch = clampf(_pitch + event.relative.y * 0.006, -0.1, 1.4)


func _pick(i: int) -> void:
	var prompt := _list.get_item_text(i)
	_prompt.text = prompt
	make(prompt)


func _again() -> void:
	if shown.is_empty():
		return
	seed_n = int(shown.get("seed", 1)) + 1
	make(str(shown["prompt"]))


func _step(by: int) -> void:
	var i := runs.find(shown)
	if i >= 0:
		_show_run(i + by)


func _toggle_alone() -> void:
	alone = not alone
	_view_toggle.text = "Showing: the first thing alone (V)" if alone else "Showing: the whole scene (V)"
	_rebuild()


func _toggle_look() -> void:
	its_look = not its_look
	_look_toggle.text = "Light: the scene's own look (L)" if its_look else "Light: clear daylight (L)"
	_rebuild()


func _show_verdict() -> void:
	var verdict := str(shown.get("verdict", ""))
	_verdict_label.text = "Not judged yet" if verdict == "" else "Judged: %s" % verdict.to_upper()
	_verdict_label.add_theme_color_override("font_color", VERDICTS.get(verdict, DashStyle.TEXT_QUIET))


## How a run was made, in words: the scene, then each thing's family, sketch, numbers, parts and problems.
static func _describe(run: Dictionary) -> String:
	var made: Dictionary = run.get("made", {})
	var scene: Dictionary = made.get("scene", {})
	var out := "[b]%s[/b]\n[color=#9c9c9c]%s s in all · seed %d[/color]\n\n" % [run.get("prompt", ""), run.get("seconds", "?"), int(run.get("seed", 1))]
	if scene.is_empty():
		return out + "[color=#dc3c3d]The storyteller gave no scene.[/color]\n"
	out += "[b]Scene[/b] (%s s): %s ground (%s), water %d%%, %s, %s\n" % [made.get("seconds", {}).get("scene", "?"), scene.get("ground", "?"), scene.get("ground_colour", ""), int(float(scene.get("water", 0)) * 100), scene.get("time_of_day", "?"), scene.get("weather", "?")]
	for kind in scene.get("things", []):
		var label := str(kind.get("name", "?"))
		var design: Dictionary = made.get("things", {}).get(label, {})
		out += "\n[b]%d × %s[/b], %s, %s m · %s\n" % [int(kind.get("count", 1)), label, kind.get("arrangement", "?"), kind.get("size_m", "?"), kind.get("looks_like", "")]
		if design.is_empty():
			out += "  [color=#dc3c3d]no design[/color]\n"
			continue
		var family := str(design.get("family", "none"))
		out += "  [color=#338ced]%s[/color] · %s s · %s %s\n" % [family if family != "" else "none", made.get("seconds", {}).get(label, "?"), made.get("tries", {}).get(label, 1), "try" if int(made.get("tries", {}).get(label, 1)) == 1 else "tries"]
		if str(design.get("sketch", "")) != "":
			out += "  [i]%s[/i]\n" % design["sketch"]
		if design.has("params"):
			var bits := []
			for key in design["params"]:
				bits.append("%s %s" % [key, JSON.stringify(design["params"][key])])
			out += "  [color=#9c9c9c]%s[/color]\n" % ", ".join(PackedStringArray(bits))
		for part in design.get("parts", []):
			out += "  + %s: %s %s, %s on the %s's %s × %d\n" % [part.get("name", "?"), part.get("material", ""), part.get("shape", ""), JSON.stringify(part.get("size", [])), part.get("on", "?"), part.get("side", "?"), int(part.get("count", 1))]
		for each in design.get("patterns", []):
			out += "  ~ %s on the %s\n" % [each.get("pattern", ""), each.get("part", "")]
		for problem in made.get("problems", {}).get(label, []):
			out += "  [color=#fbb315]! %s[/color]\n" % problem
	return out


func _save(run: Dictionary) -> void:
	FileAccess.open(ProjectSettings.globalize_path(runs_folder).path_join(str(run["id"]) + ".json"), FileAccess.WRITE).store_string(JSON.stringify(run, "  ", false))


func _picture(run: Dictionary) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	if image != null and not image.is_empty():
		image.save_png(ProjectSettings.globalize_path(runs_folder).path_join(str(run["id"]) + ".png"))


func _load_runs() -> void:
	var folder := ProjectSettings.globalize_path(runs_folder)
	var files := Array(DirAccess.get_files_at(folder)).filter(func(f): return str(f).ends_with(".json"))
	files.sort()
	files.reverse()
	for file in files:
		var run = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(file)))
		if run is Dictionary and run.has("made"):
			runs.append(run)


static func _slug(text: String) -> String:
	var out := ""
	for c in text.to_lower():
		out += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	return out.left(40).trim_suffix("_")


static func _short(text: String, most: int) -> String:
	return text if text.length() <= most else text.left(most - 1) + "…"


func _build_ui() -> void:
	var back := ColorRect.new()
	back.color = DashStyle.SURFACE
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var columns := HBoxContainer.new()
	columns.set_anchors_preset(Control.PRESET_FULL_RECT)
	columns.add_theme_constant_override("separation", 10)
	add_child(columns)
	# Left: what to make.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(380, 0)
	columns.add_child(left)
	left.add_child(_heading("Make anything"))
	_prompt = LineEdit.new()
	_prompt.placeholder_text = "Type anything, then Enter…"
	_prompt.text_submitted.connect(make)
	left.add_child(_prompt)
	_make = Button.new()
	_make.text = "Make it"
	_make.pressed.connect(func(): make(_prompt.text))
	left.add_child(_make)
	left.add_child(_heading("Tests (d-pad, then A)"))
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for id in _tests:
		_list.add_item(str(_tests[id]))
	_list.item_activated.connect(_pick)
	_list.item_clicked.connect(func(i: int, _at: Vector2, _button: int): _pick(i))
	left.add_child(_list)
	# Middle: the result, and the verdict.
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(middle)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 18)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	middle.add_child(_status)
	_view_box = SubViewportContainer.new()
	_view_box.stretch = true
	_view_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view_box.gui_input.connect(_view_input)
	middle.add_child(_view_box)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_view_box.add_child(_viewport)
	_atmosphere = Atmosphere.new()
	_atmosphere.time_of_day = "day"
	_atmosphere.weather = "clear"
	_viewport.add_child(_atmosphere)
	_made = MadeScene.new()
	_viewport.add_child(_made)
	_camera = Camera3D.new()
	_camera.fov = 50
	_camera.far = 3000
	_viewport.add_child(_camera)
	var toggles := HBoxContainer.new()
	middle.add_child(toggles)
	_view_toggle = Button.new()
	_view_toggle.text = "Showing: the first thing alone (V)"
	_view_toggle.pressed.connect(_toggle_alone)
	toggles.add_child(_view_toggle)
	_look_toggle = Button.new()
	_look_toggle.text = "Light: clear daylight (L)"
	_look_toggle.pressed.connect(_toggle_look)
	toggles.add_child(_look_toggle)
	var again := Button.new()
	again.text = "Again, new seed (R)"
	again.pressed.connect(_again)
	toggles.add_child(again)
	var judging := HBoxContainer.new()
	middle.add_child(judging)
	_verdict_label = Label.new()
	_verdict_label.custom_minimum_size = Vector2(170, 0)
	judging.add_child(_verdict_label)
	for verdict in ["good", "close", "bad"]:
		var button := Button.new()
		button.text = "%s (%s)" % [verdict.capitalize(), {"good": "1 / Y", "close": "2 / X", "bad": "3 / B"}[verdict]]
		button.add_theme_color_override("font_color", VERDICTS[verdict])
		button.pressed.connect(judge.bind(verdict))
		judging.add_child(button)
	_note = LineEdit.new()
	_note.placeholder_text = "A note on it (what's wrong, what's right)…"
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	judging.add_child(_note)
	var history := HBoxContainer.new()
	middle.add_child(history)
	var earlier := Button.new()
	earlier.text = "◀ Earlier ([ / LB)"
	earlier.pressed.connect(_step.bind(1))
	history.add_child(earlier)
	_history_label = Label.new()
	_history_label.text = "No runs yet"
	history.add_child(_history_label)
	var later := Button.new()
	later.text = "Later (] / RB) ▶"
	later.pressed.connect(_step.bind(-1))
	history.add_child(later)
	# Right: how it was made.
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(460, 0)
	columns.add_child(right)
	right.add_child(_heading("How it was made"))
	_details = RichTextLabel.new()
	_details.bbcode_enabled = true
	_details.scroll_following = true
	_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details.add_theme_font_size_override("normal_font_size", 14)
	right.add_child(_details)


static func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 20)
	return label
