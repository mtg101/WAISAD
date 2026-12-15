extends Node3D
# gdlint: disable=max-line-length
## The game, first version (M5): you're riding along a road, seen from the carriage. Type what
## happens next and press Enter. A journey ("we take the road over the hill, past a shrine") is
## built ahead as you go; an arrival ("at dusk we came to an inn by the river") is built out of
## sight and revealed round a bend or over a hill. The time of day and weather follow the words.
## When you've arrived, the place's twist shows at the foot of the screen. F1 shows every step and
## decision as it happens (trail.gd).
##
## Everywhere you arrive is canon (M6): saved, with the road narrated on the way, in the world file,
## and the world carries on from it next time. Narrate going back ("we went back to the inn by the
## river") and the road goes back the way you came, to the same place, laid out the same.
##
## Above the box, the last few narrations and where each has got to; said while the storyteller's
## busy, one waits its turn (M8). Out loud (M8): hold Alt or a controller's top face button, say it,
## let go; it shows in the box a moment before it's sent. Esc (Start): the options. The right stick
## looks round, and clicking it looks ahead again.
##
## After  --  on Godot's command line:
##   --fake                  answer from the fixtures (no Ollama)
##   --seed=<n>              a new world's seed (default 1)
##   --new                   start a new world (the saved one is replaced at the first narration)
##   --world=<file>          the world file (default user://world.json; none for --say and --shots)
##   --say="first||second"   narrate these in turn: each after the last has been ridden out
##   --shots=<folder>        save a picture every --every=<seconds> (default 2) until --until=<s>, then quit

