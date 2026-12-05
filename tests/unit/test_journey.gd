extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The journey, ridden in steps (no threads, every bit of building done each step): the road is
## built ahead and taken away behind; narrated pieces come in order; an arrival is laid out and
## built out of sight, put in behind a piece that hides it (only after the road already narrated),
## revealed, and the traveller stops at it; a second arrival waits; leaving carries on past it.

const Journey = preload("res://scripts/journey/journey.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")

var journey: Journey


func before_test() -> void:
	journey = auto_free(Journey.new())
	journey.threaded = false
	add_child(journey)
	journey.begin(Catalogue.load_from(), 1)


func _place(fixture_name: String) -> Dictionary:
	for fixture in FakeBackend.load_fixtures(FakeBackend.FOLDER):
		if fixture["file"] == fixture_name + ".json":
			return fixture["spec"]["place"]
	return {}


## Rides for a while: each step does all the building waiting, then moves on.
func _ride(seconds: float, until := "") -> void:
	var steps := int(seconds / 0.25)
	for i in steps:
		journey.finish_work()
		journey.step(0.25)
		if until != "" and journey.place_state == until:
			return


func test_the_road_is_built_ahead_and_taken_away_behind() -> void:
	assert_float(journey.path_length()).is_greater_equal(Journey.AHEAD)
	assert_object(journey.camera).is_not_null()
	_ride(60.0)
	assert_float(journey.travelled).is_greater(400.0)
	assert_float(journey.path_length() - journey.travelled).is_greater_equal(Journey.AHEAD - 1.0)
	assert_int(journey.pieces().size()).is_less(8)
	assert_int(journey.history.size()).is_greater(journey.pieces().size() + 3)


func test_narrated_road_comes_in_order() -> void:
	var so_far := journey.history.size()
	journey.travel([{"feature": "crossroads", "scenery": ["fields"], "passing": []}, {"feature": "bridge", "scenery": ["meadow"], "passing": ["bridge_stone"]}, {"feature": "hill_crest", "scenery": ["hills"], "passing": ["shrine"]}])
	_ride(40.0)
	var features: Array = journey.history.slice(so_far).map(func(p): return p["feature"])
	assert_array(features.slice(0, 3)).is_equal(["crossroads", "bridge", "hill_crest"])
	assert_array(journey.history[so_far + 2]["passing"]).is_equal(["shrine"])


func test_an_arrival_is_hidden_revealed_and_reached() -> void:
	journey.travel([{"feature": "straight", "scenery": ["meadow"], "passing": []}, {"feature": "straight", "scenery": ["fields"], "passing": []}])
	assert_bool(journey.arrive(_place("inn_at_nightfall"))).is_true()
	assert_bool(journey.arrive(_place("hamlet_green"))).override_failure_message("a second arrival should wait").is_false()
	_ride(40.0, "attached")
	assert_str(journey.place_state).is_equal("attached")
	var features: Array = journey.history.map(func(p): return p["feature"])
	assert_array(features.slice(-4, -2)).is_equal(["straight", "straight"])
	# The place comes after the narrated road, behind a piece that hides it; nothing shows yet.
	var cover: Dictionary = journey.pieces()[-2]
	assert_bool(cover["conceals"]).is_true()
	var things: Array = journey.place["things"]
	assert_int(things.size()).is_equal(journey.place["plan"]["placements"].size())
	assert_bool(things.all(func(t): return not t["node"].visible)).is_true()
	var revealed := false
	for i in 400:
		journey.finish_work()
		journey.step(0.25)
		revealed = revealed or journey.place_state == "revealing"
		if journey.place_state == "arrived":
			break
	assert_bool(revealed).is_true()
	assert_str(journey.place_state).is_equal("arrived")
	assert_float(journey.travelled).is_equal_approx(journey.stop_at, 0.1)
	assert_bool(things.all(func(t): return t["node"].visible)).is_true()
	assert_object(journey.place["node"].find_child("inn", false, false)).is_not_null()


func test_leaving_carries_on_past_the_place() -> void:
	journey.arrive(_place("hamlet_green"))
	for i in 600:
		journey.finish_work()
		journey.step(0.25)
		if journey.place_state == "arrived":
			break
	var stopped := journey.travelled
	journey.travel([{"feature": "bend", "scenery": ["woods"], "passing": []}])
	assert_str(journey.place_state).is_equal("")
	_ride(30.0)
	assert_float(journey.travelled).is_greater(stopped + 150.0)
	assert_bool(journey.pieces().any(func(p): return p["feature"] == "bend" and p["scenery"] == ["woods"])).is_true()
	assert_bool(journey.arrive(_place("inn_at_nightfall"))).is_true()


