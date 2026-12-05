extends Node3D
# gdlint: disable=max-line-length
## The game, first version (M5): you're riding along a road, seen from the carriage. Type what
## happens next and press Enter. A journey ("we take the road over the hill, past a shrine") is
## built ahead as you go; an arrival ("at dusk we came to an inn by the river") is built out of
## sight and revealed round a bend or over a hill. The time of day and weather follow the words.
## When you've arrived, the place's twist shows at the foot of the screen. F1 shows what the AI
## made of the last narration.
##
## Everywhere you arrive is canon (M6): saved, with the road narrated on the way, in the world file,
## and the world carries on from it next time. Narrate going back ("we went back to the inn by the
## river") and the road goes back the way you came, to the same place, laid out the same.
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
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const KitLoader = preload("res://scripts/journey/kit_loader.gd")
const WorldStore = preload("res://scripts/world/world_store.gd")
const Recall = preload("res://scripts/world/recall.gd")
const FallbackSpec = preload("res://scripts/narration/fallback_spec.gd")

const START_STATE := {"time_of_day": "dusk", "weather": "clear", "travel_mode": "road"}
const CHANGE_SECONDS := 5.0
## What's said while the next place is on its way, and on a journey, by the way of travelling.
const GOING_ON := {"road": "The road goes on a little further...", "river": "The river winds on a little further...", "rail": "The train runs on a little further...", "sea": "The boat sails on a little further..."}
const ON_THE := {"road": "On the road", "river": "On the river", "rail": "On the train", "sea": "At sea"}

## Tests: start on the fake AI, and skip the warm-up wait.
static var start_fake := false
## Where the world's saved ("": nowhere). Tests point it somewhere of their own.
static var world_path := "user://world.json"

var state := START_STATE.duplicate()
var journey: Journey
var atmosphere: Atmosphere
var service: NarrationService
var backend: Node
var busy := false
var last_result := {}
## Canon: the places made, and the road between them.
var store: WorldStore
## The place the traveller's at ("" on the road), and the one they're going back to ("" if none).
var here := ""
var going_back := ""

var _arriving := {}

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
var _shot_count := 0
var _wait_until := 3.0
var _worst_frame := 0.0
var _just_shot := false


func _ready() -> void:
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
	if (not _said.is_empty() or _shots_dir != "") and not chosen_world:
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
	if fake:
		backend = FakeBackend.new()
	else:
		backend = OllamaBackend.new()
	add_child(backend)
	service = NarrationService.new(backend)
	journey.catalogue = service.catalogue
	_status.text = "On the road at %s. Getting the storyteller ready..." % state["time_of_day"]
	_entry.editable = false
	var warm: Dictionary = await backend.warm_up()
	if not warm["ok"] and not fake:
		backend.queue_free()
		backend = FakeBackend.new()
		add_child(backend)
		service = NarrationService.new(backend)
		_status.text = "Ollama isn't answering (%s), so the canned AI is telling it. Say what happens next." % warm["error"]
	else:
		_status.text = _opening()
	_entry.editable = true
	_entry.grab_focus()


## What's said when the game's ready: a new world, or carrying on from the last place.
func _opening() -> String:
	var last := store.last_place()
	if last.is_empty():
		return "On the road at %s. Say what happens next: where the road goes, or where you arrive." % state["time_of_day"]
	return "On the road again, from %s, at %s. Say what happens next, or go back somewhere you've been." % [WorldStore.name_of(last), state["time_of_day"]]


## Narrates text: the world's time and weather follow, and the journey goes on, arrives, or goes
## back somewhere it's been.
func narrate(text: String) -> Dictionary:
	if busy or text.strip_edges() == "":
		return {}
	busy = true
	_entry.editable = false
	_status.text = "..."
	var result: Dictionary = await service.narrate(text, state)
	last_result = result
	busy = false
	_entry.editable = true
	_entry.text = ""
	_show_details(result)
	if not result["ok"]:
		_status.text = "The storyteller didn't catch that: try saying it another way."
		return result
	var spec: Dictionary = result["spec"]
	state = NarrationService.state_after(state, spec)
	atmosphere.set_state(state["time_of_day"], state["weather"], CHANGE_SECONDS)
	journey.weather = state["weather"]
	store.set_state(state)
	var narrated: Array = []
	var mode := ""
	if spec.get("travel", null) is Dictionary:
		mode = str(spec["travel"].get("mode", ""))
		narrated = spec["travel"].get("segments", []).map(func(each): return _with_mode(each, mode))
	var back := {}
	if journey.place_state in ["", "arrived"]:
		busy = true
		back = await Recall.find(text, store, backend, service.catalogue, here)
		busy = false
	if not back.is_empty():
		_go_back(back, narrated)
		result["back_to"] = back["place"]["id"]
	elif str(spec.get("kind", "")) == "arrive":
		if journey.arrive(spec["place"], store.next_seed(), FallbackSpec.mode_named(text)):
			_arriving = {"spec": spec, "narration": text}
			here = ""
			going_back = ""
			_twist.text = ""
			_status.text = GOING_ON.get(journey.mode_ahead() if FallbackSpec.mode_named(text) == "" else FallbackSpec.mode_named(text), GOING_ON["road"])
		else:
			_status.text = "You haven't reached the last place yet."
	else:
		journey.travel(narrated)
		store.add_road(narrated)
		here = ""
		_twist.text = ""
		_status.text = "%s: %s." % [ON_THE.get(mode, ON_THE["road"]), ", ".join(PackedStringArray(spec.get("narration_echo", [])))]
	return result