const Atmosphere = preload("res://scripts/look/atmosphere.gd")
const Journey = preload("res://scripts/journey/journey.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const Models = preload("res://scripts/llm/models.gd")
const Card = preload("res://scripts/llm/card.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const OptionsPanel = preload("res://scripts/game/options_panel.gd")
const SuggestBar = preload("res://scripts/game/suggest_bar.gd")
const Visits = preload("res://scripts/game/visits.gd")
const SkySights = preload("res://scripts/look/sky_sights.gd")
const KitLoader = preload("res://scripts/journey/kit_loader.gd")
const WorldStore = preload("res://scripts/world/world_store.gd")
const Recall = preload("res://scripts/world/recall.gd")
const FallbackSpec = preload("res://scripts/narration/fallback_spec.gd")
const Settings = preload("res://scripts/game/settings.gd")
const Recorder = preload("res://scripts/voice/recorder.gd")
const PushToTalk = preload("res://scripts/voice/push_to_talk.gd")
const WhisperBackend = preload("res://scripts/voice/whisper_backend.gd")
const FakeSpeech = preload("res://scripts/voice/fake_speech.gd")
const Trail = preload("res://scripts/game/trail.gd")
const Workshop = preload("res://scripts/mesh/workshop.gd")
const ShapeMaker = preload("res://scripts/mesh/shape_maker.gd")
const FakeShapeMaker = preload("res://scripts/mesh/fake_shape_maker.gd")
const MadeShapes = preload("res://scripts/mesh/made_shapes.gd")
const StandInDesigns = preload("res://scripts/make/stand_in_designs.gd")
const Autoplay = preload("res://scripts/game/autoplay.gd")
const Dashboard = preload("res://scripts/dash/dashboard.gd")
const StoryWords = preload("res://scripts/game/story_words.gd")
const WindowPlaces = preload("res://scripts/dash/window_places.gd")
const TestActions = preload("res://scripts/dash/test_actions.gd")

const START_STATE := {"time_of_day": "dusk", "weather": "clear", "travel_mode": "road"}
const CHANGE_SECONDS := 5.0
## The last thing said out loud, as recorded (to listen to if it was misheard).
const LAST_RECORDING := "user://last_heard.wav"
## What's said while the next place is on its way, and on a journey, by the way of travelling.
const GOING_ON := {"road": "The road goes on a little further...", "river": "The river winds on a little further...", "rail": "The train runs on a little further...", "sea": "The boat sails on a little further..."}
## How the story list says the way of travelling.
## How far the right stick must go before the view turns (so a stick resting off-centre doesn't).
const LOOK_DEAD_ZONE := 0.2
## How many narrations the list above the box shows.
const STORY_LINES := 4
## How long the traveller stays at a place before going on, when the road after it was narrated
## on the way there.
const STAY_SECONDS := 8.0
## What the storyteller's doing, by NarrationService's stage (and looking for a place gone back to).
const STAGES := {"asking": "The storyteller is reading it", "asking again": "Asking the storyteller again", "checking": "Checking what it made of it",
	"keywords": "The storyteller failed: building it from your keywords", "recalling": "Looking for somewhere you've been that it means",
	"designing": "The storyteller is designing", "seeing": "Asking the storyteller what's seen on the way"}
## How many lines the F1 trail keeps.
const TRAIL_LINES := 400
## How long the game's quiet (nothing said, heard or waiting) before a shape's made.
const QUIET_SECONDS := 15.0
const ON_THE := {"road": "On the road", "river": "On the river", "rail": "On the train", "sea": "At sea"}

## Tests: start on the fake AI, and skip the warm-up wait.
static var start_fake := false
## Where the world's saved ("": nowhere). Tests point it somewhere of their own.
static var world_path := "user://world.json"
## How long what was heard shows in the box before it's sent (seconds).
static var heard_seconds := 1.5

var state := START_STATE.duplicate()
var journey: Journey
var atmosphere: Atmosphere
var service: NarrationService
var backend: Node
## The models on the graphics card: waits for room before loading one (models.gd).
var models: Models
var busy := false
## Makes shapes for things the kit hasn't got, while the game's quiet (workshop.gd).
var workshop: Workshop
## The testing dashboard: a window of its own (F1).
## What could happen next (suggest_bar.gd).
var suggest_bar: Node
var dashboard: Dashboard
var last_result := {}
## Canon: the places made, and the road between them.
var store: WorldStore
## The place the traveller's at ("" on the road), and the one they're going back to ("" if none).
var here := ""
var going_back := ""

## The options (Settings), and the ear: speech to text, and the microphone.
var settings: ConfigFile
var speech: Node
var recorder: Recorder
## "" until the speech backend's warmed up, then "ready", or why it isn't.
var speech_state := ""

## The last few narrations, for the list above the box: {said, made, kind ("thinking", "waiting",
## "travel", "arrive", "back", "failed", "refused"), journey (travel()'s number), done, at (sent)}.
var story: Array = []

var _arriving := {}
## Narrations said while the storyteller was busy, in order (their story entries).
var _queue: Array = []
## The F1 trail: every step and decision, in plain words (Trail), newest last.
var _trail: Array = []
## What was said, after a place still on its way, to do after it: in order, each {entry, spec, text,
## narrated (road), state (the time and weather it brings), arrive (whether it's a place)}.
var _held: Array = []
## What the storyteller's doing now (STAGES), why (asking again), and since when.
var _stage := ""
var _stage_detail := ""
var _stage_since := 0.0
## Hearing what was said (whisper's working).
var _hearing := false
## When the traveller goes on from a place, if the road after it's been narrated already (INF: not).
var _go_on_at := INF
var _ptt := PushToTalk.new()
## What was heard, and when it's sent (INF: not waiting to send).
var _heard := ""
var _send_at := INF
var _options: PanelContainer
var _voice_choice: OptionButton
var _voice_note: Label
var _hint: Label
var _story_label: Label

var _entry: LineEdit
var _status: Label
var _twist: Label
var _details: RichTextLabel
var _said: Array = []
var _shots_dir := ""
var _every := 2.0
var _until := 90.0
var _clock := 0.0
var _next_shot := 0.0
## What the status line said before the card was busy, to put back after.
var _before_card := ""
var _shot_count := 0
var _wait_until := 3.0
var _worst_frame := 0.0
var _just_shot := false
var _quiet_since := 0.0
## Played by someone (not the tests, nor a scripted run): the windows are placed and remembered.
var _playing := false
var _dashboard_placed := false


func _ready() -> void:
	RunLog.watchers.append(_on_logged)
	var world_seed := 1
	var fake := start_fake
	var fresh := false
	var at := world_path
	var chosen_world := false
	for arg in OS.get_cmdline_user_args():
		if arg == "--fake":
			fake = true
		elif arg == "--new":
			fresh = true
		elif arg.begins_with("--world="):
			at = arg.trim_prefix("--world=")
			chosen_world = true
		elif arg.begins_with("--seed="):
			world_seed = int(arg.trim_prefix("--seed="))
		elif arg.begins_with("--say="):
			_said = Array(arg.trim_prefix("--say=").split("||", false))
		elif arg.begins_with("--shots="):
			_shots_dir = arg.trim_prefix("--shots=")
		elif arg.begins_with("--every="):
			_every = float(arg.trim_prefix("--every="))
		elif arg.begins_with("--until="):
			_until = float(arg.trim_prefix("--until="))
	if (not _said.is_empty() or _shots_dir != "" or Autoplay.wanted()) and not chosen_world:
		at = ""
	store = WorldStore.open("" if fresh else at, world_seed)
	store.path = at
	if not store.data["state"].is_empty():
		state.merge(store.data["state"], true)
	world_seed = store.world_seed()
	RunLog.write("world", {"file": at, "seed": world_seed, "places": store.places().size(), "new": store.is_new()})
	KitLoader.start()
	atmosphere = Atmosphere.new()
	atmosphere.time_of_day = state["time_of_day"]
	atmosphere.weather = state["weather"]
	add_child(atmosphere)
	journey = Journey.new()
	journey.name = "Journey"
	journey.weather = state["weather"]
	add_child(journey)
	journey.begin(Catalogue.load_from(), world_seed)
	journey.camera.make_current()
	journey.arrived.connect(_on_arrived)
	_build_ui()
	_start_dashboard()
	if fake:
		backend = FakeBackend.new()
	else:
		backend = OllamaBackend.new()
	add_child(backend)
	models = Models.new()
	add_child(models)
	models.waiting.connect(_on_card_waiting)
	if not fake:
		var card := Card.new()
		models.add_child(card)
		models.card = card
		models.names = {"storyteller": backend.model, "embedder": backend.embed_model}
		dashboard.card = card
	dashboard.models = models
	_use_service(NarrationService.new(backend))
	journey.catalogue = service.catalogue
	settings = Settings.load_from()
	# Played (not tested): two ordinary windows, the game and the dashboard, as they were left.
	_playing = not start_fake and _said.is_empty() and _shots_dir == "" and DisplayServer.get_name() != "headless"
	if _playing:
		WindowPlaces.place_game(get_window(), settings)
	_show_dashboard(_playing and bool(settings.get_value("dashboard", "open", true)))
	recorder = Recorder.new()
	add_child(recorder)
	if start_fake or not _said.is_empty() or _shots_dir != "" or Autoplay.wanted():
		speech = FakeSpeech.new()
	else:
		speech = WhisperBackend.new()
		speech.executable = str(settings.get_value("voice", "server", speech.executable))
		speech.model = str(settings.get_value("voice", "model", speech.model))
	add_child(speech)
	_show_voice()
	if voice() != "off":
		_warm_speech()
	_status.text = "On the road at %s. Getting the storyteller ready..." % state["time_of_day"]
	_entry.editable = false
	var warm: Dictionary = await models.ready_for("storyteller", backend.warm_up)
	if warm["ok"]:
		await models.ready_for("embedder", _warm_embedder)
	RunLog.write("warm_up", {"backend": backend.describe(), "ok": warm["ok"], "error": warm["error"], "ms": warm.get("waited_ms", 0)})
	if not warm["ok"] and not fake:
		models.card = null
		backend.queue_free()
		backend = FakeBackend.new()
		add_child(backend)
		_use_service(NarrationService.new(backend))
		_status.text = "Ollama isn't answering (%s), so the canned AI is telling it. Say what happens next." % warm["error"]
	else:
		_status.text = _opening()
	_start_workshop(backend is FakeBackend)
	_entry.editable = true
	if Autoplay.wanted():
		add_child(Autoplay.new())
	_entry.grab_focus()


## The shape-maker (the fake one with the fake AI), and what the game learns (kept only with the real AI).
func _start_workshop(fake: bool) -> void:
	var maker: Node = FakeShapeMaker.new() if fake else ShapeMaker.new()
	add_child(maker)
	if not fake:
		models.names["shape_maker"] = maker.model
	workshop = Workshop.new()
	add_child(workshop)
	workshop.maker = maker
	workshop.models = models
	workshop.store = store
	workshop.catalogue = service.catalogue
	workshop.shaping.connect(_on_card_waiting)
	workshop.before_shaping = _rest_speech  # whisper makes room on the card for the shape-maker, and starts again after
	workshop.after_shaping = _wake_speech
	MadeShapes.use(store.data.get("shapes", {}))  # places are built with the world's shapes: those made before, and each one as it's made
	MadeShapes.designs = store.data.get("designs", {})
	workshop.shaped.connect(func(_word): MadeShapes.use(store.data.get("shapes", {})))


## Loads the embedding model (one small lookup), for the models' manager.
func _warm_embedder() -> Dictionary:
	var vectors: Array = await backend.embed(["a lantern"], "query")
	return {"ok": not vectors.is_empty(), "error": "" if not vectors.is_empty() else "no embeddings"}


## The card's too busy to load a model: say so on the status line, and put back what it said
## before once it isn't.
func _on_card_waiting(text: String) -> void:
	if text != "":
		if _before_card == "":
			_before_card = _status.text
		_status.text = text
	elif _before_card != "":
		_status.text = _before_card
		_before_card = ""


## What's said when the game's ready: a new world, or carrying on from the last place.
func _opening() -> String:
	var last := store.last_place()
	if last.is_empty():
		return "On the road at %s. Say what happens next: where the road goes, or where you arrive." % state["time_of_day"]
	return "On the road again, from %s, at %s. Say what happens next, or go back somewhere you've been." % [WorldStore.name_of(last), state["time_of_day"]]


func _use_service(with_service: NarrationService) -> void:
	service = with_service
	service.stage.connect(_on_stage)


func _on_stage(what: String, detail: String) -> void:
	_stage = what
	_stage_detail = detail
	_stage_since = _clock


## Narrates text: the world's time and weather follow, and the journey goes on, arrives, or goes
## back somewhere it's been. If the storyteller's busy with one already, it waits its turn
## ({"queued": true}); each is sent when the one before is done.
func narrate(text: String, entry := {}) -> Dictionary:
	if text.strip_edges() == "":
		return {}
	_send_at = INF
	_quiet_since = _clock
	# A narration comes first: the shape being made is left for later.
	if workshop != null and workshop.working:
		workshop.stop()
		_before_card = ""
	if _entry.text == text:
		_entry.text = ""
	if busy:
		RunLog.write("queued", {"said": text})
		_queue.append(_tell(text, "", "waiting"))
		_status.text = "Got it: that's next, once the storyteller's finished the one before."
		return {"queued": true}
	if entry.is_empty():
		entry = _tell(text, "", "thinking")
	var result := await _narrate_now(text, entry)
	if not _queue.is_empty():
		var next: Dictionary = _queue.pop_front()
		narrate.call_deferred(str(next["said"]), next)
	return result


func _narrate_now(text: String, entry: Dictionary) -> Dictionary:
	busy = true
	entry["kind"] = "thinking"
	entry["at"] = _clock
	RunLog.write("sent", {"said": text, "state": state})
	_on_stage("asking", "")
	# The storyteller may have been let go (Ollama's keep_alive) or pushed out: room first. The
	# embedder too (matching by meaning and going back use it).
	await models.ready_for("storyteller", backend.warm_up)
	await models.ready_for("embedder", _warm_embedder)
	# At a place, the storyteller's told its things, so you can go to them (M10).
	var told := state.duplicate()
	told["place"] = Visits.place_now(journey)
	var result: Dictionary = await service.narrate(text, told)
	last_result = result
	busy = false
	_stage = ""
	_show_details(result)
	if not result["ok"]:
		_status.text = "The storyteller didn't catch that: try saying it another way."
		_settle(entry, "not understood: nothing changes", "failed")
		return result
	busy = true
	entry["designed"] = await StandInDesigns.after(backend, store, service.catalogue, result, text, _on_stage)
	busy = false
	if workshop != null:
		workshop.want_from(result.get("substitutions", []))
	var spec: Dictionary = result["spec"]
	var was := state
	state = NarrationService.state_after(state, spec, result.get("language", {}))
	state["sky"] = SkySights.after(was, state, text)
	store.set_state(state)
	if str(spec.get("kind", "")) == "visit":
		_show_weather(state)
		_status.text = Visits.go(self, spec)
		_settle(entry, "to the %s" % str(spec["to"].get("id", "")).replace("_", " "), "visit")
		if _go_on_at < INF:
			_go_on_at = _clock + journey.on_foot.stroll.left() / 3.0 + STAY_SECONDS
		return result
	var narrated: Array = []
	var mode := ""
	if spec.get("travel", null) is Dictionary:
		mode = str(spec["travel"].get("mode", ""))
		narrated = spec["travel"].get("segments", []).map(func(each): return _with_mode(each, mode, SkySights.mood_now(state)))
	var arriving := str(spec.get("kind", "")) == "arrive"
	# Another place said before the one on its way is reached, or anything after that: held, and
	# done in order after a look round (its time and weather too).
	if not _held.is_empty() or (arriving and not journey.place_state in ["", "arrived"]):
		var before := _last_place_said()
		var hold := {"entry": entry, "spec": spec, "text": text, "narrated": narrated, "state": state.duplicate(), "arrive": arriving}
		_held.append(hold)
		entry["held"] = true
		entry["after"] = before
		RunLog.write("held", {"said": text, "after": before})
		_settle(entry, StoryWords.made_of(text, result, spec, state), "arrive" if arriving else "travel")
		_status.text = "Got it: after the %s, %s." % [before, "on to the next place" if arriving else "that road"]
		return result
	_show_weather(state)
	var back := {}
	if journey.place_state in ["", "arrived"]:
		busy = true
		_on_stage("recalling", "")
		RunLog.write("recalling", {})
		back = await Recall.find(text, store, backend, service.catalogue, here)
		busy = false
		_stage = ""
	if not back.is_empty():
		_go_back(back, narrated)
		state["where"] = "on the way back to " + WorldStore.name_of(back["place"])
		result["back_to"] = back["place"]["id"]
		_settle(entry, "back to %s, the way you came" % WorldStore.name_of(back["place"]), "back")
	elif arriving:
		# Started first, so the list doesn't read the place as already reached.
		_start_arrival(spec, text)
		_settle(entry, StoryWords.made_of(text, result, spec, state), "arrive")
	else:
		# Road narrated while a place is on its way: before it, if it's not in the way yet (it waits), or after it (ridden once you've looked round).
		var coming := journey.arrival_progress()
		var when := ""
		if str(coming["state"]) in ["laying_out", "building", "ready"]:
			when = " (before the %s: it waits)" % coming["type"] if coming["type"] != "" else " (before the place: it waits)"
		elif str(coming["state"]) in ["attached", "revealing"]:
			when = " (after the %s)" % coming["type"]
		_settle(entry, StoryWords.made_of(text, result, spec, state) + when, "travel")
		_start_road(entry, narrated)
		_status.text = "%s: %s." % [ON_THE.get(mode, ON_THE["road"]), ", ".join(PackedStringArray(spec.get("narration_echo", [])))]
	return result


func _show_weather(now: Dictionary) -> void:
	var seen: Array = now.get("sky", [])
	var camera := get_viewport().get_camera_3d()
	if seen.has("rainbow") and not atmosphere.sights.has("rainbow") and camera != null:
		atmosphere.rainbow_toward = -camera.global_transform.basis.z
	atmosphere.set_state(now["time_of_day"], now["weather"], CHANGE_SECONDS, seen)
	journey.weather = now["weather"]


func _start_arrival(spec: Dictionary, text: String) -> void:
	journey.arrive(spec["place"].merged({"called": str(spec.get("ends", ""))}), store.next_seed(), FallbackSpec.mode_named(text))
	_arriving = {"spec": spec, "narration": text}
	here = ""
	going_back = ""
	_go_on_at = INF
	_twist.text = ""
	_status.text = GOING_ON.get(journey.mode_ahead() if FallbackSpec.mode_named(text) == "" else FallbackSpec.mode_named(text), GOING_ON["road"])


func _start_road(entry: Dictionary, narrated: Array) -> void:
	entry["journey"] = journey.travel(narrated)
	store.add_road(narrated)
	here = ""
	_twist.text = ""


## The place the traveller's on the way to, or the last one held after it ("the hamlet").
func _last_place_said() -> String:
	for i in range(_held.size() - 1, -1, -1):
		if _held[i]["arrive"]:
			return str(_held[i]["spec"]["place"].get("type", "place")).replace("_", " ")
	var coming := str(journey.arrival_progress()["type"])
	if coming == "" and not _arriving.is_empty():
		coming = str(_arriving["spec"]["place"].get("type", "place")).replace("_", " ")
	return coming if coming != "" else "place"


## After a look round: what was said on the way here, in order, up to and including the next place.
func _go_on() -> void:
	RunLog.write("going_on", {"what": "the road narrated on the way here" if _held.is_empty() else "%d things said on the way here" % _held.size()})
	if _held.is_empty():
		journey.depart()
		here = ""
		_twist.text = ""
		_status.text = GOING_ON.get(journey.mode_ahead(), GOING_ON["road"])
		return
	while not _held.is_empty():
		var hold: Dictionary = _held.pop_front()
		var entry: Dictionary = hold["entry"]
		entry["held"] = false
		_show_weather(hold["state"])
		if hold["arrive"]:
			for other in story:
				if other != entry and other["kind"] in ["arrive", "back"]:
					other["done"] = true
			_start_arrival(hold["spec"], str(hold["text"]))
			break
		_start_road(entry, hold["narrated"])
		if journey.place_state == "arrived":
			journey.depart()
		_status.text = GOING_ON.get(journey.mode_ahead(), GOING_ON["road"])
	_show_story()


## A narration, at the foot of the list above the box (the last few are kept): its entry.
func _tell(said: String, made: String, kind: String) -> Dictionary:
	var entry := {"said": said, "made": made, "kind": kind, "journey": -1, "done": false, "at": _clock}
	story.append(entry)
	while story.size() > STORY_LINES:
		story.pop_front()
	_show_story()
	return entry


## What the storyteller made of a narration, now it's done.
func _settle(entry: Dictionary, made: String, kind: String) -> void:
	for other in story:
		if other != entry and kind in ["arrive", "back"] and other["kind"] in ["arrive", "back"] and not entry.get("held", false):
			other["done"] = true
	entry["made"] = made
	entry["kind"] = kind
	RunLog.write("story", {"said": entry["said"], "made": made, "kind": kind})
	_show_story()


## The list above the box: each narration, what was made of it, and where it's got to now.
func _show_story() -> void:
	if _story_label == null:
		return
	var lines := []
	for entry in story:
		var said: String = entry["said"]
		if said.length() > 60:
			said = said.left(57) + "..."
		var now := _where(entry) if entry["made"] == "" else "%s  (%s)" % [entry["made"], _where(entry)]
		lines.append("\"%s\"  →  %s%s" % [said, now, StoryWords.designed(entry.get("designed", []))])
	_story_label.text = "\n".join(PackedStringArray(lines))


## Where a narration has got to, in a few words.
func _where(entry: Dictionary) -> String:
	if entry["done"]:
		return "done"
	if entry.get("held", false):
		return "after the %s, once you've looked round" % entry["after"]
	var out := ""
	match str(entry["kind"]):
		"thinking":
			return "%s, %d s" % [StoryWords.doing(STAGES.get(_stage, "with the storyteller"), _stage_detail), int(_clock - float(entry["at"]))]
		"waiting":
			return "waiting its turn: the storyteller takes them one at a time"
		"failed", "refused":
			out = "skipped"
		"travel":
			out = StoryWords.where_on_the_way(journey.progress(int(entry["journey"])))
		"arrive", "back":
			out = StoryWords.where_the_place_is(journey.arrival_progress())
		"visit":
			out = "walking there, %d m to go" % int(journey.on_foot.stroll.left()) if journey.on_foot.stroll.walking() else "done"
	if out in ["done", "arrived"]:
		entry["done"] = true
	return out


## A segment with its way of travelling (the spec gives one for the whole journey) and the mood.
static func _with_mode(segment: Dictionary, mode: String, mood := "") -> Dictionary:
	var each := segment.merged({"mood": mood}, true)
	if mode != "" and not each.has("mode"):
		each["mode"] = mode
	return each


## Back the way you came, to a place already made: any road narrated now that's more than a plain
## stretch, then the road ridden since you were last there, in reverse.
func _go_back(back: Dictionary, narrated: Array) -> void:
	var made: Dictionary = back["place"]
	var route := narrated.filter(func(s): return not (s.get("feature", "") in ["straight", "bend"] and s.get("passing", []).is_empty()))
	route.append_array(store.route_back(made["id"]))
	journey.travel(route)
	store.add_road(route)
	journey.arrive(made["spec"], int(made["seed"]), str(route[-1].get("mode", "")) if not route.is_empty() else "")
	here = ""
	going_back = made["id"]
	_twist.text = ""
	_status.text = "Back the way you came, to %s..." % WorldStore.name_of(made)
	RunLog.write("going_back", {"place": made["id"], "type": made["type"], "score": back["score"], "candidates": back["candidates"], "route": route})


func _on_arrived(plan: Dictionary) -> void:
	_wait_until = _clock + 4.0
	var going_on := ""
	if journey.has_road_queued() or not _held.is_empty():
		# What comes after it was narrated on the way here: look round, then go on.
		_go_on_at = _clock + STAY_SECONDS
		going_on = " Going on in %d s: you've said what's next." % int(STAY_SECONDS)
	if going_back != "":
		here = going_back
		going_back = ""
		store.visit(here)
		_status.text = ("You're back at %s." % WorldStore.name_of(store.place(here))) + (going_on if going_on != "" else " Say where you go next.")
		return
	_status.text = ("You've arrived: %s." % str(plan["type"]).replace("_", " ")) + (going_on if going_on != "" else " Say where you go next.")
	if _arriving.is_empty():
		return
	var spec: Dictionary = _arriving["spec"]
	_twist.text = str(spec.get("twist", ""))
	var made := store.add_place(spec, str(_arriving["narration"]), int(journey.place["seed"]))
	_arriving = {}
	here = made["id"]
	store.visit(here)
	var vectors: Array = await backend.embed([WorldStore.description(made)], "document")
	if not vectors.is_empty():
		store.set_embedding(made["id"], vectors[0])


## The first controller's right stick, past its dead zone and scaled back to 0..1 from there
## (looking round; on the keyboard, not yet: its keys are for typing).
static func look_stick() -> Vector2:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return Vector2.ZERO
	var stick := Vector2(Input.get_joy_axis(pads[0], JOY_AXIS_RIGHT_X), Input.get_joy_axis(pads[0], JOY_AXIS_RIGHT_Y))
	if stick.length() < LOOK_DEAD_ZONE:
		return Vector2.ZERO
	return stick.normalized() * minf(1.0, (stick.length() - LOOK_DEAD_ZONE) / (1.0 - LOOK_DEAD_ZONE))


## Voice narration: "off", "push" (push to talk) or "always" (not yet).
func voice() -> String:
	return str(settings.get_value("voice", "narration"))


func set_voice(mode: String) -> void:
	settings.set_value("voice", "narration", mode)
	Settings.save_to(settings)
	RunLog.write("settings", {"voice": mode})
	if mode != "off" and speech_state == "":
		_warm_speech()
	_show_voice()


func _warm_speech() -> void:
	speech_state = "starting"
	_show_voice()
	var warm: Dictionary
	if speech.has_method("running") and not await speech.running():
		warm = await models.ready_for("speech", speech.warm_up)  # starting whisper: room first
	else:
		warm = await speech.warm_up()
	speech_state = "ready" if warm["ok"] else str(warm["error"])
	RunLog.write("speech_warm_up", {"backend": speech.describe(), "ok": warm["ok"], "error": warm["error"], "ms": warm.get("ms", warm.get("waited_ms", 0))})
	_show_voice()


## Whisper lets go of the card while a shape's made (only if the game started it).
func _rest_speech() -> void:
	if speech.started_here() and speech.let_go():
		speech_state = "resting"
		RunLog.write("speech_rests", {"backend": speech.describe()})
		_show_voice()


## Whisper back after resting (with voice on; with it off, it starts when it's turned on).
func _wake_speech() -> void:
	if speech_state != "resting":
		return
	speech_state = ""
	_quiet_since = _clock
	if voice() != "off":
		_warm_speech()


## Push to talk pressed: listen (unless the storyteller's busy, or there's nothing to listen with).
func start_listening() -> void:
	if _hearing:
		_status.text = "Still hearing the last one: a moment."
		return
	if speech_state == "resting":
		# Speaking matters more than a shape: it stops (and stays queued), and whisper starts again.
		workshop.stop()
		_wake_speech()
		_status.text = "Whisper's starting again (it made room for a shape): a moment, or type it."
		return
	if speech_state != "ready":
		_status.text = "Voice isn't working (%s): type it instead. Esc for options." % ("still starting" if speech_state == "starting" else speech_state)
		return
	_send_at = INF
	recorder.start()
	_status.text = "Listening... let go to send."


## Push to talk let go: what was said is heard and sent (or, if `send` is false, dropped).
func stop_listening(send: bool) -> void:
	if not recorder.is_listening():
		return
	var seconds := recorder.seconds()
	var wav := recorder.stop()
	var loudest := recorder.peak()
	if not send:
		_status.text = "Not sent: hold Alt and say it again."
		RunLog.write("heard", {"dropped": true, "seconds": seconds, "peak": loudest})
		return
	# The last recording's kept, to listen to if it was misheard.
	var file := FileAccess.open(LAST_RECORDING, FileAccess.WRITE)
	if file != null:
		file.store_buffer(wav)
	if loudest < 0.001 and not speech is FakeSpeech:
		_status.text = "The microphone gave nothing: check it's the default recording device in Windows' sound settings."
		RunLog.write("heard", {"silent": true, "seconds": seconds, "peak": loudest})
		return
	await hear(wav, seconds, loudest)


## Words from a recording, into the narration box; sent after heard_seconds unless they're changed.
func hear(wav: PackedByteArray, seconds := 0.0, loudest := 0.0) -> void:
	_hearing = true
	_status.text = "Hearing..."
	var heard: Dictionary = await speech.transcribe(wav)
	_hearing = false
	RunLog.write("heard", {"backend": speech.describe(), "ok": heard["ok"], "text": heard["text"], "error": heard["error"], "ms": heard["ms"], "seconds": seconds, "peak": loudest})
	if not heard["ok"]:
		_status.text = "Couldn't hear that (%s): say it again, or type it." % heard["error"]
		return
	if str(heard["text"]) == "":
		_status.text = "No words heard: hold Alt and say it again."
		return
	_heard = heard["text"]
	_entry.text = _heard
	_entry.caret_column = _heard.length()
	_status.text = "Heard: \"%s\". Type to change it first." % _heard
	_send_at = _clock + heard_seconds


## For the suggestions (suggest_bar.gd): the storyteller's free (no narration, none waiting, no shape
## being made: that lets it go), the context, who's asked, at a place, and 1 to 8 not being typed.
func can_suggest() -> bool: return service != null and _entry.editable and not busy and _queue.is_empty() and (workshop == null or not workshop.working)
func suggest_context() -> Dictionary: return SuggestBar.context_of(self)
func suggest_backend() -> Node: return backend
func at_place() -> bool: return journey != null and journey.place_state == "arrived"
func keys_free() -> bool: return str(_entry.text) == "" and not _options.visible


## A suggestion picked: in the box, and sent after a moment unless it's changed (as what's heard is).
func take_suggestion(text: String) -> void:
	_heard = text
	_entry.text = text
	_entry.caret_column = text.length()
	_status.text = "Picked: \"%s\". Type to change it first." % text
	_send_at = _clock + heard_seconds


func _on_entry_changed(_text: String) -> void:
	if _send_at < INF:
		_send_at = INF
		_status.text = "Change it and press Enter."


func _input(event: InputEvent) -> void:
	var options_key: bool = (event is InputEventKey and event.keycode == KEY_ESCAPE) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START)
	if options_key and event.is_pressed() and not event.is_echo():
		show_options(not _options.visible)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_RIGHT_STICK and event.pressed:
		journey.recentre()
		return
	if voice() != "push" or _options.visible:
		return
	match _ptt.handle(event, Time.get_ticks_msec()):
		"start":
			start_listening()
		"send":
			stop_listening(true)
		"drop":
			stop_listening(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _ptt.reset() == "drop":
		stop_listening(false)


func show_options(on: bool) -> void:
	_options.visible = on
	if on:
		_voice_choice.grab_focus()
	elif _entry.editable:
		_entry.grab_focus()


## The options' voice choice, its note, and the hint at the top, as they are now.
func _show_voice() -> void:
	if _voice_choice == null:
		return
	_voice_choice.select(Settings.VOICE.find(voice()))
	var mode := voice()
	var state_note := ""
	match speech_state:
		"ready":
			state_note = "Listening with %s." % speech.describe()
		"starting", "":
			state_note = "Getting %s ready..." % speech.describe() if mode != "off" else ""
		"resting":
			state_note = "Whisper's made room on the graphics card for a shape: it's back after (hold Alt to bring it back now)."
		_:
			state_note = "Voice isn't working: %s." % speech_state
	_voice_note.text = ("Hold Alt (either one), or Y / Triangle on a controller, say what happens, and let go. What was heard shows in the box for a moment before it's sent: type to change it first.\n" if mode == "push" else "") + state_note
	var keys := "F1: the testing dashboard     Esc: options"
	if mode == "push":
		keys += "     Alt: hold to speak" if speech_state in ["ready", "starting", "resting"] else "     Voice isn't working (Esc)"
	_hint.text = keys


func _process(delta: float) -> void:
	_clock += delta
	journey.look_input = look_stick()
	if not story.is_empty() and Engine.get_process_frames() % 15 == 0:
		_show_story()
	if _clock >= _send_at:
		_send_at = INF
		if _entry.text == _heard:
			narrate(_heard)
	if busy and _stage != "":
		var doing: String = STAGES.get(_stage, _stage)
		if _stage_detail != "":
			doing += " (%s)" % _stage_detail
		var waiting := " %d more waiting." % _queue.size() if not _queue.is_empty() else ""
		_status.text = "%s... %d s.%s" % [doing, int(_clock - _stage_since), waiting]
	if busy or _hearing or speech_state == "starting" or recorder.is_listening() or not _queue.is_empty() or not _held.is_empty():
		_quiet_since = _clock  # not idle: no shape till it's been quiet a while (whisper woken for speaking, too)
	elif workshop != null and workshop.has_work() and _clock - _quiet_since >= QUIET_SECONDS:
		workshop.work()
	if _clock >= _go_on_at:
		_go_on_at = INF
		if journey.place_state == "arrived":
			_go_on()
	atmosphere.extra_fog = journey.fog_amount()
	if _clock > 3.0 and not _just_shot:
		_worst_frame = maxf(_worst_frame, delta)
	_just_shot = false
	if _shots_dir != "" and _clock >= _next_shot:
		_next_shot += _every
		var path := "%s/%03d.png" % [_shots_dir, _shot_count]
		_shot_count += 1
		get_viewport().get_texture().get_image().save_png(path)
		print("Saved %s (%s, %.0f m, %d fps, worst frame %.0f ms)" % [path, journey.place_state, journey.travelled, Engine.get_frames_per_second(), _worst_frame * 1000.0])
		_worst_frame = 0.0
		_just_shot = true
		if _clock >= _until:
			get_tree().quit()
	if not _said.is_empty() and not busy and _clock >= _wait_until and journey.place_state in ["", "arrived"]:
		var text: String = _said.pop_front()
		_entry.text = text
		var result := await narrate(text)
		if result.get("ok", false) and str(result["spec"].get("kind", "")) != "arrive":
			_wait_until = _clock + 10.0
		else:
			_wait_until = INF


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F1:
		if (event as InputEventKey).shift_pressed:
			_details.visible = not _details.visible
		else:
			toggle_dashboard()


## F1: the testing dashboard's window, shown or hidden (and remembered for next time).
func toggle_dashboard() -> void:
	_show_dashboard(not dashboard.visible)
	if settings != null:
		settings.set_value("dashboard", "open", dashboard.visible)
		Settings.save_to(settings)


func _start_dashboard() -> void:
	# Its own window, not drawn inside the game's.
	get_tree().root.gui_embed_subwindows = false
	dashboard = Dashboard.new()
	dashboard.trail = _trail
	dashboard.game = self
	dashboard.visible = false
	add_child(dashboard)
	dashboard.window_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.pressed and event.keycode == KEY_F1:
			toggle_dashboard())
	TestActions.connect_to(self)


func _show_dashboard(on: bool) -> void:
	if on and not dashboard.visible:
		if _playing and not _dashboard_placed:
			WindowPlaces.place_dashboard(dashboard, get_window(), settings)
			_dashboard_placed = true
		dashboard.show()
		dashboard.refresh()
		get_window().grab_focus()
	elif not on:
		if _playing:
			WindowPlaces.remember(get_window(), dashboard, settings)
		dashboard.hide()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -150
	bottom.offset_left = 40
	bottom.offset_right = -40
	bottom.offset_bottom = -24
	bottom.add_theme_constant_override("separation", 6)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.offset_top = -260
	layer.add_child(bottom)
	_story_label = OptionsPanel.label(15, Color(0.85, 0.88, 0.95, 0.85))
	bottom.add_child(_story_label)
	_twist = OptionsPanel.label(22, Color(1.0, 0.93, 0.8))
	bottom.add_child(_twist)
	_status = OptionsPanel.label(17, Color(0.92, 0.92, 0.9))
	bottom.add_child(_status)
	_entry = LineEdit.new()
	_entry.placeholder_text = "What happens next? (Enter)"
	_entry.add_theme_font_size_override("font_size", 20)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.05, 0.08, 0.55)
	box.set_corner_radius_all(6)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	_entry.add_theme_stylebox_override("normal", box)
	_entry.add_theme_stylebox_override("focus", box)
	_entry.text_submitted.connect(func(text): narrate(text))
	_entry.text_changed.connect(_on_entry_changed)
	bottom.add_child(_entry)
	# Shift+F1: the trail over the game (the dashboard, F1, shows all this and more).
	_details = Trail.panel()
	_details.text = "\n".join(PackedStringArray(_trail))
	layer.add_child(_details)
	_hint = OptionsPanel.label(13, Color(1, 1, 1, 0.55))
	_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hint.text = "F1: the testing dashboard     Esc: options"
	_hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_hint.position = Vector2(16, 12)
	layer.add_child(_hint)
	var options := OptionsPanel.build(layer, set_voice)
	_options = options["panel"]
	_voice_choice = options["choice"]
	_voice_note = options["note"]
	# What could happen next, always there while it's being tried out: 1 to 4, or the d-pad.
	suggest_bar = SuggestBar.new()
	suggest_bar.game = self
	suggest_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	suggest_bar.custom_minimum_size = Vector2(640, 0)
	suggest_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	suggest_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	suggest_bar.offset_right = -40
	suggest_bar.offset_bottom = -270
	suggest_bar.picked.connect(take_suggestion)
	layer.add_child(suggest_bar)


func _show_details(result: Dictionary) -> void:
	var spec: Dictionary = result["spec"]
	RunLog.write("game_narration", {"ok": result["ok"], "kind": spec.get("kind", ""), "state": state})


## A line written to the run log: into the F1 trail, in plain words.
func _on_logged(line: Dictionary) -> void:
	_trail.append_array(Trail.lines(line))
	if _trail.size() > TRAIL_LINES:
		_trail = _trail.slice(_trail.size() - TRAIL_LINES)
	if dashboard != null:
		dashboard.trail = _trail
		dashboard.add(line)
	if _details != null:
		_details.text = "\n".join(PackedStringArray(_trail))


func _exit_tree() -> void:
	RunLog.watchers.erase(_on_logged)
	if _playing and settings != null:
		WindowPlaces.remember(get_window(), dashboard, settings)
		Settings.save_to(settings)
	if workshop != null:
		workshop.stop()
	if models != null:
		models.let_go_all()
