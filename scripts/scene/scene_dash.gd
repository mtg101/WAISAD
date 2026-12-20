extends Node
# gdlint: disable=max-line-length
## The testing dashboard for the new game (dashboard.gd, the old game's, in a window of its own
## beside the game; F1 shows or hides it, and it's remembered): fed every run log line, the card
## sampled, its testing buttons answered here. Its "Now" panel asks the game (scene_game.now_rows).
##
##   dash.game = self; dash.settings = settings; dash.playing = played; add_child(dash)

const Dashboard = preload("res://scripts/dash/dashboard.gd")
const WindowPlaces = preload("res://scripts/dash/window_places.gd")
const Trail = preload("res://scripts/game/trail.gd")
const Card = preload("res://scripts/llm/card.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Settings = preload("res://scripts/game/settings.gd")
const SceneFrames = preload("res://scripts/scene/scene_frames.gd")
## The trail's lines kept.
const TRAIL_LINES := 400
## How often Ollama's asked what's loaded (for the game's share of the card).
const LOADED_SECONDS := 10.0

var game: Node
var settings: ConfigFile
## Played (not tests or pictures): two windows, placed as they were left; the card read.
var playing := false
var dashboard: Dashboard
var card: Card
## What the game's models in Ollama take on the card (MB), as Ollama last said.
var models_mb := 0
## How smoothly it's drawing: the frame rate and the slowest frames, shown and logged.
var frames := SceneFrames.new()
var _trail: Array = []
var _placed := false
var _since_loaded := LOADED_SECONDS


func _ready() -> void:
	if playing:
		get_tree().root.gui_embed_subwindows = false  # its own window, not drawn inside the game's
		WindowPlaces.place_game(get_window(), settings)
		card = Card.new()
		add_child(card)
	dashboard = Dashboard.new()
	dashboard.game = game
	dashboard.card = card
	dashboard.visible = false
	add_child(dashboard)
	dashboard.window_input.connect(func(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.keycode == KEY_F1:
			toggle())
	_connect_buttons()
	RunLog.watchers.append(_on_logged)
	frames.shown(self)
	show_it(playing and bool(settings.get_value("dashboard", "open", true)))
	if playing and by_you():
		get_tree().create_timer(1.5).timeout.connect(_to_front)  # once VS Code's debugger has attached


## Started by you (F5, or play.bat): both windows in front, the game last so it has the keys. Windows
## refuses the game's own request, so tools/to_front.ps1 does it. Never for autoplay or tests, which
## start the game minimized and out of the way.
func _to_front() -> void:
	var handles := []
	if dashboard.visible:
		handles.append(str(DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, dashboard.get_window_id())))
	handles.append(str(DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, get_window().get_window_id())))
	front(handles)


## Started by you (F5 with its debugger, or --front): never for autoplay or tests.
static func by_you() -> bool:
	return EngineDebugger.is_active() or OS.get_cmdline_user_args().has("--front")


## The windows (native handles) brought in front, the last with the keys (tools/to_front.ps1).
static func front(handles: Array) -> void:
	OS.create_process("powershell", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ProjectSettings.globalize_path("res://tools/to_front.ps1")] + handles, false)


func _exit_tree() -> void:
	RunLog.watchers.erase(_on_logged)


func _on_logged(line: Dictionary) -> void:
	if str(line.get("event", "")) == "scene" and line.get("filler", false):
		return  # the way going on every few seconds: not worth a line
	_trail.append_array(Trail.lines(line))
	if _trail.size() > TRAIL_LINES:
		_trail = _trail.slice(_trail.size() - TRAIL_LINES)
	dashboard.trail = _trail
	dashboard.add(line)


func _process(delta: float) -> void:
	frames.tick(delta)
	_since_loaded += delta
	if card != null and dashboard.visible and _since_loaded >= LOADED_SECONDS:
		_since_loaded = 0.0
		_read_loaded()


func _read_loaded() -> void:
	var loaded: Dictionary = await card.loaded()
	if not loaded.get("ok", false):
		return
	var ours: Array = game.model_names()
	var mb := 0
	for each in loaded["models"]:
		if ours.has(str(each.get("name", "")).trim_suffix(":latest")) or ours.has(str(each.get("name", ""))):
			mb += int(each.get("card_mb", 0))
	models_mb = mb


## F1: shown or hidden, and remembered for next time.
func toggle() -> void:
	show_it(not dashboard.visible)
	if playing:
		settings.set_value("dashboard", "open", dashboard.visible)
		Settings.save_to(settings)


func show_it(on: bool) -> void:
	if on and not dashboard.visible:
		if playing and not _placed:
			WindowPlaces.place_dashboard(dashboard, get_window(), settings)
			_placed = true
		dashboard.show()
		dashboard.refresh()
		get_window().grab_focus()
	elif not on and dashboard.visible:
		if playing:
			WindowPlaces.remember(get_window(), dashboard, settings)
		dashboard.hide()


## The testing buttons: say something, copy a narration's chain, a picture of the game, the logs,
## the speed. (Making a shape now and letting go of the models are the old game's.)
func _connect_buttons() -> void:
	var controls: Node = dashboard.controls
	var say := func(text: String) -> void:
		controls.said.text = text
	controls.narrate.connect(func(text: String) -> void: game.narrate(text))
	controls.shape_now.connect(func() -> void: say.call("Things are designed and made as soon as the storyteller's free: nothing to hurry."))
	controls.let_go.connect(func() -> void: say.call("Not in this game: its models stay loaded while it's played."))
	controls.speed.connect(func(times: float) -> void:
		Engine.time_scale = times
		RunLog.write("speed", {"times": times})
		say.call("Everything at %d× the speed." % int(times)))
	controls.copy_chain.connect(func() -> void:
		var text: String = dashboard.picked_chain()
		DisplayServer.clipboard_set(text)
		say.call("Copied %d characters." % text.length() if text != "" else "Nothing said yet to copy."))
	controls.screenshot.connect(func() -> void:
		var folder := ProjectSettings.globalize_path("res://reports/shots/play") if OS.has_feature("editor") else OS.get_user_data_dir().path_join("shots")
		DirAccess.make_dir_recursive_absolute(folder)
		var path := folder.path_join(Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_") + ".png")
		game.get_viewport().get_texture().get_image().save_png(path)
		RunLog.write("screenshot", {"path": path})
		say.call("Saved %s" % path))
	controls.open_logs.connect(func() -> void:
		OS.shell_open(RunLog.log_folder())
		say.call("Opened %s" % RunLog.log_folder()))
