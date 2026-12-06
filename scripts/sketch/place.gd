extends "res://scripts/sketch/sketch.gd"
# gdlint: disable=max-line-length
## A place built by the layout (M4) from a fixture's spec, or from narration told to the live
## model, seen by the traveller's slowly turning camera. In a window: N shows the next fixture,
## S tries a new seed, T and W change the time of day and the weather.
##
## After  --  (as well as sketch.gd's):
##   --fixture=<name>    which fixture (data/canned/<name>.json; arrivals only), default the first
##   --seed=<n>          the world's seed (default 1)
##   --narrate=<text>    tell the live model (Ollama) this instead, and build what it says (the
##                       storyteller designing what the kit hasn't got, as in the game)

const Catalogue = preload("res://scripts/spec/catalogue.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const PlaceBuilder = preload("res://scripts/build/place_builder.gd")
const CameraRig = preload("res://scripts/look/camera_rig.gd")
const StandInDesigns = preload("res://scripts/make/stand_in_designs.gd")

const START_STATE := {"time_of_day": "dusk", "weather": "clear", "travel_mode": "road"}

var catalogue := {}
var fixtures: Array = []
var index := 0
var world_seed := 1
var plan := {}
var rig: CameraRig
var _holder: Node3D
var _label := ""
var _busy := false


func build() -> void:
	catalogue = Catalogue.load_from()
	fixtures = FakeBackend.load_fixtures(FakeBackend.FOLDER).filter(func(f): return f["spec"].get("kind", "") == "arrive")
	var narrate := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fixture="):
			var wanted := arg.trim_prefix("--fixture=")
			for i in fixtures.size():
				if str(fixtures[i].get("file", "")).get_file().get_basename() == wanted:
					index = i
		elif arg.begins_with("--seed="):
			world_seed = int(arg.trim_prefix("--seed="))
		elif arg.begins_with("--narrate="):
			narrate = arg.trim_prefix("--narrate=")
	_holder = Node3D.new()
	add_child(_holder)
	rig = CameraRig.new()
	rig.fov = 60
	add_child(rig)
	if shot_path != "" or looks_dir != "":
		rig.set_process(false)
	if narrate != "":
		_narrate(narrate)
	else:
		_show_fixture()


func ready_to_shoot() -> bool:
	return not _busy


func scene_name() -> String:
	return "place_" + _label.validate_filename().replace(" ", "_")


func _show_fixture() -> void:
	if fixtures.is_empty():
		return
	var fixture: Dictionary = fixtures[index]
	_label = str(fixture.get("file", "fixture")).get_file().get_basename()
	_show(fixture["spec"]["place"])


func _show(place: Dictionary) -> void:
	for child in _holder.get_children():
		child.queue_free()
	var made := PlaceBuilder.lay_out_and_build(place, catalogue, world_seed)
	plan = made["plan"]
	_holder.add_child(made["node"])
	var camera: Dictionary = plan["camera"]
	rig.aim(Vector3(camera["at"][0], camera["at"][1], camera["at"][2]), Vector3(camera["look"][0], camera["look"][1], camera["look"][2]), camera["sweep"])
	for problem in plan["problems"]:
		print("Layout: ", problem)
	if _hint != null:
		_hint.text = _hint_text()


func _narrate(text: String) -> void:
	_busy = true
	_label = "live_" + text.substr(0, 24)
	var backend := OllamaBackend.new()
	add_child(backend)
	var service := NarrationService.new(backend)
	await backend.warm_up()
	var result: Dictionary = await service.narrate(text, START_STATE)
	var spec: Dictionary = result.get("spec", {})
	print("Spec: ", JSON.stringify(spec, "", false))
	var designed := await StandInDesigns.make(backend, null, result.get("substitutions", []), text, func(what, words): print(what, ": ", words))
	print("Designed: %d" % designed)
	if spec.get("kind", "") == "arrive":
		var after := NarrationService.state_after(START_STATE, spec)
		atmosphere.set_state(after["time_of_day"], after["weather"], 0.0)
		_show(spec["place"])
	else:
		print("Not an arrival: nothing to build.")
	_busy = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and not _busy:
		if event.keycode == KEY_N and not fixtures.is_empty():
			index = (index + 1) % fixtures.size()
			_show_fixture()
			return
		if event.keycode == KEY_S:
			world_seed += 1
			_show(fixtures[index]["spec"]["place"])
			return
	super(event)


func _hint_text() -> String:
	return "%s, seed %d    N: next place    S: new seed    %s" % [_label, world_seed, super()]
