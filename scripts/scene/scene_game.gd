extends Node3D
# gdlint: disable=max-line-length
## The game drawn from the language : say what happens, and the storyteller's answer
## in the language is drawn where the way has got to, and ridden into. Things come as plain blocks
## at once, the right size and colour in the right place, and each takes its own shape as the
## storyteller designs it, one at a time, only while it isn't reading a narration (golden rule 5:
## the player never waits for a design). Then it's made from a picture (`SceneMaker`), in the design's
## place; designs and made shapes are kept by their words, between plays too: said again, it comes at once.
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
## Two readers checking each other (`--pair`): our own reader (`TrainedReader`, a 4B trained on
## Claude's labels, data/trained_reader.json) reads every narration too, in a fraction of a second,
## and only says what happens; where it disagrees with the storyteller on whether the traveller ends
## stopped, the scene's put right in view, ending as it says. Without it: the meaning reader
## (`MeaningReader`, milliseconds), and where that disagrees the traveller eases off and the
## storyteller reads it again thinking (the bigger storyteller with `--right`), stopped by a new
## narration (the player never waits behind it) and asked again once that's read.
##
## `--no-make`: nothing made from pictures (the card's wanted for something else), designs only.
##
## Each scene's reading is said aloud (`SceneSpeaker`, Kokoro on the processor); `--mute` for none.
##
## The world's kept between plays (`SceneWorld`, a journey's file in user://journeys: not for --fake, --say,
## --shots or --autoplay): the next play sets off again from the last place, and a place been to
## can be gone back to. `--fresh` starts a new journey (as Esc's "Start a new journey" does).
## `--autoplay=<turns>` plays itself (`SceneAutoplay`; --quest, --speed, --seed as the old game's).

