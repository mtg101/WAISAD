extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Going to parts of a place (M10): at a place the storyteller's offered a visit, and told the
## place's things; a new thing is laid out among what's there, which doesn't move, out of the
## traveller's sight, and laid out the same when the place is laid out again; a walk goes round
## what's in the way and stops at the end; the fake AI visits what's named, or something new. In
## the game, on the fake AI: arrive at a hamlet, walk to its chapel, ask for a forge it hasn't got
## (added, kept in the world, rising as you come to it), then ride on (walking back first).

const SpecSchema = preload("res://scripts/spec/spec_schema.gd")
const Prompts = preload("res://scripts/narration/prompts.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const Layout = preload("res://scripts/layout/layout.gd")
const LayoutTest = preload("res://tests/unit/test_layout.gd")
const Stroll = preload("res://scripts/journey/stroll.gd")
const FakeVisit = preload("res://scripts/llm/fake_visit.gd")
const Game = preload("res://scripts/game/game.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")

const HAMLET := "res://data/canned/hamlet_green.json"
const PLACE := {"type": "hamlet", "things": [{"id": "chapel", "asset": "building_chapel"}, {"id": "well", "asset": "well"}]}


func test_at_a_place_a_visit_is_offered_and_its_things_told() -> void:
	var catalogue := Catalogue.load_from()
	assert_int(SpecSchema.build(catalogue)["anyOf"].size()).is_equal(2)
	var here := SpecSchema.build(catalogue, true)
	assert_int(here["anyOf"].size()).is_equal(3)
	assert_array(SpecSchema.branch(here, "visit")["required"]).contains(["to"])
	var message := Prompts.user_message("Go over to the chapel.", {"time_of_day": "day", "weather": "clear", "place": PLACE})
	assert_str(message).contains("at a hamlet").contains("chapel: building_chapel").contains("well: well")
	assert_str(Prompts.user_message("x", {"time_of_day": "day"})).not_contains("Its things")


func test_a_new_thing_goes_out_of_sight_and_nothing_else_moves() -> void:
	var catalogue := Catalogue.load_from()
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HAMLET))["spec"]
	var plan := Layout.plan(spec["place"], catalogue, 7, LayoutTest.footprint)
	var first_at := {}
	for p in plan["placements"]:
		first_at[p["id"]] = p["at"]
	var camera := Vector2(plan["camera"]["at"][0], plan["camera"]["at"][2])
	var looking := Vector2(plan["camera"]["look"][0], plan["camera"]["look"][2]) - camera
	var added := Layout.add_to(plan, {"id": "forge", "asset": "building_hut", "implied": false, "relations": []}, catalogue, camera, looking, LayoutTest.footprint)
	assert_bool(added["ok"]).override_failure_message(str(added["problems"])).is_true()
	var at: Array = added["placement"]["at"]
	for p in plan["placements"]:
		if p["id"] != "forge":
			assert_array(p["at"]).is_equal(first_at[p["id"]])
	for id in added["removed"]:
		assert_bool(str(id).begins_with("scatter") or not spec["place"]["features"].any(func(f): return f["id"] == id)).is_true()
	# Out of sight: behind the traveller, or with a building in the way.
	var to := Vector2(at[0], at[2]) - camera
	var behind := looking.normalized().dot(to.normalized()) < 0.3
	var hidden := false
	for p in plan["placements"]:
		if str(p["asset"]).begins_with("building_") and p["id"] != "forge":
			var c := Vector2(p["at"][0], p["at"][2])
			hidden = hidden or c.distance_to(Geometry2D.get_closest_point_to_segment(c, camera, Vector2(at[0], at[2]))) < 3.5
	assert_bool(behind or hidden).override_failure_message("the forge at %s can be seen" % str(at)).is_true()
	# Laid out again with it pinned, it's in the same spot, and the place's own things haven't moved.
	var pinned: Dictionary = spec["place"].duplicate(true)
	pinned["features"].append({"id": "forge", "asset": "building_hut", "implied": false, "relations": [], "pin": {"at": at, "turn": added["placement"]["turn"]}})
	var again := Layout.plan(pinned, catalogue, 7, LayoutTest.footprint)
	for p in again["placements"]:
		if p["id"] == "forge":
			assert_array(p["at"]).is_equal(at)
		elif p["from"] == "feature":
			assert_array(p["at"]).is_equal(first_at[p["id"]])


