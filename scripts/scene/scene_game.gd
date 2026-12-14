extends Node3D
# gdlint: disable=max-line-length
## The game drawn from the language : say what happens, and the storyteller's answer
## in the language is drawn where the way has got to, and ridden into. Things come as plain blocks
## at once, the right size and colour in the right place, and each takes its own shape as the
## storyteller designs it, one at a time, only while it isn't reading a narration (golden rule 5:
## the player never waits for a design). Designs are kept by their words, so a thing said again is
## drawn at once. Then each thing is made from a picture (`SceneMaker`: the storyteller writes the
## picture's prompt, an image model paints it, TripoSR shapes it), and the made shape takes the
## design's place; made shapes are kept too, so a thing said again comes made.
##
## The journey starts with a narration of its own (everything is narrated). After `--`: `--fake`
## (the canned AI), `--say="first||second"` (narrations in turn, as if typed), `--shots=<folder>
## --every=<s>` (a picture every so often), `--until=<s>` (quit then; 120 with shots).
##
## Fast then right (the plan's first step): `--right` has a bigger storyteller (the 35B on
## llama-server) read each narration again behind the quick one, and the scene changes to its answer in
## view (`SceneRide.correct`); `--fast=<ollama model>` picks the quick one (a small one, so both fit on
## the card). With both loaded, nothing's made from pictures: there's no room on the card for that too.
##
## Two readers checking each other (`--pair`): the meaning reader (`MeaningReader`, milliseconds)
## reads each narration too; where it disagrees with the storyteller on whether the traveller ends
## stopped, the traveller eases off and the storyteller reads it again thinking (the same model, so
## nothing more on the card), the scene put right in view if it changes its mind. With `--right` too,
## the bigger storyteller takes the second look, only where they disagree. A new narration stops the
## thinking (the player never waits behind it), and it's asked again once that's read.
##
## `--no-make`: nothing made from pictures (the card's wanted for something else), designs only.
##
## Each scene's reading is said aloud (`SceneSpeaker`, Kokoro on the processor); `--mute` for none.

