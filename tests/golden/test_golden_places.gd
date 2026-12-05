extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The golden tests: every arrival fixture's place, laid out with seed 1, must match the plan saved
## in tests/golden/places/<fixture>.json exactly: the ground, every placement and every problem.
## That's M4's "the same fixture and seed give an identical result", and any change to the layout
## shows here as a difference. When a change is meant, save the new plans and look at the diff:
##   python tools/run_tests.py --golden test_golden_places
## Needs the kit's models (footprints are measured from them): skipped where they're LFS pointers.

const Layout = preload("res://scripts/layout/layout.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const KitTest = preload("res://tests/data/test_kit.gd")

const FOLDER := "res://tests/golden/places"


@warning_ignore("unused_parameter")
# gdlint: disable=unused-argument
func test_every_arrival_lays_out_as_saved(do_skip := not KitTest.have_models(), skip_reason := "kit models are Git LFS pointers here") -> void:
	var update := OS.get_environment("WAISAD_UPDATE_GOLDEN") == "1"
	var catalogue := Catalogue.load_from()
	var checked := 0
	for fixture in FakeBackend.load_fixtures(FakeBackend.FOLDER):
		if fixture["spec"].get("kind", "") != "arrive":
			continue
		var plan := Layout.plan(fixture["spec"]["place"], catalogue, 1)
		var text := JSON.stringify(plan, "\t", false) + "\n"
		var path := "%s/%s" % [FOLDER, fixture["file"]]
		if update:
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
			var file := FileAccess.open(ProjectSettings.globalize_path(path), FileAccess.WRITE)
			file.store_string(text)
			file.close()
			continue
		assert_bool(FileAccess.file_exists(path)).override_failure_message("No golden plan for %s: save them with  python tools/run_tests.py --golden test_golden_places" % fixture["file"]).is_true()
		if FileAccess.file_exists(path):
			assert_str(text).override_failure_message("%s's plan has changed (if that's meant: --golden, then look at the diff)" % fixture["file"]).is_equal(FileAccess.get_file_as_string(path))
		checked += 1
	if not update:
		assert_int(checked).is_greater_equal(4)


@warning_ignore("unused_parameter")
func test_the_same_seed_gives_the_same_place(do_skip := not KitTest.have_models(), skip_reason := "kit models are Git LFS pointers here") -> void:
	var catalogue := Catalogue.load_from()
	var place: Dictionary = FakeBackend.load_fixtures(FakeBackend.FOLDER).filter(func(f): return f["spec"].get("kind", "") == "arrive")[0]["spec"]["place"]
	var first := JSON.stringify(Layout.plan(place, catalogue, 7))
	assert_str(JSON.stringify(Layout.plan(place, catalogue, 7))).is_equal(first)
	assert_str(JSON.stringify(Layout.plan(place, catalogue, 8))).is_not_equal(first)