func test_a_walk_goes_round_what_is_in_the_way() -> void:
	var flat := func(_p: Vector2) -> float: return 0.0
	var points := Stroll.route(Vector3(0, 2.4, 0), Vector3(30, 0, 0), [{"c": Vector2(15, 0.5), "r": 3.0}], flat)
	for p in points:
		assert_float(Vector2(p.x, p.z).distance_to(Vector2(15, 0.5))).is_greater(3.0)
	assert_float(points[0].y).is_equal_approx(2.4, 0.01)
	assert_float(points[-1].y).is_equal_approx(Stroll.EYE, 0.01)
	var stroll := Stroll.new()
	stroll.go(points, Vector3(32, 1, 0), true, "chapel")
	for i in 400:
		if stroll.step(0.1):
			break
	assert_str(stroll.state).is_equal("there")
	assert_float(stroll.eye().distance_to(points[-1])).is_less(0.1)


func test_the_fake_visits_what_is_named_or_something_new() -> void:
	var asked := func(said: String) -> Dictionary:
		return JSON.parse_string(FakeVisit.reply(Prompts.messages(said, {"time_of_day": "dusk", "weather": "rain", "place": PLACE}, {"assets": [], "place_types": []})))
	var chapel: Dictionary = asked.call("Let's go to the chapel.")
	assert_str(chapel["kind"]).is_equal("visit")
	assert_dict(chapel["to"]).contains_key_value("id", "chapel").contains_key_value("new", false)
	assert_str(chapel["time_of_day"]["to"]).is_equal("dusk")
	var forge: Dictionary = asked.call("We visit the forge")
	assert_dict(forge["to"]).contains_key_value("id", "forge").contains_key_value("new", true).contains_key_value("asset", "building_hut")
	assert_str(forge["substitutions"][0]["asked"]).is_equal("forge")
	assert_str(FakeVisit.reply(Prompts.messages("We rode on.", {"place": PLACE}, {"assets": [], "place_types": []}))).is_equal("")


func test_whether_a_visit_is_new_is_mended_from_the_place() -> void:
	var repairs := []
	var there := {"kind": "visit", "to": {"id": "chapel", "new": true, "asset": "building_chapel"}}
	NarrationService.mend_visit(there, PLACE, repairs)
	assert_bool(there["to"]["new"]).is_false()
	var other_words := {"kind": "visit", "to": {"id": "church", "new": true, "asset": "building_chapel"}}
	NarrationService.mend_visit(other_words, PLACE, repairs)
	assert_bool(other_words["to"]["new"]).is_false()
	var not_there := {"kind": "visit", "to": {"id": "forge", "new": false, "asset": "building_hut"}}
	NarrationService.mend_visit(not_there, PLACE, repairs)
	assert_bool(not_there["to"]["new"]).is_true()
	assert_int(repairs.size()).is_equal(3)
	NarrationService.mend_visit(there, PLACE, repairs)
	assert_int(repairs.size()).is_equal(3)