const SceneRide = preload("res://scripts/scene/scene_ride.gd")
const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const SceneDesigns = preload("res://scripts/scene/scene_designs.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const SceneSpeaker = preload("res://scripts/scene/scene_speaker.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const Language = preload("res://scripts/narration/language.gd")
const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const LlamaServerBackend = preload("res://scripts/llm/llama_server_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const MeaningReader = preload("res://scripts/narration/meaning_reader.gd")

const OPENING := "We set off along the road on a bright morning, the carriage rocking gently."
## Seconds between narrations given on the command line.
const SAY_EVERY := 25.0

@export var start_fake := false
## The canned AI reads each narration again as the "right" storyteller (for tests; `--right` live).
@export var start_right := false
## Two readers checking each other (for tests; `--pair` live).
@export var start_pair := false

var backend: Node
## Designs are asked on a backend of their own, so a narration can stop one in flight.
var designer: Node
var service: NarrationService
## The bigger storyteller that reads each narration again and puts its scene right, if there is one.
var righter: Node
var right_service: NarrationService
var righting := false
## The second reader, if two are checking each other.
var meaning: MeaningReader
## Says each scene's reading aloud.
var speaker: SceneSpeaker
var ride: SceneRide
## {words: design}: every design made, shared with the ride.
var designs := {}
## What the storyteller's told of where things are (Language.prompt's state): nothing at first, so the
## opening narration says it all (the prompt's own defaults fill the gaps).
var state := {}
var reading := false
var designing := false
## Makes things from pictures, one at a time.
var maker: SceneMaker
## The design in flight was stopped for a narration: it's asked again.
var _design_stopped := false

var _waiting: Array = []
## The scene being read again now.
var _righting_node: Node3D
## {text, state, node, answer}: narrations read quickly, waiting to be read again by the righter.
var _to_right: Array = []
var _fast := ""
## The second look in flight was stopped for a narration: it's asked again.
var _right_stopped := false
var _no_make := false
var _to_design: Array = []
var _to_make: Array = []
var _about := {}
var _narration_of := {}
var _said: Array = []
var _next_say := INF
var _shots := ""
var _every := 3.0
var _until := INF
var _clock := 0.0
var _next_shot := 0.0
var _status: Label
var _entry: LineEdit
var _heard: Label


func _ready() -> void:
	var fake := start_fake
	var right := start_right
	var pair := start_pair
	var mute := false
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
		elif arg == "--mute":
			mute = true
		elif arg == "--no-make":
			_no_make = true
		elif arg == "--right":
			right = true
		elif arg == "--pair":
			pair = true
		elif arg.begins_with("--fast="):
			_fast = arg.trim_prefix("--fast=")
	if _shots != "" and _until == INF:
		_until = 120.0
	RunLog.write("scene_game", {"fake": fake, "right": right, "pair": pair, "fast": _fast})
	ride = SceneRide.new()
	ride.name = "Ride"
	ride.designs = designs
	add_child(ride)
	ride.camera.make_current()
	_build_ui()
	speaker = SceneSpeaker.new()
	add_child(speaker)
	if not fake and not mute:
		speaker.start()  # ready in a few seconds: readings before then aren't said
	if fake:
		backend = FakeBackend.new()
	else:
		backend = _ollama()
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
		designer = _ollama()
	add_child(designer)
	if right:
		if backend is FakeBackend:
			righter = FakeBackend.new()
		else:
			righter = LlamaServerBackend.new()
		add_child(righter)
		_status.text = "Getting the bigger storyteller ready..."
		var woke: Dictionary = await righter.warm_up()
		if woke.get("ok", false):
			right_service = NarrationService.new(righter)
		else:
			RunLog.write("right_unready", {"error": str(woke.get("error", ""))})
			_status.text = "The bigger storyteller isn't answering (%s): the quick one tells it alone." % str(woke.get("error", ""))
	if pair:
		meaning = MeaningReader.load_from() as MeaningReader
		if meaning == null:
			RunLog.write("pair_unready", {"error": "no meaning reader at %s" % MeaningReader.PATH})
		elif righter == null:
			if backend is FakeBackend:
				righter = FakeBackend.new()
			else:
				righter = _thinker()
			add_child(righter)
			right_service = NarrationService.new(righter)
	maker = SceneMaker.new()
	maker.fake = backend is FakeBackend
	if _no_make:
		maker.broken = "turned off (--no-make)"  # nothing made from pictures: the card's wanted for something else
	add_child(maker)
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
	if righting and _thinks_beside():
		_right_stopped = true
		righter.stop()  # the same: the second look's asked again once this is read
	var asked_with := state.duplicate(true)
	var read: Dictionary = await service.read_language(text, state)
	reading = false
	var answer: Dictionary = read["answer"]
	if answer.is_empty():
		_status.text = "The storyteller didn't catch that: try saying it another way."
	else:
		_want(answer, text)
		var node := ride.add(answer)
		_after(answer)
		_status.text = _saying(answer, node)
		speaker.say(str(answer.get("reading", "")))
		if meaning != null:
			_second_opinion(text, asked_with, node, answer)
		elif right_service != null:
			_to_right.append({"text": text, "state": asked_with, "node": node, "answer": answer})
	if not _waiting.is_empty():
		narrate.call_deferred(_waiting.pop_front())
	return answer


## The answer's things to be designed and made, and those made before drawn made at once.
func _want(answer: Dictionary, text: String) -> void:
	var wanted := SceneDrawer.wanted_designs(answer)
	for words in _things(answer):
		if maker.kept.has(words) and not designs.get(words, {}).has("made"):
			designs[words] = designs.get(words, {}).merged({"made": maker.kept[words]})  # made before: drawn made at once
		elif not maker.kept.has(words) and not _to_make.has(words) and maker.making != words:
			_to_make.append(words)
	for words in wanted:
		if not designs.get(words, {}).has("parts") and not _to_design.has(words):  # made but not designed: scatter needs the parts
			_to_design.append(words)
		_about[words] = wanted[words]
		_narration_of[words] = text


## The next narration read again by the bigger storyteller, as it was told then (the same state), and
## its scene put right in view. Where it agrees, nothing changes; the newest scene's answer is what
## the storytellers are told of next.
func _put_right() -> void:
	righting = true
	var was: Dictionary = _to_right.pop_front()
	while not ride.scenes.any(func(each): return each["node"] == was["node"]):
		RunLog.write("right_skipped", {"text": was["text"]})  # its scene's gone: not worth 20 s
		if _to_right.is_empty():
			righting = false
			return
		was = _to_right.pop_front()
	_righting_node = was["node"]
	var read: Dictionary = await right_service.read_language(str(was["text"]), was["state"])
	righting = false
	_righting_node = null
	if _right_stopped:
		_right_stopped = false
		_to_right.push_front(was)
		return
	var better: Dictionary = read["answer"]
	if better.is_empty() or not is_instance_valid(was["node"]):
		RunLog.write("right_none", {"text": was["text"], "empty": better.is_empty()})
		return
	if _without_reading(better) == _without_reading(was["answer"]):
		RunLog.write("right_agreed", {"text": was["text"], "ms": read.get("ms", 0)})
		return
	var last := ride.newest_said()
	var newest: bool = last >= 0 and ride.scenes[last]["node"] == was["node"]
	var said := ride.correct(was["node"], better)
	RunLog.write("right", {"text": was["text"], "ms": read.get("ms", 0), "how": said["how"], "newest": newest})
	if not said["corrected"]:
		return
	_want(better, str(was["text"]))
	if newest:
		_after(better)
		speaker.say(str(better.get("reading", "")))
	if not reading:
		_status.text = "Put right: %s" % str(said["how"])


## The meaning reader's reading of a narration the storyteller has read: where they disagree on
## whether the traveller ends stopped, the scene's read again (a second look).
func _second_opinion(text: String, asked_with: Dictionary, node: Node3D, answer: Dictionary) -> void:
	var check: Dictionary = await meaning.read(backend, MeaningReader.context(asked_with), text)
	var stops := Language.stops(answer)
	var agree: bool = check.is_empty() or bool(check["stops"]) == stops
	RunLog.write("meaning", {"text": text, "storyteller_stops": stops, "meaning": check.get("movement", ""), "agree": agree, "ms": check.get("ms", 0)})
	if not agree and right_service != null:
		_to_right.append({"text": text, "state": asked_with, "node": node, "answer": answer})


## A second look thinking on the storyteller's own model: the same Ollama, thinking.
func _thinker() -> Node:
	var thinker := _ollama() as OllamaBackend
	thinker.think = true
	thinker.chat_seconds = 90.0  # thinking runs about 30 s, sometimes far longer: past this, the scene stays as drawn
	thinker.reply_tokens = 6144
	return thinker


## Whether the second look shares the storyteller's model (so it waits while a narration's read).
func _thinks_beside() -> bool:
	return righter != null and not (righter is LlamaServerBackend)


## Whether the newest scene may yet be put right: its reading again waiting, or being read.
func _unsure() -> bool:
	if right_service == null:
		return false
	var last := ride.newest_said()
	if last < 0:
		return false
	var node: Node3D = ride.scenes[last]["node"]
	return _righting_node == node or _to_right.any(func(each): return each["node"] == node)


## An answer without the storyteller's own words for it: two readings of the same scene are never
## word for word the same.
static func _without_reading(answer: Dictionary) -> Dictionary:
	var rest := answer.duplicate()
	rest.erase("reading")
	return rest


func _ollama() -> Node:
	var ollama := OllamaBackend.new()
	if _fast != "":
		ollama.model = _fast
	return ollama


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


## The things' words in an answer (what gets made from a picture; scatter keeps its designs).
static func _things(answer: Dictionary) -> Array:
	var words := []
	for thing in answer.get("things", []) if answer.get("things", []) is Array else []:
		var what := str(thing.get("what", "")).strip_edges() if thing is Dictionary else ""
		if what != "" and not words.has(what):
			words.append(what)
	return words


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
	if _clock >= _until:
		get_tree().quit()
	if _next_say < INF:
		_next_say -= delta
		if _next_say <= 0.0 and not reading:
			if _said.is_empty():
				_next_say = INF
			else:
				narrate(str(_said.pop_front()))
				_next_say = SAY_EVERY
	if not righting and not _to_right.is_empty() and not (reading and _thinks_beside()):
		_put_right()
	ride.unsure = _unsure()
	if not reading and not designing and not _to_design.is_empty() and service != null:
		_design_next()
	elif not reading and not designing and _to_design.is_empty() and not _to_make.is_empty() and maker != null and not maker.busy and maker.broken == "" \
			and not (righter is LlamaServerBackend):  # both storytellers loaded: no room on the card to make things
		_make_next()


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
	designs[words] = design.merged({"made": designs[words]["made"]}, true) if designs.get(words, {}).has("made") else design  # a made shape stays
	for node in ride.wanting(words):
		ride.redraw(node)
	if not reading:
		_status.text = "Shaped: %s.%s" % [words, "  (%d more)" % _to_design.size() if not _to_design.is_empty() else ""]


## The next thing made from a picture: its prompt asked while the storyteller's free, then painted
## and shaped (the storyteller's free again meanwhile); the scenes that have it drawn again.
func _make_next() -> void:
	designing = true
	_design_stopped = false
	var words: String = _to_make.pop_front()
	var prompt := await maker.picture_prompt(designer, words, str(_about.get(words, "")), str(_narration_of.get(words, "")))
	designing = false
	if prompt == "":
		if _design_stopped:
			_to_make.push_front(words)  # stopped for a narration: asked again after it
		return
	if not reading:
		_status.text = "Painting and making: %s" % words
	var glb := await maker.paint_and_shape(words, prompt)
	if glb == "":
		if not reading:
			_status.text = "Couldn't make %s%s" % [words, " (%s)" % maker.broken if maker.broken != "" else ""]
		return
	designs[words] = designs.get(words, {}).merged({"made": glb}, true)
	for node in ride.wanting(words):
		ride.redraw(node)
	if not reading:
		_status.text = "Made: %s.%s" % [words, "  (%d more)" % _to_make.size() if not _to_make.is_empty() else ""]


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
