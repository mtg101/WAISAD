extends GdUnitTestSuite
# gdlint: disable=max-line-length
## What code puts right instead of asking again (mends.gd): at a place, a reply that stays made a
## visit; on the way, a kit thing named but not built put on the road. Cases from the second night.

const Coverage = preload("res://scripts/spec/coverage.gd")
const Mends = preload("res://scripts/narration/mends.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")

const PLACE := {"type": "hamlet", "things": [{"id": "chapel", "asset": "building_chapel"}, {"id": "well", "asset": "well"}]}

var catalogue: Dictionary


func before_test() -> void:
	catalogue = Catalogue.load_from()


func after_test() -> void:
	FakeBackend.scripted = []


func _travel(segments: int = 1) -> Dictionary:
	var parts := []
	for i in segments:
		parts.append({"feature": "straight", "side": "either", "scenery": ["fields"], "passing": []})
	return {"meant": "We go on.", "ends": "on the road", "kind": "travel", "time_of_day": {"from": "day", "to": "dusk"}, "weather": {"from": "clear", "to": "clear"},
		"narration_echo": ["we go on"], "travel": {"mode": "road", "segments": parts}, "substitutions": []}


func test_staying_becomes_a_visit_to_what_it_names() -> void:
	# The place's thing named last.
	var visit := Mends.as_visit("We walk past the chapel towards the well.", _travel(), PLACE, catalogue)
	assert_str(visit["kind"]).is_equal("visit")
	assert_dict(visit["to"]).is_equal({"id": "well", "new": false, "asset": "well", "relations": []})
	assert_dict(visit["time_of_day"]).is_equal({"from": "day", "to": "dusk"})
	# Else a new kit thing it names, near the place's first thing.
	visit = Mends.as_visit("We sit on a bench by a crackling fire.", _travel(), PLACE, catalogue)
	assert_dict(visit["to"]).is_equal({"id": "fire", "new": true, "asset": "campfire", "relations": [{"rel": "near", "target": "chapel"}]})
	# Not the traveller's own ride.
	visit = Mends.as_visit("We climb down from our carriage beside the chapel.", _travel(), PLACE, catalogue)
	assert_str(visit["to"]["id"]).is_equal("chapel")
	# Else a new thing the reply put in an arrival.
	var arrive := {"kind": "arrive", "place": {"type": "hamlet", "features": [{"id": "chapel", "asset": "building_chapel"}, {"id": "stall", "asset": "market_stall"}]}}
	visit = Mends.as_visit("We wander on, looking about us.", arrive, PLACE, catalogue)
	assert_str(visit["to"]["asset"]).is_equal("market_stall")
	assert_bool(visit["to"]["new"]).is_true()
	# Nothing to go to: asked again.
	assert_dict(Mends.as_visit("We stand still, taking in the quiet scene.", _travel(), PLACE, catalogue)).is_empty()


func test_on_the_way_what_is_named_is_passed() -> void:
	var spec := _travel(2)
	var missing := ["fire", "bridge"]
	var notes := Mends.passed_on_the_way("We cross a stone bridge and ride on until we see travellers round a fire beside the road.", spec, missing, catalogue)
	assert_array(missing).is_empty()
	assert_int(notes.size()).is_equal(2)
	var segments: Array = spec["travel"]["segments"]
	assert_str(segments[0]["feature"]).is_equal("bridge")
	assert_array(segments[1]["passing"]).is_equal(["campfire"])
	# Only a journey, and only what's missing.
	var visit := {"kind": "visit", "to": {"id": "well"}}
	assert_array(Mends.passed_on_the_way("A fire by the well.", visit, ["fire"], catalogue)).is_empty()
	spec = _travel()
	assert_array(Mends.passed_on_the_way("We pass a fire.", spec, [], catalogue)).is_empty()
	assert_array(spec["travel"]["segments"][0]["passing"]).is_empty()
	# A building said to be passed is on the way ("after we pass the old mill"); one set off from isn't.
	var mill := "After we pass the old mill we come to a stop by a herd of cows."
	spec = _travel()
	missing = Coverage.check(mill, spec, catalogue)["missing"]
	assert_array(missing).contains(["mill"])
	Mends.passed_on_the_way(mill, spec, missing, catalogue)
	assert_array(spec["travel"]["segments"][0]["passing"]).contains(["building_mill"])
	assert_array(Coverage.check("We leave the mill and ride on.", _travel(), catalogue)["missing"]).not_contains(["mill"])


func test_a_visit_brings_what_else_it_names() -> void:
	var said := "We sit on the bench by the chapel, warming our hands at a crackling fire."
	var visit := {"kind": "visit", "to": {"id": "chapel", "new": false, "asset": "building_chapel", "relations": []}}
	var missing: Array = Coverage.check(said, visit, catalogue)["missing"]
	assert_array(missing).contains(["bench", "fire"])
	var notes := Mends.with_visit(said, visit, missing, catalogue)
	assert_array(missing).is_empty()
	assert_int(notes.size()).is_equal(2)
	assert_array(visit["with"]).contains([{"id": "fire", "new": true, "asset": "campfire", "relations": [{"rel": "near", "target": "chapel"}]}])
	assert_array(Coverage.check(said, visit, catalogue)["missing"]).is_empty()
	# Only a visit, only what's missing, and never the traveller's own ride.
	assert_array(Mends.with_visit(said, _travel(), ["fire"], catalogue)).is_empty()
	var ride := {"kind": "visit", "to": {"id": "well", "new": false, "asset": "well", "relations": []}}
	assert_array(Mends.with_visit("We climb down from our carriage by the well.", ride, ["carriage"], catalogue)).is_empty()
	# Someone else's boat comes with the visit (the fourth night: asked for again, at the water).
	var boat := {"kind": "visit", "to": {"id": "well", "new": false, "asset": "well", "relations": []}}
	var by_well := "By the well a child is playing with a small wooden boat."
	var unbuilt: Array = Coverage.check(by_well, boat, catalogue)["missing"]
	assert_array(unbuilt).contains(["boat"])
	Mends.with_visit(by_well, boat, unbuilt, catalogue)
	assert_str(str(boat["with"][0]["asset"])).is_equal("rowing_boat")


## Told as the game tells it: mended on the first try, not asked again.
func test_a_reply_that_stays_is_mended_not_asked_again() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	var service := NarrationService.new(backend)
	FakeBackend.scripted = [JSON.stringify(_travel())]
	var state := {"time_of_day": "day", "weather": "clear", "travel_mode": "", "place": PLACE}
	var result := await service.narrate("We walk past the chapel towards the well.", state)
	assert_int(result["attempts"]).is_equal(1)
	assert_str(result["spec"]["kind"]).is_equal("visit")
	assert_str(result["spec"]["to"]["id"]).is_equal("well")
	assert_str(" ".join(PackedStringArray(result["repairs"]))).contains("a visit to the well")
	assert_array(NarrationService.problems_of(result)).is_empty()
