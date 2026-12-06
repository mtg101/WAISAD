extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The testing dashboard: the session built from the run log (each narration's chain and its
## stages, timed; shapes and their tries; samples; the headline numbers), and in the game on the
## fake AI: every narration's there with what was said, meant and made, F1 shows and hides it,
## and its charts have something to draw.

const Session = preload("res://scripts/dash/session.gd")
const Dashboard = preload("res://scripts/dash/dashboard.gd")
const Game = preload("res://scripts/game/game.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Settings = preload("res://scripts/game/settings.gd")


## A spoken arrival, asked twice, then built and arrived at; then a shape made in two tries.
func _events() -> Array:
	var spec := {"meant": "We arrive at a hamlet with a ruined tower.", "kind": "arrive", "place": {"type": "hamlet", "features": [{"id": "ruined_tower", "asset": "building_hut"}]}}
	return [
		{"event": "heard", "at_ms": 1000, "ok": true, "text": "We arrive at a hamlet with a ruined tower", "ms": 300, "seconds": 2.5},
		{"event": "sent", "at_ms": 1100, "said": "We arrive at a hamlet with a ruined tower", "state": {"time_of_day": "dusk", "weather": "clear", "travel_mode": "road"}},
		{"event": "ask", "at_ms": 1200, "attempt": 1, "why": ""},
		{"event": "reply", "at_ms": 2400, "attempt": 1, "ms": 1200, "ok": true, "problems": ["the tower's missing"], "repairs": []},
		{"event": "ask", "at_ms": 2500, "attempt": 2, "why": "it left out the tower"},
		{"event": "reply", "at_ms": 3300, "attempt": 2, "ms": 800, "ok": true, "problems": [], "repairs": ["took out a fog bank"]},
		{"event": "meaning", "at_ms": 3350, "word": "tower", "asset": "building_chapel", "closeness": 0.45, "next": "well", "sure": false},
		{"event": "stand_in", "at_ms": 3390, "id": "ruined_tower", "asset": "building_hut"},
		{"event": "narration", "at_ms": 3400, "spec": spec, "source": "llm", "ok": true, "ms": 2000, "raw": "{...}",
			"substitutions": [{"asked": "ruined tower", "used": "building_hut", "how": "detected", "stand_in": true}], "missing": [], "schema_problems": [], "rule_problems": [], "coverage_problems": []},
		{"event": "shape_wanted", "at_ms": 3410, "word": "ruined tower", "instead_of": "building_hut"},
		{"event": "story", "at_ms": 3500, "said": "We arrive at a hamlet with a ruined tower", "made": "arriving at a hamlet", "kind": "arrive"},
		{"event": "place_laid_out", "at_ms": 3700, "type": "hamlet", "things": 12, "ms": 200},
		{"event": "place_built", "at_ms": 4500, "type": "hamlet", "ms": 1000},
		{"event": "reveal", "at_ms": 20000, "type": "hamlet", "things": 12},
		{"event": "arrived", "at_ms": 24000, "type": "hamlet"},
		{"event": "shaping", "at_ms": 40000, "word": "ruined tower", "asked": "Create a low poly 3D model of a ruined tower.", "maker": "LLaMA-Mesh Q4_K_M"},
		{"event": "shape_try", "at_ms": 70000, "word": "ruined tower", "try": 1, "ms": 30000, "faces": 12, "problems": ["too few faces (12)"], "reply": "v 0 0 0"},
		{"event": "shape_try", "at_ms": 95000, "word": "ruined tower", "try": 2, "ms": 25000, "faces": 300, "problems": [], "reply": "v 0 0 0"},
		{"event": "shape_made", "at_ms": 95010, "word": "ruined tower", "tries": 2, "faces": 300},
	]


func test_a_narrations_chain_and_stages_from_the_log() -> void:
	var session := Session.new()
	for e in _events():
		session.add(e)
	assert_int(session.narrations.size()).is_equal(1)
	var n: Dictionary = session.narrations[0]
	assert_str(n["heard"]["text"]).is_equal("We arrive at a hamlet with a ruined tower")
	assert_int(n["attempts"].size()).is_equal(2)
	assert_str(n["attempts"][1]["why"]).is_equal("it left out the tower")
	assert_str(n["meant"]).is_equal("We arrive at a hamlet with a ruined tower.")
	assert_int(n["meanings"].size()).is_equal(1)
	assert_int(n["stand_ins"].size()).is_equal(1)
	assert_int(n["things"]).is_equal(12)
	# Heard from 700 (1000 less whisper's 300) to the story at 3500; arrived at 24000.
	assert_int(Session.thinking_ms(n)).is_equal(2800)
	assert_int(Session.arriving_ms(n)).is_equal(23300)
	var stages := Session.stages(n)
	assert_array(stages.map(func(s): return s["stage"])).is_equal(["hearing", "waiting", "asking", "checking", "asking", "checking", "building", "riding to it", "revealing"])
	assert_int(stages[0]["ms"]).is_equal(400)  # 700 to 1100
	assert_int(stages[2]["ms"]).is_equal(1200)  # the first ask
	assert_int(stages.reduce(func(sum, s): return sum + int(s["ms"]), 0)).is_equal(23300)


func test_shapes_their_tries_and_the_headline_numbers() -> void:
	var session := Session.new()
	for e in _events():
		session.add(e)
	assert_int(session.shapes.size()).is_equal(1)
	var shape: Dictionary = session.shapes[0]
	assert_str(shape["asked"]).is_equal("Create a low poly 3D model of a ruined tower.")
	assert_str(shape["status"]).is_equal("made")
	assert_bool(shape["tries"][0]["passed"]).is_false()
	assert_bool(shape["tries"][1]["passed"]).is_true()
	session.sample_card(9000, 12288, {"models": 5300, "whisper": 1200, "drawing": 600}, 1000)
	assert_int(session.card[-1]["ours_mb"]).is_equal(7100)
	session.sample_frames(60.0, 20.0, 1000)
	var t := session.totals()
	assert_int(t["narrations"]).is_equal(1)
	assert_int(t["retried"]).is_equal(1)
	assert_int(t["model"]["median"]).is_equal(1200)
	assert_int(t["model"]["worst"]).is_equal(1200)
	assert_int(t["shapes_made"]).is_equal(1)
	assert_int(t["shape_tries_passed"]).is_equal(1)
	# The chain, in words: what was said, heard, asked again and why, meant, made and sent on.
	var words := Dashboard.Chain.describe(session.narrations[0], session.shapes)
	for part in ["We arrive at a hamlet with a ruined tower", "Heard", "it left out the tower", "It meant", "ruined_tower (building_hut)", "tower → building_chapel", "Create a low poly 3D model of a ruined tower.", "took out a fog bank"]:
		assert_str(words).contains(part)


func test_in_the_game_every_narration_is_there_and_f1_shows_it() -> void:
	RunLog.folder = ProjectSettings.globalize_path("user://test_game_log")
	RunLog.new_file()
	Game.start_fake = true
	Game.world_path = ""
	Settings.path = ""
	var game: Node3D = auto_free(load("res://scenes/game.tscn").instantiate())
	add_child(game)
	while game.service == null or not game._entry.editable:
		await get_tree().process_frame
	game.journey.threaded = false
	assert_bool(game.dashboard.visible).is_false()  # not in tests
	await game.narrate("As night approached the carriage pulled into an inn, just as the rain started to fall.")
	var dash: Dashboard = game.dashboard
	assert_int(dash.session.narrations.size()).is_equal(1)
	var n: Dictionary = dash.session.narrations[0]
	assert_str(n["kind"]).is_equal("arrive")
	assert_int(Session.thinking_ms(n)).is_greater_equal(0)
	game.toggle_dashboard()
	assert_bool(dash.visible).is_true()
	dash.refresh()
	assert_str(dash._chain.text).contains("carriage pulled into an inn").contains("It made")
	assert_int(dash._understanding.bars.size()).is_equal(1)
	# Now: what everything's doing, live, on one page with the rest.
	var now: String = dash._now.text
	for part in ["Voice (whisper)", "Storyteller", "Embedder", "Shape-maker", "Journey", "Graphics card", "Speed"]:
		assert_str(now).contains(part)
	game.recorder.start()
	await get_tree().process_frame
	dash.refresh()
	assert_str(dash._now.text).contains("LISTENING")
	game.recorder.stop()
	# The chain, plain, for the clipboard.
	assert_str(dash.picked_chain()).contains("carriage pulled into an inn").contains("Stages:").not_contains("[b]")
	game.toggle_dashboard()
	assert_bool(dash.visible).is_false()
	# The testing buttons: say something from the dashboard; ride faster.
	dash.controls.narrate.emit("We rode on past a shrine.")
	for i in 120:
		await get_tree().process_frame
		if dash.session.narrations.size() == 2 and int(dash.session.narrations[1]["done_thinking_at"]) >= 0:
			break
	assert_int(dash.session.narrations.size()).is_equal(2)
	dash.controls.speed.emit(4.0)
	assert_float(Engine.time_scale).is_equal(4.0)
	assert_str(dash.controls.said.text).contains("4×")
	dash.controls.speed.emit(1.0)
	dash.controls.shape_now.emit()
	assert_str(dash.controls.said.text).is_not_empty()
	Game.start_fake = false
	Game.world_path = "user://world.json"
	Settings.path = "user://settings.cfg"
	RunLog.folder = ""
	RunLog.new_file()
