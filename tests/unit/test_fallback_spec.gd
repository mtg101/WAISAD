extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The keyword fallback: whatever the narration, a spec that fits the schema, keeps the rules and
## builds what the words name, so the world never stalls when the model fails.

const FallbackSpec = preload("res://scripts/narration/fallback_spec.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const SpecSchema = preload("res://scripts/spec/spec_schema.gd")
const SchemaCheck = preload("res://scripts/spec/schema_check.gd")
const SpecRules = preload("res://scripts/spec/spec_rules.gd")
const Coverage = preload("res://scripts/spec/coverage.gd")

var catalogue: Dictionary
var schema: Dictionary


func before_test() -> void:
	catalogue = Catalogue.load_from()
	schema = SpecSchema.build(catalogue)


func _fits(spec: Dictionary) -> void:
	var parsed = JSON.parse_string(JSON.stringify(spec))
	assert_array(SchemaCheck.problems(parsed, schema)).override_failure_message(str(SchemaCheck.problems(parsed, schema))).is_empty()
	assert_array(SpecRules.problems(parsed)).override_failure_message(str(SpecRules.problems(parsed))).is_empty()


func test_every_test_narration_gives_a_spec_that_fits_and_keeps_the_rules() -> void:
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/test_narrations.json"))["narrations"]
	for case in cases:
		_fits(FallbackSpec.build(case["narration"], case["state"], catalogue))


func test_the_inn_arrives_at_night_in_the_rain_with_its_carriage() -> void:
	var spec := FallbackSpec.build("As night approached the carriage pulled into an inn, just as the rain started to fall.", {"time_of_day": "dusk", "weather": "clear"}, catalogue)
	assert_str(spec["kind"]).is_equal("arrive")
	assert_str(spec["place"]["type"]).is_equal("inn")
	assert_dict(spec["time_of_day"]).is_equal({"from": "dusk", "to": "night"})
	assert_str(spec["weather"]["to"]).is_equal("rain")
	assert_array(Coverage.check("the carriage pulled into an inn", spec, catalogue)["missing"]).is_empty()
	assert_bool((spec["place"]["features"] as Array).any(func(f): return f["implied"])).is_true()


func test_a_journey_by_boat_is_on_the_river() -> void:
	var spec := FallbackSpec.build("We took a boat down the river, past a shrine, as the mist rose.", {"time_of_day": "day", "weather": "clear"}, catalogue)
	assert_str(spec["kind"]).is_equal("travel")
	assert_str(spec["travel"]["mode"]).is_equal("river")
	assert_str(spec["weather"]["to"]).is_equal("fog")
	assert_array(spec["travel"]["segments"][0]["passing"]).contains(["shrine"])


func test_the_same_narration_gives_the_same_twist() -> void:
	var a := FallbackSpec.build("We stop at an inn.", {}, catalogue)
	var b := FallbackSpec.build("We stop at an inn.", {}, catalogue)
	assert_str(a["twist"]).is_equal(b["twist"])
