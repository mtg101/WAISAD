extends GdUnitTestSuite
# gdlint: disable=max-line-length
## A thing's own ground (ScenePatch, from draft 39), drawn by the scene drawer: a garden round a
## cottage, a yard by an inn.

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")


## A thing's own ground (draft 39): a patch of its colour round it where it stands, and a path to
## the way when one leads there.
func test_a_things_own_ground_is_a_patch_round_it_with_a_path() -> void:
	var answer := {
		"stretches": [{"length_m": 60, "turn_deg": 0, "climb_m": 0, "way": {"what": "a lane", "colour": "#806040", "water": false}, "way_width_m": 4}],
		"ground": [{"where": "everywhere", "stretch": -1, "surface": {"what": "a field", "colour": "#40a040", "water": false}, "scatter": []}],
		"things": [{"id": "cottage", "what": "a cottage", "count": 1, "size_m": [8, 6, 5], "arrangement": "just one", "extent_m": 0, "facing_deg": 0, "hangs_on": "",
			"at": {"stretch": 0, "along_m": 30, "bearing_deg": 90, "distance_m": 15, "height_m": 0}, "path": {"kind": "still", "speed_m_s": 0}, "colour": "#c0b090",
			"own_ground": {"what": "a vegetable garden", "colour": "#806020", "reach_m": 6, "path_to_way": true}}],
	}
	var scene: Node3D = auto_free(SceneDrawer.draw(answer, {}))
	var cottage: Node3D = scene.find_child("cottage", true, false)
	var centre: Vector3 = cottage.get_meta("centre")
	var patch: Node3D = scene.find_child("Patch_cottage", true, false)
	assert_object(patch).is_not_null()
	var disc := (patch.get_child(0) as MeshInstance3D).mesh as CylinderMesh
	assert_float(disc.top_radius).is_equal_approx(float(cottage.get_meta("reach")) * 0.5 + 6.0, 0.01)  # past its sides by reach_m
	assert_float(Vector2(patch.get_child(0).position.x, patch.get_child(0).position.z).distance_to(Vector2(centre.x, centre.z))).is_less(0.01)
	assert_object(patch.find_child("Path", true, false)).is_not_null()  # a path to the way
	answer["things"][0]["own_ground"]["path_to_way"] = false
	var no_path: Node3D = auto_free(SceneDrawer.draw(answer, {}))
	assert_object(no_path.find_child("Patch_cottage", true, false).find_child("Path", true, false)).is_null()
	answer["things"][0]["own_ground"]["what"] = ""
	var none: Node3D = auto_free(SceneDrawer.draw(answer, {}))
	assert_object(none.find_child("Patch_cottage", true, false)).is_null()  # none: as most things out in the country


## Many of a kind (a hamlet's cottages): a patch round each one where it stands.
func test_each_of_many_has_its_own_patch() -> void:
	var answer := {
		"stretches": [{"length_m": 80, "turn_deg": 0, "climb_m": 0, "way": {"what": "a lane", "colour": "#806040", "water": false}, "way_width_m": 4}],
		"ground": [{"where": "everywhere", "stretch": -1, "surface": {"what": "a field", "colour": "#40a040", "water": false}, "scatter": []}],
		"things": [{"id": "cottages", "what": "a cottage", "count": 4, "size_m": [6, 5, 5], "arrangement": "in a line", "extent_m": 40, "facing_deg": 90, "hangs_on": "",
			"at": {"stretch": 0, "along_m": 40, "bearing_deg": 90, "distance_m": 12, "height_m": 0}, "path": {"kind": "still", "speed_m_s": 0}, "colour": "#c0b090",
			"own_ground": {"what": "a garden", "colour": "#508020", "reach_m": 4, "path_to_way": true}}],
	}
	var scene: Node3D = auto_free(SceneDrawer.draw(answer, {}))
	var cottages: Node3D = scene.find_child("cottages", true, false)
	var patches: Array = scene.find_children("Patch_cottages*", "Node3D", true, false)
	assert_int(patches.size()).is_equal(4)
	for k in 4:
		var at: Vector3 = (cottages.get_child(k) as Node3D).position
		var middle: Vector3 = (patches[k].get_child(0) as Node3D).position
		assert_float(Vector2(middle.x, middle.z).distance_to(Vector2(at.x, at.z))).is_less(0.01)  # round that one
		assert_object(patches[k].find_child("Path", true, false)).is_not_null()


## The sky (the painted sky): a sun by day where the light comes from; at night a pale moon high up
## and stars, fewer under cloud.
func test_the_sky_has_a_sun_by_day_and_a_moon_and_stars_at_night() -> void:
	var day: Node3D = auto_free(SceneDrawer._light({"sun_height_deg": 30, "sky_colour": "#80b0e0", "cloud": 0.2, "haze": 0.1}))
	var night: Node3D = auto_free(SceneDrawer._light({"sun_height_deg": -20, "sky_colour": "#101830", "cloud": 0.0, "haze": 0.0}))
	var cloudy: Node3D = auto_free(SceneDrawer._light({"sun_height_deg": -20, "sky_colour": "#101830", "cloud": 1.0, "haze": 0.0}))
	var sky_of := func(n: Node3D) -> ShaderMaterial: return ((n.get_child(1) as WorldEnvironment).environment.sky.sky_material as ShaderMaterial)
	assert_float(float(sky_of.call(day).get_shader_parameter("stars"))).is_equal(0.0)
	assert_float((day.get_child(0) as DirectionalLight3D).rotation_degrees.x).is_equal_approx(-30.0, 0.01)  # the sun where the answer puts it
	assert_float(float(sky_of.call(night).get_shader_parameter("stars"))).is_equal(1.0)
	assert_float((night.get_child(0) as DirectionalLight3D).rotation_degrees.x).is_equal_approx(-35.0, 0.01)  # a moon, high
	assert_float(float(sky_of.call(cloudy).get_shader_parameter("stars"))).is_equal(0.0)  # hidden by cloud
	var hazy: Node3D = auto_free(SceneDrawer._light({"sun_height_deg": -25, "sky_colour": "#0c1430", "cloud": 0.1, "haze": 0.05}))
	assert_float((hazy.get_child(1) as WorldEnvironment).environment.fog_sky_affect).is_equal(0.0)  # haze on the land, not hiding the stars (seen 20 Dec)