const SceneRide = preload("res://scripts/scene/scene_ride.gd")
const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const SceneDesigns = preload("res://scripts/scene/scene_designs.gd")
const SceneStandIns = preload("res://scripts/scene/scene_stand_ins.gd")
const SceneAlready = preload("res://scripts/scene/scene_already.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const SceneWhole = preload("res://scripts/scene/scene_whole.gd")
const SceneSpeaker = preload("res://scripts/scene/scene_speaker.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const Language = preload("res://scripts/narration/language.gd")
const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const LlamaServerBackend = preload("res://scripts/llm/llama_server_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const MeaningReader = preload("res://scripts/narration/meaning_reader.gd")
const TrainedReader = preload("res://scripts/narration/trained_reader.gd")
const SuggestBar = preload("res://scripts/game/suggest_bar.gd")
const OptionsPanel = preload("res://scripts/game/options_panel.gd")
const Settings = preload("res://scripts/game/settings.gd")
const VoiceInput = preload("res://scripts/voice/voice_input.gd")
const WhisperBackend = preload("res://scripts/voice/whisper_backend.gd")
const FakeSpeech = preload("res://scripts/voice/fake_speech.gd")
const SceneIntro = preload("res://scripts/scene/scene_intro.gd")
const SceneDash = preload("res://scripts/scene/scene_dash.gd")
const Now = preload("res://scripts/dash/now.gd")
const DashStyle = preload("res://scripts/dash/dash_style.gd")
const SceneWorld = preload("res://scripts/scene/scene_world.gd")
const SceneStory = preload("res://scripts/scene/scene_story.gd")
const SceneAutoplay = preload("res://scripts/scene/scene_autoplay.gd")
const SceneProgress = preload("res://scripts/scene/scene_progress.gd")
## The mouse, its right button held, looks round: radians a pixel.
const MOUSE_LOOK := 0.004
## How far one notch of the mouse wheel moves the view in or out (m).
const WHEEL_STEP := 3.0
## How far the right stick must lean before it looks round.
const LOOK_DEAD_ZONE := 0.2
## How long what was heard (or picked) shows in the box before it's sent (seconds).
const SEND_AFTER := 1.5

const OPENING := "We set off along the road on a bright morning, the carriage rocking gently."
## The opening of a journey carried on from the last play: stopped where it got to (SceneWorld.stay_at).
const OPENING_AGAIN := "We are at %s, stopped there."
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
## Our own reader, the quick second look where the two readers disagree (data/trained_reader.json); null: the thinking one.
var trained: TrainedReader
## Where our own reader's saved (tests: somewhere else, or nowhere).
var trained_path := TrainedReader.PATH
var trained_backend: Node
## Says each scene's reading aloud.
var speaker: SceneSpeaker
var ride: SceneRide
## {words: design}: every design made, shared with the ride.
var designs := {}
## What the storyteller's told of where things are (Language.prompt's state): nothing at first, so the opening narration says it all (the prompt's own defaults fill the gaps).
var state := {}
var reading := false
var designing := false
## Makes things from pictures, one at a time; then whole from every side, when nothing else is waiting.
var maker: SceneMaker
var whole: SceneWhole
## The player's options (Esc), kept between plays (settings.gd).
var settings: ConfigFile
var voice: VoiceInput
var suggest_bar: SuggestBar
## The suggestions are asked on a backend of their own, so a narration can stop them.
var suggester: Node
## The testing dashboard (F1).
var dash: SceneDash
## A like thing made already drawn for a thing not yet made.
var stand_ins := SceneStandIns.new()
## Each thing's words above it, X on the pad or F3 turning them on and off.
var thing_names := preload("res://scripts/scene/scene_names.gd").new()
var map := preload("res://scripts/scene/scene_map.gd").new()
## The world kept between plays: its places, for going back.
var world: RefCounted
## The story so far, above the box.
var story: SceneStory
## What's being made and when (the list on screen, and the dashboard's first view).
var progress := SceneProgress.new()
## Every thing said, in the order first said (what the list shows).
var wanted_order: Array = []
## The thing being shaped now and since when ("": none); the one being made from a picture.
var shaping := ""
var shaping_since := 0.0
var making := ""
var making_since := 0.0
## The storyteller's reading of the last narration.
var last_reading := ""
## The design in flight was stopped for a narration: it's asked again.
var _design_stopped := false

var _waiting: Array = []
## The scene being read again now.
var _righting_node: Node3D
## The scenes our own reader is looking at again.
var _looking: Array = []
## {text, state, node, answer}: narrations read quickly, waiting to be read again by the righter.
var _to_right: Array = []
var _fast := ""
## The second look in flight was stopped for a narration: it's asked again.
var _right_stopped := false
var _no_make := false
var _to_design: Array = []
var _to_make: Array = []
## Things passed before their turn: made when nothing ahead is waiting.
var _made_later: Array = []
## Things done over (scene_do_over.gd), made before anything else waiting.
var _doing_over: Array = []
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
var _options: Dictionary = {}
## What's said, oldest first (the suggestions follow on from the last few).
var _story: Array = []
## Heard or picked, in the box, sent at _send_at unless it's changed.
var _pending := ""
## When the narration being read was sent (the clock), for the seconds shown while it's read.
var _reading_since := 0.0
## The title card while it gets ready (played, not tests or pictures).
var _intro: SceneIntro
var _send_at := INF


func _ready() -> void:
	var fake := start_fake
	var right := start_right
	var pair := start_pair
	var mute := false
	var fresh := false
	for arg in OS.get_cmdline_user_args():
		if arg == "--fresh":
			fresh = true
		elif arg == "--fake":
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
	var played := not fake and _said.is_empty() and _shots == "" and not SceneAutoplay.wanted()
	settings = Settings.load_from() if played else Settings.load_from("")
	world = SceneWorld.open(await preload("scene_journeys.gd").choose(self, played))  # carry on a journey or begin one (--journey= says which)
	if fresh:
		world.forget()
	var opening := OPENING
	if not world.is_new():
		state = world.data["state"].duplicate(true)
		opening = OPENING_AGAIN % (str(world.data["last"]) if str(world.data["last"]) != "" else "the place we got to")
	RunLog.write("scene_world", {"file": world.file, "places": world.been(), "carried_on": not world.is_new()})
	if not bool(settings.get_value("scene", "spoken")):
		mute = true
	voice = VoiceInput.new()
	if played:
		var whisper := WhisperBackend.new()
		whisper.executable = str(settings.get_value("voice", "server", whisper.executable))
		whisper.model = str(settings.get_value("voice", "model", whisper.model))
		voice.speech = whisper
	else:
		voice.speech = FakeSpeech.new()
	add_child(voice)
	voice.heard.connect(_to_send)
	voice.said.connect(func(text: String) -> void: _status.text = text)
	if played:
		_intro = SceneIntro.new()
		_intro.opening = opening
		add_child(_intro)
	ride = SceneRide.new()
	ride.name = "Ride"
	ride.designs = designs
	add_child(ride)
	ride.camera.make_current()
	for layer_part in [thing_names, map]:
		add_child(layer_part)  # each finds the ride and the world as its parent's
	_build_ui()
	for said_before in world.data["story"].slice(-SceneStory.SHOWN):
		story.entries.append({"said": said_before, "made": "before", "kind": "before"})
	dash = SceneDash.new()
	dash.game = self
	dash.settings = settings
	dash.playing = played
	add_child(dash)
	speaker = SceneSpeaker.new()
	speaker.voice = str(settings.get_value("scene", "storyteller_voice"))
	speaker.player.volume_linear = float(settings.get_value("scene", "storyteller_volume"))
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
	RunLog.write("warm_up", {"backend": backend.describe(), "ok": warm["ok"], "error": warm["error"], "ms": warm["ms"]})
	if not warm.get("ok", false) and not fake:
		backend.queue_free()
		backend = FakeBackend.new()
		add_child(backend)
		_status.text = "Ollama isn't answering (%s), so the canned AI is telling it." % str(warm.get("error", ""))
		_entry.placeholder_text = "The canned AI is telling it, so nothing is made: Ollama didn't answer. Quit and start again."
	if backend is FakeBackend:
		designer = FakeBackend.new()
		suggester = FakeBackend.new()
	else:
		designer = _ollama()
		suggester = _ollama()
	add_child(designer)
	add_child(suggester)
	if str(settings.get_value("voice", "narration")) == "push":
		voice.turn(true)  # whisper on the card beside the storyteller (our reader's on the processor)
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
	if pair and not await _trained_ready(backend is FakeBackend):
		meaning = MeaningReader.load_from() as MeaningReader  # no reader of our own: the meaning reader, and a thinking second look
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
	whole = SceneWhole.made_for(maker, ride, str(backend.get("model")) if backend is OllamaBackend else "")
	whole.made.connect(_made)
	add_child(whole)
	for part in [preload("scene_tiles.gd"), preload("scene_sound.gd"), preload("scene_expected.gd"), preload("scene_health.gd"), preload("scene_inspect.gd"), preload("scene_controls.gd"), preload("scene_arrival.gd"), preload("scene_motion.gd"), preload("scene_daylight.gd"), preload("scene_cards.gd"), preload("scene_do_over.gd"), preload("scene_storybook.gd")]: add_child(part.new())  # and health, logged; inspecting a thing while stopped; the controls on screen; the place's name arriving; things moving as said; the light moving on; far small things as painted cards
	stand_ins.game = self
	stand_ins.backend = FakeBackend.new() if backend is FakeBackend else _ollama()
	if stand_ins.backend is OllamaBackend:
		stand_ins.backend.embed_options = {"num_gpu": 0}  # the embedder on the processor: the card's for making
	stand_ins.add_child(stand_ins.backend)
	add_child(stand_ins)
	service = NarrationService.new(backend)
	await narrate(opening)
	if not maker.fake and maker.broken == "":
		maker.get_ready()  # started once the opening's read: loading beside it stalled that reading past 30 s
	if is_instance_valid(_intro):
		_intro.done()
	_entry.editable = true
	_entry.grab_focus()
	if not _said.is_empty():
		_next_say = 0.0
	if SceneAutoplay.wanted():
		add_child(SceneAutoplay.new())


## Reads a narration in the language and draws its scene on the end of the way. One at a time:
## said while another's being read, it waits its turn.
func narrate(text: String) -> Dictionary:
	text = text.strip_edges()
	if text == "":
		return {}
	if reading:
		_waiting.append(text)
		RunLog.write("queued", {"said": text})
		_status.text = "Got it: next, once the one before is read."
		return {"queued": true}
	RunLog.write("sent", {"said": text, "scene": true, "state": {"time_of_day": state.get("time_of_day", "morning"), "weather": state.get("weather", "clear"),
		"travel_mode": state.get("riding", ""), "where": state.get("where", "on the way")}})
	reading = true
	_reading_since = _clock
	_heard.text = "\u201c%s\u201d" % text
	_story.append(text)
	story.said(text)
	_pending = ""
	_send_at = INF
	if suggest_bar != null and suggest_bar.doing == "thinking":
		suggester.stop()  # what's said comes first: new suggestions follow it
	_status.text = "The storyteller is reading it..."
	if designing:
		_design_stopped = true
		designer.stop()  # what's said comes first: that design's asked again once this is read
	if righting and _thinks_beside():
		_right_stopped = true
		righter.stop()  # the same: the second look's asked again once this is read
	if world.been().is_empty():
		state.erase("been")
	else:
		state["been"] = world.been_told()
	var last := ride.newest_said()
	state["around"] = Language.around_of(ride.scenes[last]["answer"]) if last >= 0 else []  # what's there, kept: its words, its side
	var asked_with := state.duplicate(true)
	var where_before := str(state.get("where", ""))
	var read: Dictionary = await service.read_language(text, state, ride.scenes[last]["answer"] if last >= 0 else {})
	state.erase("around")  # only for this reading: what's round them changes as they go
	reading = false
	var answer: Dictionary = world.back_to(read["answer"], where_before)
	progress.took("read", _clock - _reading_since)
	last_reading = str(answer.get("reading", "")).strip_edges()
	story.made(text, answer, where_before)
	if answer.is_empty():
		_status.text = "The storyteller didn't catch that: try saying it another way."
	else:
		var first := ride.scenes.is_empty()
		answer = world.stay_at(answer) if first else answer  # carrying on: at the place stopped at, among its kept things
		_want(answer, text)
		answer = SceneAlready.keep(ride, answer)  # one already there is changed where it is, not drawn again ahead
		var node := ride.add(answer)
		if first:
			ride.be_there()  # carrying on: already there, not riding in
		_after(answer)
		world.after(text, answer, state)
		_status.text = ("The storyteller caught most of that: it can only do its best. " if read.get("cut", false) else "") + _saying(answer, node)
		speaker.say(str(answer.get("reading", "")))
		if trained != null:
			_trained_look(text, asked_with, node, answer)
		elif meaning != null:
			_second_opinion(text, asked_with, node, answer)
		elif right_service != null:
			_to_right.append({"text": text, "state": asked_with, "node": node, "answer": answer})
	if not _waiting.is_empty():
		narrate.call_deferred(_waiting.pop_front())
	return answer


## The answer's things to be designed and made, and those made before drawn made at once.
func _want(answer: Dictionary, text: String) -> void:
	var wanted := SceneDrawer.wanted_designs(answer)
	for words in _things(answer) + wanted.keys():
		if not wanted_order.has(words):
			wanted_order.append(words)
	for words in _things(answer) + wanted.keys():  # things and what's scattered, each made from a picture
		if maker.kept.has(words) and not designs.get(words, {}).has("made"):
			designs[words] = designs.get(words, {}).merged({"made": maker.kept[words]})  # made before: drawn made at once
		elif not maker.kept.has(words) and not _to_make.has(words) and maker.making != words:
			_made_later.erase(words)  # said again: ahead now
			_to_make.append(words)
		if not maker.kept.has(words):
			stand_ins.want(words)  # a like thing made already stands in meanwhile
	for words in wanted:
		designs.merge(maker.kept_design(words, designs.get(words, {})), true)  # shaped in an earlier play: kept, not asked again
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
	_want(better, str(was["text"]))  # first, so what's kept is drawn as it is (shaped, made) at once
	var said := ride.correct(was["node"], better)
	RunLog.write("right", {"text": was["text"], "ms": read.get("ms", 0), "how": said["how"], "newest": newest})
	if not said["corrected"]:
		return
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


## Our own reader made ready as the second look, if there's one saved and Ollama has it.
func _trained_ready(fake: bool) -> bool:
	trained = TrainedReader.load_from(trained_path) as TrainedReader
	if trained == null:
		return false
	if fake:
		trained_backend = FakeBackend.new()
	else:
		var ollama := OllamaBackend.new()
		ollama.model = trained.model
		ollama.options = {"temperature": 0.0, "seed": 1}  # as it was examined: one answer, the same each time
		ollama.chat_seconds = 15.0
		ollama.reply_tokens = 64  # its answer is a word in braces
		# On the processor (about 2 s a look, beside the scene, never waited for): the card's for the
		# storyteller and whisper. A short context: its question is about 250 tokens.
		ollama.options["num_gpu"] = 0
		ollama.options["num_ctx"] = 1024
		trained_backend = ollama
	add_child(trained_backend)
	_status.text = "Getting our own reader ready..."
	var woke: Dictionary = await trained_backend.warm_up()
	RunLog.write("trained_reader", {"model": trained.model, "ok": woke.get("ok", false), "error": str(woke.get("error", "")), "ms": woke.get("ms", 0)})
	if not woke.get("ok", false):
		trained_backend.queue_free()
		trained_backend = null
		trained = null
	return trained != null


## Our own reader reads every narration too, and says whether the traveller ends stopped: where it
## disagrees with the storyteller, the scene's put right in view to its reading (the storyteller's
## answer, ending as our reader says). It's right far more often (98% on the exam, the storyteller 75%).
func _trained_look(text: String, asked_with: Dictionary, node: Node3D, answer: Dictionary) -> void:
	_looking.append(node)
	var look: Dictionary = await trained.read(trained_backend, MeaningReader.context(asked_with), text)
	_looking.erase(node)
	var stops := Language.stops(answer)
	RunLog.write("trained_look", {"text": text, "storyteller_stops": stops, "movement": look.get("movement", ""),
		"agree": look.is_empty() or bool(look["stops"]) == stops, "ms": look.get("ms", 0)})
	if look.is_empty() or bool(look["stops"]) == stops or not is_instance_valid(node):
		return
	var better := answer.duplicate(true)
	better["ends"] = Language.STOPPED if bool(look["stops"]) else Language.STILL_TRAVELLING
	var last := ride.newest_said()
	var newest: bool = last >= 0 and ride.scenes[last]["node"] == node
	var said := ride.correct(node, better)
	RunLog.write("right", {"text": text, "ms": look.get("ms", 0), "how": said["how"], "newest": newest, "by": "trained reader"})
	if said["corrected"]:
		story.put_right(text, better)
	if said["corrected"] and newest:
		if Language.stops(better) and str(better.get("place", "")).strip_edges() == "":
			state["where"] = asked_with.get("where", state.get("where", ""))  # stopped, no place named: where it was before
		_after(better)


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
	var last := ride.newest_said()
	if last < 0:
		return false
	var node: Node3D = ride.scenes[last]["node"]
	if _looking.has(node):
		return true
	if right_service == null:
		return false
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


## What the storyteller's told next time: where the traveller is, what they ride, the light as the last answer gave it, how rolling the land is.
func _after(answer: Dictionary) -> void:
	var place := str(answer.get("place", "")).strip_edges()
	if not Language.stops(answer):
		state["where"] = "on the way"
	elif place != "":
		state["where"] = place
	# stopped with no place named: still where it was (a stop on the way stays on the way)
	var riding := str(answer.get("riding", "")).strip_edges()
	if riding != "":
		state["riding"] = riding
	var light: Dictionary = answer.get("light", {}) if answer.get("light", {}) is Dictionary else {}
	if not light.is_empty():
		state["time_of_day"] = Language.time_told(light)  # how high the sun is, which way it's going, the sky
		state["swells"] = answer.get("swells_m", state.get("swells"))  # how rolling the land is (draft 49), told next time
		state["weather"] = str(answer.get("weather", "")).strip_edges() if str(answer.get("weather", "")).strip_edges() != "" else "cloud over %d%% of the sky and haze %d%%" % [int(float(light.get("cloud", 0)) * 100), int(float(light.get("haze", 0)) * 100)]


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
	if is_instance_valid(_intro) and _status != null:
		_intro.doing(_status.text)
	ride.look_input = look_stick()
	ride.view_input = look_stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	if reading:
		# Heard, and being read: said at once and counted, so the wait is never a silence.
		var waiting := "  (%d more after it)" % _waiting.size() if not _waiting.is_empty() else ""
		_status.text = "Heard. The storyteller is reading it... %d s%s" % [int(_clock - _reading_since), waiting]
		_heard.modulate.a = 0.65 + 0.35 * cos(TAU * (_clock - _reading_since) / 1.6)
	else:
		_heard.modulate.a = 1.0
	if _clock >= _send_at:
		_send_at = INF
		if _entry.text == _pending and _pending != "":
			_entry.text = ""
			narrate(_pending)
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
	elif not reading and not designing and _to_design.is_empty() and not (_to_make.is_empty() and _made_later.is_empty()) and can_make() and not maker.busy:
		_make_next()
	if can_make() and (whole.urgent() or (not reading and not designing and _to_design.is_empty() and _to_make.is_empty() and _made_later.is_empty())):
		whole.next(true)  # the ride made whole at once, beside reading and designing (its facing); the rest when nothing else is waiting


## The next design, asked while the storyteller's free; the scenes that want it drawn again.
func _design_next() -> void:
	designing = true
	_design_stopped = false
	var words: String = _to_design.pop_front()
	shaping = words
	shaping_since = _clock
	var design: Dictionary = await SceneDesigns.ask(designer, words, str(_about.get(words, "")), str(_narration_of.get(words, "")))
	designing = false
	shaping = ""
	if not design.is_empty():
		progress.took("design", _clock - shaping_since)
	if design.is_empty():
		if _design_stopped:
			_to_design.push_front(words)  # stopped for a narration: asked again after it
		return
	designs[words] = design.merged(SceneStandIns.shapes_of(designs.get(words, {})), true)  # a made shape, or its stand-in, stays
	maker.keep_design(words, design)
	for node in ride.wanting(words):
		ride.redraw(node, words)
	if not reading:
		_status.text = "Shaped: %s.%s" % [words, "  (%d more)" % _to_design.size() if not _to_design.is_empty() else ""]


## The next thing made from a picture: its prompt asked while the storyteller's free, then painted
## and shaped (the storyteller's free again meanwhile); the scenes that have it drawn again.
func _make_next() -> void:
	var words := _next_to_make()
	if words == "":
		return
	designing = true
	_design_stopped = false
	making = words
	making_since = _clock
	var prompt := await maker.picture_prompt(designer, words, str(_about.get(words, "")), str(_narration_of.get(words, "")))
	designing = false
	if prompt == "":
		making = ""
		if _design_stopped:
			_to_make.push_front(words)  # stopped for a narration: asked again after it
		return
	if not reading:
		_status.text = "Painting and making: %s" % words
	var glb := await maker.paint_and_shape(words, prompt)
	making = ""
	if glb != "":
		progress.took("make", _clock - making_since)
	if glb == "":
		if not reading:
			_status.text = "Couldn't make %s%s" % [words, " (%s)" % maker.broken if maker.broken != "" else ""]
		return
	_made(words, glb)
	whole.want(words)
	if not reading:
		_status.text = "Made: %s.%s" % [words, "  (%d more)" % _to_make.size() if not _to_make.is_empty() else ""]


## A made shape (TripoSR's, or whole from every side) drawn where it's wanted.
func _made(words: String, glb: String) -> void:
	designs[words] = designs.get(words, {}).merged({"made": glb}, true)
	for node in ride.wanting(words):
		ride.redraw(node, words)


## The waiting thing to make next: the nearest ahead (in the scene ridden through, or the next to come), the newest of those as near.
## Things whose scenes are all behind wait in _made_later, made (newest first) only when nothing ahead waits, kept for next time.
func _next_to_make() -> String:
	if not _doing_over.is_empty():  # done over (scene_do_over.gd): the player's waiting on it, ahead or not
		_to_make.erase(_doing_over[0])
		return str(_doing_over.pop_front())
	var best := ""
	var best_away := INF
	for words in _to_make.duplicate():
		var away: float = ride.ahead_all().get(str(words), INF)
		if away == INF:
			_to_make.erase(words)
			if not _made_later.has(words):
				_made_later.append(words)
			RunLog.write("made_skipped", {"what": words, "why": "passed: made later"})
		elif away <= best_away:
			best = str(words)
			best_away = away
	_to_make.erase(best)
	if best == "" and not _made_later.is_empty():
		best = str(_made_later.pop_back())
	return best


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_top = -130
	box.offset_left = 16
	box.offset_right = -16
	box.offset_bottom = -12
	layer.add_child(box)
	_heard = Label.new()
	_heard.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_heard.add_theme_color_override("font_color", Color(1, 1, 0.85))
	_heard.add_theme_font_size_override("font_size", 22)  # what was said, plain to see the moment it's sent
	_heard.add_theme_color_override("font_outline_color", Color.BLACK)
	_heard.add_theme_constant_override("outline_size", 6)
	box.add_child(_heard)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	_status.add_theme_constant_override("outline_size", 6)
	box.add_child(preload("res://scripts/util/backing.gd").on(_status))  # on a dark backing, to read over the scene
	_entry = LineEdit.new()
	_entry.placeholder_text = "Say what happens next, and press Enter"
	_entry.keep_editing_on_text_submit = true  # ready for the next line after Enter, not a click away (playtest, 23 Dec)
	_entry.editable = false
	_entry.text_submitted.connect(func(text: String) -> void:
		_entry.text = ""
		narrate(text))
	_entry.text_changed.connect(func(_text: String) -> void: _send_at = INF)  # changed: sent with Enter
	box.add_child(_entry)
	story = SceneStory.new()
	story.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	story.custom_minimum_size = Vector2(560, 0)
	story.grow_vertical = Control.GROW_DIRECTION_BEGIN
	story.offset_left = 16
	story.offset_bottom = -136
	layer.add_child(story)
	suggest_bar = SuggestBar.new()
	suggest_bar.game = self
	suggest_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	suggest_bar.custom_minimum_size = Vector2(380, 0)  # narrow, the lines wrapping: it hid what you looked at
	suggest_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	suggest_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	suggest_bar.offset_right = -12  # near the edge: room for the scene
	suggest_bar.offset_bottom = -130
	suggest_bar.picked.connect(_to_send)
	layer.add_child(suggest_bar)
	_options = OptionsPanel.build(layer, _set_voice, self)  # the Esc menu: pause page, and options in groups
	var column: VBoxContainer = _options["voice"]
	OptionsPanel.toggle(column, "Storyteller speaks its reading aloud (from the next play)", bool(settings.get_value("scene", "spoken")), func(on: bool) -> void: _keep("spoken", on))
	_options["storyteller_voice"] = OptionsPanel.voice_row(column, func(id: String) -> void:
		speaker.voice = id
		_keep("storyteller_voice", id)
		speaker.say("This is how your journey will be told."))
	OptionsPanel.volume_row(_options["sound"], float(settings.get_value("scene", "storyteller_volume")), func(loud: float) -> void:
		speaker.player.volume_linear = loud
		_keep("storyteller_volume", loud))
	_show_voice()


## Heard or picked: in the box, and sent after a moment unless it's changed.
func _to_send(text: String) -> void:
	_pending = text
	_entry.text = text
	_entry.caret_column = text.length()
	_status.text = "\"%s\": type to change it first." % text
	_send_at = _clock + SEND_AFTER


func _input(event: InputEvent) -> void:
	var options_key: bool = (event is InputEventKey and event.keycode == KEY_ESCAPE) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START)
	if options_key and event.is_pressed() and not event.is_echo():
		_show_options(not _options["panel"].visible)
		get_viewport().set_input_as_handled()
		return
	if _view_event(event):
		return
	if _panel_key(event):
		get_viewport().set_input_as_handled()
		return
	if not _options.is_empty() and _options["panel"].visible:
		return
	if voice != null and voice.handle(event):
		get_viewport().set_input_as_handled()


## Looking round, moving the view in and out, and the names over things: whether it was one of those.
func _view_event(event: InputEvent) -> bool:
	if event.is_pressed() and ((event is InputEventJoypadButton and event.button_index == JOY_BUTTON_RIGHT_STICK) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE)):
		ride.recentre()  # looking ahead again
		return true
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_LEFT_STICK and event.pressed:
		ride.view_home()  # the view back behind what's ridden
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		ride.move_view(WHEEL_STEP * (-1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0))
		return true
	if (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X and event.pressed) or (event is InputEventKey and event.keycode == KEY_F3 and event.pressed and not event.echo):
		thing_names.toggle()
		return true
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
		ride.look_by((event as InputEventMouseMotion).relative * MOUSE_LOOK)
		return true
	return false


## F1 shows or hides the dashboard (with the list of what's being made): whether it was one.
func _panel_key(event: InputEvent) -> bool:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return false
	if event.keycode == KEY_F1 and dash != null:
		dash.toggle()
		return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and voice != null:
		voice.lost_focus()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and world != null:
		OptionsPanel.closed(self)  # closed with X: kept, and its ending watched, as Save and quit


func _show_options(on: bool) -> void:
	_options["panel"].visible = on
	_show_voice()
	OptionsPanel.fill_voices(_options["storyteller_voice"], speaker.voices, speaker.voice)
	if on:
		OptionsPanel.opened(_options)
	elif _entry.editable:
		_entry.grab_focus()


func _set_voice(mode: String) -> void:
	settings.set_value("voice", "narration", mode)
	Settings.save_to(settings)
	RunLog.write("settings", {"voice": mode})
	await voice.turn(mode == "push")
	_show_voice()


func _show_voice() -> void:
	if _options.is_empty():
		return
	_options["choice"].select(Settings.VOICE.find(str(settings.get_value("voice", "narration"))))
	_options["note"].text = voice.note()


## An option kept in settings' [scene] section, and logged.
func _keep(key: String, value: Variant) -> void:
	settings.set_value("scene", key, value)
	Settings.save_to(settings)
	RunLog.write("settings", {key: value})


## The basics for playtesting (the dashboard's first view): what's being made, what's next, when.
func progress_text() -> String:
	return progress.text(self)


## Things are made from pictures this play: the maker works, and both storytellers aren't loaded
## (no room on the card for that too).
func can_make() -> bool:
	return maker != null and maker.broken == "" and not (righter is LlamaServerBackend)


## For the suggestions (suggest_bar.gd): the storyteller's free, nothing being read or waiting.
func can_suggest() -> bool:
	return service != null and _entry.editable and not reading and _waiting.is_empty()


## Where the traveller is, for the suggestions: the light and ride as the storyteller left them, the
## last few narrations, and at a place, the things the storyteller put there.
func suggest_context() -> Dictionary:
	var context := {"time_of_day": state.get("time_of_day", "morning"), "weather": state.get("weather", "clear"), "travel_mode": state.get("riding", ""),
		"where": state.get("where", "on the way"), "recent": _story.slice(-3)}
	if at_place():
		context["here"] = true
		context["place"] = "at %s, looking round" % str(state["where"])
		context["things"] = things_here()
	return context


func suggest_backend() -> Node:
	return suggester


## Stopped at a place (the newest scene stops, and somewhere's named): the suggestions are for
## being there.
func at_place() -> bool:
	var last := ride.newest_said() if ride != null else -1
	return last >= 0 and Language.stops(ride.scenes[last]["answer"]) and not str(state.get("where", "on the way")) in ["", "on the way"]


## The things kept round the place the traveller's at, in the storyteller's words.
func things_here() -> Array:
	var out := []
	for thing in world.place(str(state.get("where", ""))).get("things", []) if world != null else []:
		var what := str(thing.get("what", "")).strip_edges()
		if what != "" and not out.has(what):
			out.append(what)
	return out


## 1 to 8 pick a suggestion only with nothing typed and the options shut.
func keys_free() -> bool:
	return _entry.text == "" and (_options.is_empty() or not _options["panel"].visible)


## For the dashboard's Now panel (now.gd): what each part is doing this moment.
func now_rows(session: RefCounted) -> Array:
	var rows := [Now._ear(voice)]
	if reading:
		rows.append({"what": "Storyteller", "state": "reading what was said… %s%s" % [DashStyle.ms((_clock - _reading_since) * 1000.0), "  · %d waiting" % _waiting.size() if not _waiting.is_empty() else ""], "level": "busy"})
	else:
		rows.append({"what": "Storyteller", "state": "ready (%s)" % (backend.describe() if backend != null else "starting"), "level": "good" if backend != null else "busy"})
	rows.append({"what": "Our reader", "state": ("looking again at what was said…" if not _looking.is_empty() else "ready (%s, on the processor)" % trained.model) if trained != null else "not in use", "level": ("busy" if not _looking.is_empty() else "good") if trained != null else "off"})
	rows.append(Now._suggestions(self))
	var designs_now := "designing (%d more)" % _to_design.size() if designing else ("%d to design" % _to_design.size() if not _to_design.is_empty() else "nothing to design")
	rows.append({"what": "Designs", "state": designs_now, "level": "busy" if designing else "good"})
	rows.append_array(Now._made(maker, whole, _to_make.size()))
	rows.append({"what": "Journey", "state": "%s · %.0f m ridden%s" % [state.get("where", "on the way"), ride.along, " · stopping" if ride.stop_at < INF else ""], "level": "good"})
	rows.append(Now._card(session))
	rows.append(Now._speed())
	return rows


## The game's models in Ollama (the dashboard's share of the card).
func model_names() -> Array:
	var names := []
	if backend != null and backend.get("model") != null:
		names.append(str(backend.model))
	if trained != null:
		names.append(trained.model)
	return names


## The game's own share of the card, in MB: its models in Ollama, whisper, and Godot's drawing.
func card_share() -> Dictionary:
	return {"models": dash.models_mb if dash != null else 0, "whisper": 1200 if voice != null and voice.speech != null and voice.speech.started_here() else 0,
		"drawing": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0)}


## The controller's right stick, as a look-round direction (nothing inside its dead zone).
static func look_stick(x_axis := JOY_AXIS_RIGHT_X, y_axis := JOY_AXIS_RIGHT_Y) -> Vector2:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return Vector2.ZERO
	var stick := Vector2(Input.get_joy_axis(pads[0], x_axis), Input.get_joy_axis(pads[0], y_axis))
	if stick.length() < LOOK_DEAD_ZONE:
		return Vector2.ZERO
	return stick.normalized() * minf(1.0, (stick.length() - LOOK_DEAD_ZONE) / (1.0 - LOOK_DEAD_ZONE))