func test_travel_that_does_not_leave_the_place_is_asked_again() -> void:
	var travel := {"kind": "travel"}
	assert_str(NarrationService.staying("We leave the hamlet behind.", travel, PLACE)).is_empty()
	assert_str(NarrationService.staying("We climb up to the windmill on the ridge.", travel, PLACE)).contains("visit")
	assert_str(NarrationService.staying("We ride on out of the hamlet.", travel, PLACE)).is_empty()
	assert_str(NarrationService.staying("We ride past the young woman, who steps aside, allowing us to continue down the main road.", travel, PLACE)).is_empty()
	assert_str(NarrationService.staying("We climb up to the windmill on the ridge.", travel, {})).is_empty()
	assert_str(NarrationService.staying("We climb up to the windmill on the ridge.", {"kind": "visit"}, PLACE)).is_empty()
	# Arriving where they are (autoplay: a sign at the end of a clearing's path, and one lit up where they stood).
	var arrive := {"kind": "arrive"}
	assert_str(NarrationService.staying("We walk along the path until we come to a small wooden sign.", arrive, PLACE)).contains("visit").contains("not \"arrive\"")
	assert_str(NarrationService.staying("The light grows brighter, showing a wooden sign.", arrive, PLACE)).contains("visit")
	assert_str(NarrationService.staying("At last we came to a town on the coast.", arrive, PLACE)).is_empty()
	assert_str(NarrationService.staying("We leave the hamlet and come to a little sign.", arrive, PLACE)).is_empty()
	assert_str(NarrationService.staying("We come to a small wooden sign.", arrive, {})).is_empty()
	# Going to another whole place leaves this one (overnight autoplay), but not to a part of it.
	assert_str(NarrationService.staying("We stopped in front of the monastery gate, its doors carved.", arrive, PLACE)).is_empty()
	assert_str(NarrationService.staying("We guide the carriage through the Wenford town gates.", travel, PLACE)).is_empty()
	assert_str(NarrationService.staying("We tie our horses outside the tavern and step inside.", travel, PLACE)).is_empty()
	assert_str(NarrationService.staying("We walk past the chapel to the well.", travel, PLACE)).contains("visit")
	assert_str(NarrationService.staying("We wander between the hamlet's cottages.", travel, PLACE)).contains("visit")
	# The second night: setting off by boat, by the compass, or back to the road.
	assert_str(NarrationService.staying("We cast off from the pier and begin to row out into the calm harbour.", travel, PLACE)).is_empty()
	assert_str(NarrationService.staying("We help her into the boat and drift downstream.", travel, PLACE)).is_empty()
	assert_str(NarrationService.staying("We climb back into the carriage and continue east towards Wenford.", travel, PLACE)).is_empty()
	assert_str(NarrationService.staying("We turn the cart around and head back to the main road.", travel, PLACE)).is_empty()
	assert_str(NarrationService.staying("We exited through the main gate.", travel, PLACE)).is_empty()
	assert_str(NarrationService.staying("With a gentle nudge, the horses began to move.", travel, PLACE)).is_empty()
	assert_str(NarrationService.staying("We look downstream from the bridge.", travel, PLACE)).contains("visit")
	assert_str(NarrationService.staying("We walk to the east side of the green.", travel, PLACE)).contains("visit")
	# Into, over or along the land beyond leaves (the third night's very short turns); down to the river doesn't.
	for said in ["into the forest", "Over the hills.", "up the brook", "towards the moor", "on to the coast", "through the woods, quickly"]:
		assert_str(NarrationService.staying(said, travel, PLACE)).override_failure_message(said).is_empty()
	for said in ["down to the river", "We walk to the river.", "into the trees"]:
		assert_str(NarrationService.staying(said, travel, PLACE)).override_failure_message(said).contains("visit")
	assert_str(NarrationService.elsewhere("We ride up to the old fortress.", PLACE)).is_equal("fortress")
	assert_str(NarrationService.elsewhere("We sit by the inn's fire.", {"type": "inn"})).is_empty()
	assert_str(NarrationService.elsewhere("The tavern is warm.", {"type": "inn"})).is_empty()
	# Not the place the arrival named, built as another type.
	assert_str(NarrationService.elsewhere("We walk towards the monastery's inner hall.", {"type": "hamlet", "called": "at the monastery gate"})).is_empty()



## At a place, a journey that stops at something there is told only to be a visit, not also to
## arrive (autoplay: the two asked at once, and the retry couldn't do both).
func test_a_stop_at_a_place_is_told_to_be_a_visit_not_an_arrival_too() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	var said := "We walk along the path until we come to a small wooden sign."
	var travel := JSON.stringify({"meant": said, "ends": "by a small wooden sign", "kind": "travel", "time_of_day": {"from": "day", "to": "day"},
		"weather": {"from": "clear", "to": "clear"}, "narration_echo": ["walk along the path", "small wooden sign"],
		"travel": {"mode": "road", "segments": [{"feature": "straight", "side": "either", "scenery": ["woods"], "passing": ["signpost"]}]}, "substitutions": []})
	FakeBackend.scripted = [travel, travel]
	var result: Dictionary = await NarrationService.new(backend).narrate(said, {"time_of_day": "day", "weather": "clear", "travel_mode": "road", "place": PLACE})
	FakeBackend.scripted = []
	var told := " ".join(PackedStringArray(result["rule_problems"]))
	assert_str(told).contains("visit")
	assert_str(told).not_contains("the narration stops at a place")