## M7's "done when": each mode links two places and reveals the second.
func test_each_mode_links_two_places_and_reveals_the_second() -> void:
	for mode in ["road", "river", "rail", "sea"]:
		var ride: Journey = auto_free(Journey.new())
		ride.threaded = false
		add_child(ride)
		ride.begin(Catalogue.load_from(), 3)
		assert_bool(ride.arrive(_place("inn_at_nightfall"))).is_true()
		_ride_on(ride, "arrived")
		ride.travel([{"feature": "straight", "scenery": ["meadow"], "passing": []}], mode)
		assert_bool(ride.arrive(_place("hamlet_green"))).is_true()
		var revealed := false
		var modes := {}
		for i in 800:
			ride.finish_work()
			ride.step(0.25)
			modes[ride.mode_at(ride.travelled)] = true
			revealed = revealed or ride.place_state == "revealing"
			if ride.place_state == "arrived":
				break
		assert_str(ride.place_state).override_failure_message(mode).is_equal("arrived")
		assert_bool(revealed).override_failure_message(mode).is_true()
		assert_bool(modes.has(mode)).override_failure_message("%s: rode in %s" % [mode, modes.keys()]).is_true()
		var features: Array = ride.history.map(func(p): return p["feature"])
		if mode in ["river", "sea"]:
			assert_bool(features.has("landing")).override_failure_message(mode).is_true()
		elif mode == "rail":
			assert_bool(features.has("halt")).override_failure_message(mode).is_true()
		ride.queue_free()


## The fog bank brings its own fog: thick in the middle, none outside it.
func test_a_fog_bank_brings_fog() -> void:
	journey.travel([{"feature": "fog_bank", "scenery": ["woods"], "passing": []}], "sea")
	var most := 0.0
	for i in 200:
		journey.finish_work()
		journey.step(0.25)
		most = maxf(most, journey.fog_amount())
	assert_float(most).is_greater(0.9)
	assert_float(journey.fog_amount()).is_less(0.01)


func _ride_on(ride: Journey, until: String) -> void:
	for i in 600:
		ride.finish_work()
		ride.step(0.25)
		if ride.place_state == until:
			return


func test_a_narrated_journey_says_how_far_along_it_is() -> void:
	var said: int = journey.travel([{"feature": "bend"}, {"feature": "hill_crest"}])
	assert_str(journey.progress(said)["state"]).is_equal("queued")
	assert_float(float(journey.progress(said)["metres"])).is_greater(0.0)
	var seen := {}
	for i in 400:
		journey.finish_work()
		journey.step(0.25)
		seen[journey.progress(said)["state"]] = true
		if journey.progress(said)["state"] == "passed":
			break
	assert_bool(seen.has("ahead") and seen.has("here") and seen.has("passed")).override_failure_message(str(seen)).is_true()


func test_the_right_stick_turns_the_head_where_it_stays_until_recentred() -> void:
	for i in 20:
		journey.finish_work()
		journey.step(0.05)
	var ahead := -journey.camera.global_transform.basis.z
	# Full right for a second: turned well round, to the right.
	journey.look_input = Vector2(1, 0)
	for i in 20:
		journey.step(0.05)
	journey.look_input = Vector2.ZERO
	var turned := -journey.camera.global_transform.basis.z
	assert_float(rad_to_deg(ahead.angle_to(turned))).is_greater(100.0)
	assert_float(turned.dot(ahead.cross(Vector3.UP))).is_greater(0.3)
	# Let go: it stays turned (from the way the journey's looking, which moves on with the road).
	for i in 40:
		journey.step(0.05)
	var held := -journey.camera.global_transform.basis.z
	assert_float(rad_to_deg(held.angle_to(-journey._base.z))).is_greater(100.0)
	# All the way round and on: no limit either way.
	journey.look_input = Vector2(-1, 0)
	for i in 60:
		journey.step(0.05)
	assert_float(absf(journey._head.x)).is_less_equal(PI)
	# Up, but never past straight up.
	journey.look_input = Vector2(0, -1)
	for i in 60:
		journey.step(0.05)
	assert_float(rad_to_deg(journey._head.y)).is_equal_approx(Journey.LOOK_MOST_PITCH, 0.01)
	journey.look_input = Vector2.ZERO
	journey.recentre()
	for i in 60:
		journey.step(0.05)
	assert_float(rad_to_deg((-journey.camera.global_transform.basis.z).angle_to(-journey._base.z))).is_less(1.0)


func test_the_traveller_hurries_to_a_ready_place_but_not_through_the_reveal() -> void:
	assert_bool(journey.hurrying()).is_false()
	journey.arrive(_place("hamlet_green"))
	journey.finish_work()
	var fastest := 0.0
	var at_reveal := -1.0
	var progress_seen := {}
	for i in 600:
		journey.finish_work()
		journey.step(0.25)
		fastest = maxf(fastest, journey.speed)
		progress_seen[journey.arrival_progress()["state"]] = true
		if journey.place_state == "revealing" and at_reveal < 0.0:
			at_reveal = journey.speed
		if journey.place_state == "arrived":
			break
	assert_float(fastest).is_greater(Journey.SPEED * 1.3)
	assert_float(at_reveal).is_less_equal(Journey.SPEED + 0.01)
	assert_str(journey.place_state).is_equal("arrived")
	assert_str(str(journey.arrival_progress()["type"])).is_equal("hamlet")


func test_narrated_road_is_not_hurried() -> void:
	journey.travel([{"feature": "straight", "scenery": ["meadow"], "passing": []}, {"feature": "straight", "scenery": ["meadow"], "passing": []}])
	journey.arrive(_place("hamlet_green"))
	journey.finish_work()
	assert_bool(journey.arrival_progress().get("after_road", false)).is_true()
	for i in 400:
		journey.finish_work()
		journey.step(0.25)
		if journey._riding_narrated():
			assert_bool(journey.hurrying()).is_false()
		if journey.place_state == "attached":
			break
