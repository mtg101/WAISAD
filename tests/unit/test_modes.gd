extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The way by river, rail and sea (M7): each mode's features, the changes between land and water
## (a jetty, and the eye eased across) and to the railway (a platform), the river's channel and the
## sea's islands, a tunnel's bore through its hill, a viaduct over its valley; nothing standing in
## the water, on the track or in the tunnel's hill; and the vehicles.

const Route = preload("res://scripts/journey/route.gd")
const Scenery = preload("res://scripts/journey/scenery.gd")
const Vehicles = preload("res://scripts/journey/vehicles.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")

var catalogue := {}


func before() -> void:
	catalogue = Catalogue.load_from()


## A way of pieces from these segments, after a stretch of road.
func _way(segments: Array, world_seed := 1) -> Array:
	var out := [Route.next_piece({}, {"feature": "straight"}, world_seed, 0)]
	for i in segments.size():
		out.append(Route.next_piece(out[-1], segments[i], world_seed, i + 1))
	return out


func test_each_mode_has_its_own_features() -> void:
	var feature := func(mode: String, said: String, passing := []) -> String:
		return Route.next_piece({}, {"feature": said, "mode": mode, "passing": passing}, 1, 0)["feature"]
	assert_str(feature.call("rail", "hill_crest")).is_equal("cutting")
	assert_str(feature.call("rail", "bridge")).is_equal("viaduct")
	assert_str(feature.call("rail", "tunnel")).is_equal("tunnel")
	assert_str(feature.call("rail", "straight", ["bridge_stone"])).is_equal("viaduct")
	assert_str(feature.call("river", "bridge")).is_equal("bridge")
	assert_str(feature.call("river", "hill_crest")).is_equal("bend")
	assert_str(feature.call("sea", "crossroads")).is_equal("straight")
	assert_str(feature.call("sea", "fog_bank")).is_equal("fog_bank")
	assert_str(feature.call("road", "tunnel")).is_equal("tunnel")
	assert_str(feature.call("rail", "valley")).is_equal("viaduct")
	assert_str(feature.call("river", "uphill")).is_equal("straight")


func test_a_train_turns_gently() -> void:
	var way := _way(range(20).map(func(_i): return {"feature": "bend", "mode": "rail"}), 3)
	for piece in way.slice(1):
		assert_float(absf(float(piece["turn"]))).is_less_equal(22.01)


func test_land_to_water_and_back_by_a_jetty_with_the_eye_eased_across() -> void:
	var way := _way([{"feature": "straight", "mode": "river"}, {"feature": "bend", "mode": "river"}, {"feature": "straight", "mode": "road"}])
	assert_str(way[1]["change"]).is_equal("embark")
	assert_str(way[3]["change"]).is_equal("ashore")
	for i in range(1, way.size()):
		assert_float(float(way[i]["eyes"][0])).override_failure_message("piece %d starts at a different eye" % i).is_equal_approx(float(way[i - 1]["eyes"][-1]), 0.05)
		assert_array(way[i]["points"][0]).is_equal(way[i - 1]["end"])
	# Afloat: the eye low over the water, the channel deep below it.
	assert_float(float(way[2]["eyes"][10])).is_equal_approx(Route.WATER_LEVEL + Route.EYE["river"], 0.01)
	assert_float(Route.height(way[2], 20.0, 0.0)).is_less(Route.WATER_LEVEL - 0.8)
	assert_float(Route.height(way[2], 20.0, 20.0)).is_greater(Route.WATER_LEVEL)
	for i in [1, 3]:
		var jetties: Array = Scenery.plan(way[i], catalogue).filter(func(t): return t.get("asset", "") == "jetty")
		assert_int(jetties.size()).override_failure_message("piece %d" % i).is_equal(1)


func test_the_railway_starts_and_ends_at_a_platform() -> void:
	var way := _way([{"feature": "straight", "mode": "rail"}, {"feature": "straight", "mode": "rail"}, {"feature": "straight", "mode": "road"}])
	assert_bool(way[1]["platform"]).is_true()
	assert_bool(way[2]["platform"]).is_false()
	assert_bool(way[3]["platform"]).is_true()
	var built: Node3D = auto_free(Scenery.build_ground(way[1]))
	assert_object(built.find_child("Track", false, false)).is_not_null()
	assert_object(built.find_child("Road", false, false)).is_null()
	for i in range(1, way.size()):
		assert_float(float(way[i]["eyes"][0])).is_equal_approx(float(way[i - 1]["eyes"][-1]), 0.05)