func test_in_the_game_walk_to_the_chapel_ask_for_a_forge_and_ride_on() -> void:
	RunLog.folder = ProjectSettings.globalize_path("user://test_game_log")
	RunLog.new_file()
	Game.start_fake = true
	Game.world_path = "user://test_visits_world.json"
	var game: Node3D = auto_free(load("res://scenes/game.tscn").instantiate())
	add_child(game)
	while game.service == null or not game._entry.editable:
		await get_tree().process_frame
	game.journey.threaded = false
	await game.narrate(JSON.parse_string(FileAccess.get_file_as_string(HAMLET))["narration"])
	await _ride(game, func(): return game.journey.place_state == "arrived")
	assert_str(game.journey.place_state).is_equal("arrived")
	var things: Array = game.journey.on_foot.things_here().map(func(t): return t["id"])
	assert_array(things).contains(["chapel", "well"])
	# At the place, four more suggestions: its things, and something it might have; 5 picks the first.
	var bar: Node = game.suggest_bar
	for i in 240:
		await get_tree().process_frame
		if bar.doing == "ready" and not bar.option(7).is_empty():
			break
	assert_str(bar.option(7)["text"]).contains("forge")
	assert_bool(bar._lines[4].visible).is_true()
	var fifth: String = bar.option(4)["text"]
	var key := InputEventKey.new()
	key.keycode = KEY_5
	key.pressed = true
	bar._input(key)
	assert_str(game._entry.text).is_equal(fifth)
	game._send_at = INF
	game._entry.text = ""
	# Somewhere it has: walked to, and stood at.
	var result: Dictionary = await game.narrate("Let's go to the chapel and sit on a bench by it.")
	assert_str(result["spec"]["kind"]).is_equal("visit")
	assert_str(game._status.text).contains("chapel")
	# What's named besides comes with it: the bench, added by the chapel and kept in the world.
	assert_int(result["attempts"]).is_equal(1)
	assert_array(game.journey.place["things"].map(func(t): return t["placement"]["id"])).contains(["bench"])
	assert_int(game.store.place(game.here)["spec"]["features"].filter(func(f): return f["id"] == "bench").size()).is_equal(1)
	await _ride(game, func(): return game.journey.on_foot.stroll.state == "there")
	assert_str(game.journey.on_foot.stroll.target).is_equal("chapel")
	assert_str(game.state["where"]).contains("chapel")
	# Somewhere it hasn't: added out of sight, kept in the world, rising as it's come to.
	await game.narrate("We visit the forge")
	var forge: Dictionary = {}
	for thing in game.journey.place["things"]:
		if thing["placement"]["id"] == "forge":
			forge = thing
	assert_dict(forge).is_not_empty()
	var kept: Array = game.store.place(game.here)["spec"]["features"].filter(func(f): return f["id"] == "forge")
	assert_int(kept.size()).is_equal(1)
	assert_dict(kept[0]).contains_keys(["pin"])
	await _ride(game, func(): return game.journey.on_foot.stroll.state == "there")
	assert_str(game.journey.on_foot.stroll.target).is_equal("forge")
	for i in 20:
		game.journey.step(0.25)
	assert_bool((forge["node"] as Node3D).visible).is_true()
	# Riding on: back to the carriage first, then off.
	await game.narrate("We set off on the road again, winding through the woods")
	await _ride(game, func(): return game.journey.place_state == "")
	assert_bool(game.journey.on_foot.stroll.away()).is_false()
	assert_str(game.journey.place_state).is_equal("")
	Game.start_fake = false
	Game.world_path = "user://world.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_visits_world.json"))


func _ride(game: Node3D, until: Callable) -> void:
	for i in 800:
		game.journey.finish_work()
		game.journey.step(0.25)
		if until.call():
			break
	for i in 3:
		await get_tree().process_frame


func test_a_journey_keeps_its_way_unless_another_is_named() -> void:
	# Autoplay: on horseback, "following the river's bend" went by river.
	var by_river := func() -> Dictionary: return {"kind": "travel", "travel": {"mode": "river", "segments": []}}
	var spec: Dictionary = by_river.call()
	var notes := []
	NarrationService.kept_way("We leave the clearing, following the river's bend to the north.", spec, "road", notes)
	assert_str(spec["travel"]["mode"]).is_equal("road")
	assert_str(notes[0]).contains("still by road")
	spec = by_river.call()
	NarrationService.kept_way("We took a boat down the river.", spec, "road", [])
	assert_str(spec["travel"]["mode"]).is_equal("river")
	var ashore := {"kind": "travel", "travel": {"mode": "road", "segments": []}}
	NarrationService.kept_way("We came ashore and walked up the lane.", ashore, "river", [])
	assert_str(ashore["travel"]["mode"]).is_equal("road")
	var drifting := {"kind": "travel", "travel": {"mode": "road", "segments": []}}
	NarrationService.kept_way("We drifted past a mill.", drifting, "river", [])
	assert_str(drifting["travel"]["mode"]).is_equal("river")
	# Leaving a place (no way yet): the road, unless it says a boat.
	spec = by_river.call()
	NarrationService.kept_way("Having left the inn behind us, we followed the river towards the hills.", spec, "", [])
	assert_str(spec["travel"]["mode"]).is_equal("road")
	for said in ["We cast off from the jetty.", "We push the punt out and drift away.", "We climb aboard and leave the crossing."]:
		spec = by_river.call()
		NarrationService.kept_way(said, spec, "", [])
		assert_str(spec["travel"]["mode"]).override_failure_message(said).is_equal("river")
