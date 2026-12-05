extends GdUnitTestSuite
# gdlint: disable=max-line-length
## assets/footprints.json must hold every catalogue thing's footprint as measured from the kit, so
## the layout can use the file instead of loading every model. When a model or recipe changes,
## save it afresh (and the golden plans with it):  python tools/run_tests.py --golden
## Needs the kit's models: skipped where they're LFS pointers.

const Footprint = preload("res://scripts/layout/footprint.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const KitTest = preload("res://tests/data/test_kit.gd")


@warning_ignore("unused_parameter")
# gdlint: disable=unused-argument
func test_the_saved_footprints_match_the_kit(do_skip := not KitTest.have_models(), skip_reason := "kit models are Git LFS pointers here") -> void:
	var measured := Footprint.measure_all(Catalogue.load_from())
	var text := JSON.stringify(measured, "\t", true) + "\n"
	if OS.get_environment("WAISAD_UPDATE_GOLDEN") == "1":
		var file := FileAccess.open(ProjectSettings.globalize_path(Footprint.FILE), FileAccess.WRITE)
		file.store_string(text)
		file.close()
		return
	assert_bool(FileAccess.file_exists(Footprint.FILE)).override_failure_message("No %s: save it with  python tools/run_tests.py --golden" % Footprint.FILE).is_true()
	assert_str(text).override_failure_message("The kit's footprints have changed: python tools/run_tests.py --golden, then look at the diff").is_equal(FileAccess.get_file_as_string(Footprint.FILE))
