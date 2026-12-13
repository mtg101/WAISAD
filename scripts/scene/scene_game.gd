extends Node3D
# gdlint: disable=max-line-length
## The game drawn from the language (plan step 2): say what happens, and the storyteller's answer
## in the language is drawn where the way has got to, and ridden into. Things come as plain blocks
## at once, the right size and colour in the right place, and each takes its own shape as the
## storyteller designs it, one at a time, only while it isn't reading a narration (golden rule 5:
## the player never waits for a design). Designs are kept by their words, so a thing said again is
## drawn at once.
##
## The journey starts with a narration of its own (everything is narrated). After `--`: `--fake`
## (the canned AI), `--say="first||second"` (narrations in turn, as if typed), `--shots=<folder>
## --every=<s> --until=<s>` (a picture every so often, then quit).

const SceneRide = preload("res://scripts/scene/scene_ride.gd")
const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const SceneDesigns = preload("res://scripts/scene/scene_designs.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const Language = preload("res://scripts/narration/language.gd")
const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

const OPENING := "We set off along the road on a bright morning, the carriage rocking gently."
## Seconds between narrations given on the command line.
const SAY_EVERY := 25.0

@export var start_fake := false

var backend: Node
## Designs are asked on a backend of their own, so a narration can stop one in flight.
var designer: Node
var service: NarrationService
var ride: SceneRide
## {words: design}: every design made, shared with the ride.
var designs := {}
## What the storyteller's told of where things are (Language.prompt's state): nothing at first, so the
## opening narration says it all (the prompt's own defaults fill the gaps).
var state := {}
var reading := false
var designing := false
## The design in flight was stopped for a narration: it's asked again.
var _design_stopped := false

var _waiting: Array = []
var _to_design: Array = []
var _about := {}
var _narration_of := {}
var _said: Array = []
var _next_say := INF
var _shots := ""
var _every := 3.0
var _until := 120.0
var _clock := 0.0
var _next_shot := 0.0
var _status: Label
var _entry: LineEdit
var _heard: Label


func _ready() -> void:
	var fake := start_fake
	for arg in OS.get_cmdline_user_args():
		if arg == "--fake":
			fake = true
		elif arg.begins_with("--say="):
			_said = Array(arg.trim_prefix("--say=").split("||", false))
		elif arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
		elif arg.begins_with("--every="):
			_every = float(arg.trim_prefix("--every="))
		elif arg.begins_with("--until="):
			_until = float(arg.trim_prefix("--until="))
	RunLog.write("scene_game", {"fake": fake})
	ride = SceneRide.new()
	ride.name = "Ride"
	ride.designs = designs
	add_child(ride)
	ride.camera.make_current()
	_build_ui()
	if fake:
		backend = FakeBackend.new()
	else:
		backend = OllamaBackend.new()
	add_child(backend)
	_status.text = "Getting the storyteller ready..."
	var warm: Dictionary = await backend.warm_up()
	if not warm.get("ok", false) and not fake:
		backend.queue_free()
		backend = FakeBackend.new()
		add_child(backend)
		_status.text = "Ollama isn't answering (%s), so the canned AI is telling it." % str(warm.get("error", ""))
	if backend is FakeBackend:
		designer = FakeBackend.new()
	else:
		designer = OllamaBackend.new()
	add_child(designer)
	service = NarrationService.new(backend)
	await narrate(OPENING)
	_entry.editable = true
	_entry.grab_focus()
	if not _said.is_empty():
		_next_say = 0.0


## Reads a narration in the language and draws its scene on the end of the way. One at a time:
## said while another's being read, it waits its turn.
func narrate(text: String) -> Dictionary:
	text = text.strip_edges()
	if text == "":
		return {}
	if reading:
		_waiting.append(text)
		_status.text = "Got it: next, once the one before is read."
		return {"queued": true}
	reading = true
	_heard.text = text
	_status.text = "The storyteller is reading it..."
	if designing:
		_design_stopped = true
		designer.stop()  # what's said comes first: that design's asked again once this is read
	var read: Dictionary = await service.read_language(text, state)
	reading = false
	var answer: Dictionary = read["answer"]
	if answer.is_empty():
		_status.text = "The storyteller didn't catch that: try saying it another way."
	else:
		var node := ride.add(answer)
		_after(answer)
		for words in SceneDrawer.wanted_designs(answer):
			if not designs.has(words) and not _to_design.has(words):
				_to_design.append(words)
				_about[words] = SceneDrawer.wanted_designs(answer)[words]
				_narration_of[words] = text
		_status.text = _saying(answer, node)
	if not _waiting.is_empty():
		narrate.call_deferred(_waiting.pop_front())
	return answer


## What the storyteller's told next time: where the traveller is, what they ride, and the light as
## the last answer gave it (in its own numbers).
func _after(answer: Dictionary) -> void:
	var place := str(answer.get("place", "")).strip_edges()
	state["where"] = place if place != "" and Language.stops(answer) else "on the way"
	var riding := str(answer.get("riding", "")).strip_edges()
	if riding != "":
		state["riding"] = riding
	var light: Dictionary = answer.get("light", {}) if answer.get("light", {}) is Dictionary else {}
	if not light.is_empty():
		state["time_of_day"] = "a time when the sun is %d° above the horizon and the sky is %s" % [int(float(light.get("sun_height_deg", 30))), str(light.get("sky_colour", ""))]
		state["weather"] = "cloud over %d%% of the sky and haze %d%%" % [int(float(light.get("cloud", 0)) * 100), int(float(light.get("haze", 0)) * 100)]


func _saying(answer: Dictionary, _node: Node3D) -> String:
	var reading_said := str(answer.get("reading", "")).strip_edges()
	var left := _to_design.size()
	return reading_said + ("  (shaping %d thing%s)" % [left, "" if left == 1 else "s"] if left > 0 else "")


func _process(delta: float) -> void:
	_clock += delta
	if _shots != "" and _clock >= _next_shot and not ride.scenes.is_empty():
		_next_shot = _clock + _every
		DirAccess.make_dir_recursive_absolute(_shots)
		get_viewport().get_texture().get_image().save_png("%s/%05.1f.png" % [_shots, _clock])
	if _shots != "" and _clock >= _until:
		get_tree().quit()
	if _next_say < INF:
		_next_say -= delta
		if _next_say <= 0.0 and not reading:
			if _said.is_empty():
				_next_say = INF
			else:
				narrate(str(_said.pop_front()))
				_next_say = SAY_EVERY
	if not reading and not designing and not _to_design.is_empty() and service != null:
		_design_next()


## The next design, asked while the storyteller's free; the scenes that want it drawn again.
func _design_next() -> void:
	designing = true
	_design_stopped = false
	var words: String = _to_design.pop_front()
	var design: Dictionary = await SceneDesigns.ask(designer, words, str(_about.get(words, "")), str(_narration_of.get(words, "")))
	designing = false
	if design.is_empty():
		if _design_stopped:
			_to_design.push_front(words)  # stopped for a narration: asked again after it
		return
	designs[words] = design
	for node in ride.wanting(words):
		ride.redraw(node)
	if not reading:
		_status.text = "Shaped: %s.%s" % [words, "  (%d more)" % _to_design.size() if not _to_design.is_empty() else ""]


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_top = -110
	box.offset_left = 16
	box.offset_right = -16
	box.offset_bottom = -12
	layer.add_child(box)
	_heard = Label.new()
	_heard.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_heard.add_theme_color_override("font_color", Color(1, 1, 0.85))
	_heard.add_theme_color_override("font_outline_color", Color.BLACK)
	_heard.add_theme_constant_override("outline_size", 6)
	box.add_child(_heard)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	_status.add_theme_constant_override("outline_size", 6)
	box.add_child(_status)
	_entry = LineEdit.new()
	_entry.placeholder_text = "Say what happens next, and press Enter"
	_entry.editable = false
	_entry.text_submitted.connect(func(text: String) -> void:
		_entry.text = ""
		narrate(text))
	box.add_child(_entry)