func test_a_tunnel_goes_through_its_hill_and_a_viaduct_over_its_valley() -> void:
	var tunnel: Dictionary = _way([{"feature": "tunnel", "mode": "rail"}])[1]
	var middle := float(tunnel["length"]) / 2.0
	assert_float(Route.height(tunnel, middle, 0.0)).is_equal_approx(0.0, 0.3)
	assert_float(Route.height(tunnel, middle, Route.BORE + 8.0)).is_greater(Route.TUNNEL_HILL - 1.0)
	var bore := Route.bore(tunnel)
	assert_float(float(bore[0])).is_greater(0.0)
	assert_float(float(bore[1])).is_less(float(tunnel["length"]))
	var built: Node3D = auto_free(Scenery.build_ground(tunnel))
	assert_object(built.find_child("Tunnel", false, false)).is_not_null()
	var viaduct: Dictionary = _way([{"feature": "bridge", "mode": "rail"}])[1]
	assert_float(Route.height(viaduct, float(viaduct["length"]) / 2.0, 0.0)).is_less(-Route.VALLEY + 1.0)
	assert_float(float(viaduct["eyes"][viaduct["eyes"].size() / 2])).is_equal_approx(Route.EYE["rail"], 0.01)
	var deck: Node3D = auto_free(Scenery.build_ground(viaduct))
	assert_object(deck.find_child("Viaduct", false, false)).is_not_null()


func test_nothing_stands_in_the_water_on_the_track_or_in_the_hill() -> void:
	var cases := [
		{"feature": "bend", "mode": "river", "scenery": ["woods"], "passing": ["shrine"]},
		{"feature": "straight", "mode": "sea", "passing": ["shrine", "signpost"]},
		{"feature": "tunnel", "mode": "rail", "scenery": ["woods"]},
		{"feature": "bridge", "mode": "rail", "scenery": ["woods"]},
		{"feature": "hill_crest", "mode": "rail", "scenery": ["fields"]},
	]
	for segment in cases:
		var piece: Dictionary = _way([segment], 5)[1]
		for item in Scenery.plan(piece, catalogue):
			if item["kind"] == "bridge":
				continue
			var s := float(item["s"])
			var lat := float(item["lat"])
			var where := "%s %s: %s" % [segment["mode"], segment["feature"], item]
			if Route.water_at(piece, s) > 0.0:
				assert_float(Route.height(piece, s, lat)).override_failure_message(where + " in the water").is_greater(Route.WATER_LEVEL + 0.3)
			assert_float(absf(lat)).override_failure_message(where + " on the way").is_greater(float(Route.HALF[segment["mode"]]))
			if piece["feature"] == "tunnel":
				assert_float(absf(lat)).override_failure_message(where + " on the tunnel").is_greater(Route.BORE + 8.0)


func test_the_sea_has_islands_and_what_is_passed_stands_on_one() -> void:
	var piece: Dictionary = _way([{"feature": "straight", "mode": "sea", "passing": ["shrine"]}], 2)[1]
	assert_float(Route.height(piece, 35.0, 0.0)).is_less(Route.SEA_BED + 1.0)
	var passed: Array = Scenery.plan(piece, catalogue).filter(func(t): return t["kind"] == "passing")
	assert_int(passed.size()).is_equal(1)
	assert_float(float(passed[0]["at"][1])).is_greater(0.0)
	var built: Node3D = auto_free(Scenery.build_ground(piece))
	assert_object(built.find_child("Sea", false, false)).is_not_null()


func test_what_hides_a_place_by_each_mode() -> void:
	var last := Route.next_piece({}, {}, 1, 0)
	var hides := func(mode: String, weather := "clear") -> Array:
		var out := []
		for i in 8:
			out.append(Route.concealing(last, weather, 1, i + 1, mode)["feature"])
		return out
	assert_bool(hides.call("sea").all(func(f): return f == "fog_bank")).is_true()
	assert_bool(hides.call("rail").all(func(f): return f in ["tunnel", "cutting"])).is_true()
	assert_bool(hides.call("rail").has("tunnel") and hides.call("rail").has("cutting")).is_true()
	assert_bool(hides.call("river").all(func(f): return f == "bend")).is_true()
	assert_bool(hides.call("river", "fog").all(func(f): return f == "fog_bank")).is_true()
	assert_str(Route.arrival(last, "sea", 1, 2)["feature"]).is_equal("landing")
	assert_str(Route.arrival(last, "rail", 1, 2)["feature"]).is_equal("halt")
	assert_dict(Route.arrival(last, "road", 1, 2)).is_empty()


func test_each_mode_has_its_vehicle() -> void:
	var train: Node3D = auto_free(Vehicles.make("rail", catalogue))
	assert_object(train.find_child("Carriage", true, false)).is_not_null()
	var boat: Node3D = auto_free(Vehicles.make("river", catalogue))
	assert_int(boat.get_child_count()).is_equal(1)
	var carriage: Node3D = auto_free(Vehicles.make("road", catalogue))
	assert_int(carriage.get_child_count()).is_equal(0)


func test_an_arrival_says_how_it_comes() -> void:
	const FallbackSpec = preload("res://scripts/narration/fallback_spec.gd")
	assert_str(FallbackSpec.mode_named("At dusk the train pulled into a hamlet")).is_equal("rail")
	assert_str(FallbackSpec.mode_named("The boat came in to a mill by the river")).is_equal("river")
	assert_str(FallbackSpec.mode_named("We sailed into a harbour by the sea")).is_equal("sea")
	assert_str(FallbackSpec.mode_named("We came to an inn")).is_equal("")
	assert_str(FallbackSpec.mode_named("After the boat, we got on a train.")).is_equal("rail")
	assert_str(FallbackSpec.mode_named("We left the train and took a boat downstream.")).is_equal("river")
