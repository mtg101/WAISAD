extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The time of day and the weather: every one of the 15 looks is complete, looks blend, the weather
## does what it says (rain rains, fog thickens), changes are smooth, and lamps follow the time.

const Atmosphere = preload("res://scripts/look/atmosphere.gd")
const InnPlace = preload("res://scripts/sketch/inn_place.gd")


func test_every_look_has_every_setting() -> void:
	var keys := Atmosphere.settings("dusk", "clear").keys()
	for time in Atmosphere.TIMES_OF_DAY:
		for sky in Atmosphere.WEATHERS:
			var look := Atmosphere.settings(time, sky)
			assert_array(look.keys()).contains_exactly_in_any_order(keys)


func test_an_unknown_look_is_dusk_and_clear() -> void:
	assert_dict(Atmosphere.settings("teatime", "hail")).is_equal(Atmosphere.settings("dusk", "clear"))


func test_the_weather_does_what_it_says() -> void:
	for time in Atmosphere.TIMES_OF_DAY:
		var clear := Atmosphere.settings(time, "clear")
		var rain := Atmosphere.settings(time, "rain")
		var fog := Atmosphere.settings(time, "fog")
		assert_float(rain["rain"]).is_equal(1.0)
		assert_float(clear["rain"]).is_equal(0.0)
		assert_float(fog["fog_density"]).is_greater(rain["fog_density"])
		assert_float(rain["fog_density"]).is_greater(clear["fog_density"])
		assert_float(rain["sun_energy"]).is_less(clear["sun_energy"])
		assert_float(rain["wind"]).is_greater(clear["wind"])
		var cloudy := Atmosphere.settings(time, "cloudy")
		var storm := Atmosphere.settings(time, "storm")
		# Clear is mostly blue sky; cloudy is grey but dry; a storm is darker than rain, with lightning.
		assert_float(clear["cloud_cover"]).is_less(0.2)
		assert_float(cloudy["cloud_cover"]).is_greater(0.7)
		assert_float(cloudy["rain"]).is_equal(0.0)
		assert_float(cloudy["sun_energy"]).is_less(clear["sun_energy"])
		assert_float(storm["rain"]).is_equal(1.0)
		assert_float(storm["sun_energy"]).is_less(rain["sun_energy"])
		assert_float((storm["sky_top"] as Color).get_luminance()).is_less((rain["sky_top"] as Color).get_luminance())
		assert_float(storm["lightning"]).is_equal(1.0)
		assert_float(rain["lightning"]).is_equal(0.0)


func test_night_is_darker_than_day_and_lit_by_lamps() -> void:
	var day := Atmosphere.settings("day", "clear")
	var night := Atmosphere.settings("night", "clear")
	assert_float(night["sun_energy"]).is_less(day["sun_energy"])
	assert_float((night["sky_top"] as Color).get_luminance()).is_less((day["sky_top"] as Color).get_luminance())
	assert_float(day["lamps"]).is_equal(0.0)
	assert_float(night["lamps"]).is_equal(1.0)
	assert_float(night["window_glow"]).is_equal(1.0)


func test_looks_blend_numbers_and_colours() -> void:
	var day := Atmosphere.settings("day", "clear")
	var night := Atmosphere.settings("night", "clear")
	_assert_looks_match(Atmosphere.blend(day, night, 0.0), day)
	_assert_looks_match(Atmosphere.blend(day, night, 1.0), night)
	var half := Atmosphere.blend(day, night, 0.5)
	assert_float(half["sun_energy"]).is_equal_approx((day["sun_energy"] + night["sun_energy"]) / 2.0, 0.0001)
	assert_bool((half["sky_top"] as Color).is_equal_approx((day["sky_top"] as Color).lerp(night["sky_top"], 0.5))).is_true()


func test_a_change_of_look_is_smooth() -> void:
	var atmosphere: Atmosphere = auto_free(Atmosphere.new())
	atmosphere.time_of_day = "day"
	add_child(atmosphere)
	var day_sun: float = atmosphere.sun.light_energy
	atmosphere.set_state("night", "rain", 2.0)
	assert_bool(atmosphere.changing()).is_true()
	atmosphere._process(1.0)
	var night_sun: float = Atmosphere.settings("night", "rain")["sun_energy"]
	assert_float(atmosphere.sun.light_energy).is_between(night_sun, day_sun)
	atmosphere._process(1.5)
	assert_bool(atmosphere.changing()).is_false()
	assert_float(atmosphere.sun.light_energy).is_equal_approx(night_sun, 0.0001)
	assert_bool(atmosphere.rain.emitting).is_true()


func test_an_unknown_name_keeps_the_look() -> void:
	var atmosphere: Atmosphere = auto_free(Atmosphere.new())
	add_child(atmosphere)
	atmosphere.set_state("night", "snow", 0.0)
	assert_str(atmosphere.time_of_day).is_equal("night")
	assert_str(atmosphere.weather).is_equal("clear")


func test_lamps_follow_the_time_of_day() -> void:
	var place: Node3D = auto_free(InnPlace.build())
	add_child(place)
	var lamps := place.find_children("*", "OmniLight3D", true, false).filter(func(l): return l.is_in_group("lamps"))
	assert_int(lamps.size()).is_equal(4)
	var atmosphere: Atmosphere = auto_free(Atmosphere.new())
	atmosphere.time_of_day = "day"
	add_child(atmosphere)
	assert_bool(lamps[0].visible).is_false()
	atmosphere.set_state("night", "clear", 0.0)
	assert_bool(lamps[0].visible).is_true()
	assert_float(lamps[0].light_energy).is_equal_approx(float(lamps[0].get_meta("energy")), 0.0001)


func _assert_looks_match(look: Dictionary, expected: Dictionary) -> void:
	assert_array(look.keys()).contains_exactly_in_any_order(expected.keys())
	for key in expected:
		if expected[key] is Color:
			assert_bool((look[key] as Color).is_equal_approx(expected[key])).override_failure_message(key).is_true()
		else:
			assert_float(look[key]).override_failure_message(key).is_equal_approx(expected[key], 0.0001)


func test_a_storm_flashes_with_lightning() -> void:
	var atmosphere: Atmosphere = auto_free(Atmosphere.new())
	add_child(atmosphere)
	atmosphere.set_state("night", "storm", 0.0)
	var dark: float = atmosphere.environment.ambient_light_energy
	var brightest := dark
	for i in 400:
		atmosphere._process(0.05)
		brightest = maxf(brightest, atmosphere.environment.ambient_light_energy)
	assert_float(brightest).is_greater(dark * 2.0)
	# And it's dark again after.
	atmosphere.set_state("night", "clear", 0.0)
	for i in 20:
		atmosphere._process(0.05)
	assert_float(atmosphere.environment.background_energy_multiplier).is_equal_approx(1.0, 0.001)