## A segment with its way of travelling (the spec gives one for the whole journey).
static func _with_mode(segment: Dictionary, mode: String) -> Dictionary:
	var each := segment.duplicate()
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
	_details.text += "\n[b]Going back to:[/b] %s (%s; of %d it could be, nearest in meaning %.2f), by %d stretches of road narrated before" % [made["id"], made["type"], back["candidates"], back["score"], route.size()]
	RunLog.write("going_back", {"place": made["id"], "type": made["type"], "score": back["score"], "candidates": back["candidates"], "route": route})


func _on_arrived(plan: Dictionary) -> void:
	_wait_until = _clock + 4.0
	if going_back != "":
		here = going_back
		going_back = ""
		store.visit(here)
		_status.text = "You're back at %s. Say where you go next." % WorldStore.name_of(store.place(here))
		return
	_status.text = "You've arrived: %s. Say where you go next." % str(plan["type"]).replace("_", " ")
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


func _process(delta: float) -> void:
	_clock += delta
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
		_details.visible = not _details.visible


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
	layer.add_child(bottom)
	_twist = _label(22, Color(1.0, 0.93, 0.8))
	bottom.add_child(_twist)
	_status = _label(17, Color(0.92, 0.92, 0.9))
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
	bottom.add_child(_entry)
	_details = RichTextLabel.new()
	_details.bbcode_enabled = true
	_details.visible = false
	_details.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_details.offset_left = -520
	_details.offset_right = -16
	_details.offset_top = 16
	_details.offset_bottom = 520
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.05, 0.05, 0.08, 0.7)
	panel.content_margin_left = 12
	panel.content_margin_top = 10
	_details.add_theme_stylebox_override("normal", panel)
	_details.text = "Nothing narrated yet."
	layer.add_child(_details)
	var hint := _label(13, Color(1, 1, 1, 0.55))
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	hint.text = "F1: what the AI made of it"
	hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	hint.position = Vector2(16, 12)
	layer.add_child(hint)


func _label(size: int, colour: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label


func _show_details(result: Dictionary) -> void:
	var out := []
	out.append("%s in %.1f s, from %s" % ["Spec" if result["ok"] else "No spec", int(result["ms"]) / 1000.0, result["backend"]])
	var spec: Dictionary = result["spec"]
	if not spec.is_empty():
		out.append("[b]%s[/b], %s, %s" % [spec.get("kind", "?"), state["time_of_day"], state["weather"]])
		if spec.get("place", null) is Dictionary:
			out.append("[b]Place:[/b] " + str(spec["place"].get("type", "?")))
			for feature in spec["place"].get("features", []):
				out.append("  %s = %s%s" % [feature.get("id", "?"), feature.get("asset", "?"), "  (implied)" if feature.get("implied", false) else ""])
		if spec.get("travel", null) is Dictionary:
			for segment in spec["travel"].get("segments", []):
				out.append("  %s through %s, passing %s" % [segment.get("feature", "?"), ", ".join(PackedStringArray(segment.get("scenery", []))), ", ".join(PackedStringArray(segment.get("passing", [])))])
		if str(spec.get("twist", "")) != "":
			out.append("[b]Twist:[/b] " + str(spec["twist"]))
		for sub in result["substitutions"]:
			out.append("[b]Instead:[/b] asked for %s, used %s" % [sub["asked"], sub["used"]])
	for problem in result["schema_problems"] + result["rule_problems"] + result["coverage_problems"]:
		out.append("[color=#ec7]%s[/color]" % str(problem))
	_details.text = "\n".join(PackedStringArray(out))
	RunLog.write("game_narration", {"ok": result["ok"], "kind": spec.get("kind", ""), "state": state})
