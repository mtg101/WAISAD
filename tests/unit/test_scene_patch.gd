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
