extends GdUnitTestSuite
## The data the AI works from: the catalogue is sound, the schema is built from it, and every
## fixture's spec (and the prompt's example) fits the schema and keeps the rules.

const Catalogue = preload("res://scripts/spec/catalogue.gd")
const SpecSchema = preload("res://scripts/spec/spec_schema.gd")
const SchemaCheck = preload("res://scripts/spec/schema_check.gd")
const SpecRules = preload("res://scripts/spec/spec_rules.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const Prompts = preload("res://scripts/narration/prompts.gd")


func test_the_catalogue_has_no_problems() -> void:
	var catalogue := Catalogue.load_from()
	assert_dict(catalogue).is_not_empty()
	assert_array(Catalogue.problems(catalogue)).is_empty()


func test_the_schemas_asset_enums_are_the_catalogues_ids() -> void:
	var catalogue := Catalogue.load_from()
	var schema := SpecSchema.build(catalogue)
	var place: Dictionary = SpecSchema.branch(schema, "arrive")["properties"]["place"]
	var feature: Dictionary = place["properties"]["features"]["items"]
	assert_array(feature["properties"]["asset"]["enum"]).is_equal(Catalogue.ids(catalogue))
	assert_array(place["properties"]["type"]["enum"]).is_equal(catalogue["place_types"])
	var travel: Dictionary = SpecSchema.branch(schema, "travel")["properties"]["travel"]
	assert_array(travel["properties"]["segments"]["items"]["properties"]["passing"]["items"]["enum"]).is_equal(Catalogue.ids(catalogue))


func test_an_arrival_without_a_place_doesnt_fit() -> void:
	var schema := SpecSchema.build(Catalogue.load_from())
	var spec = JSON.parse_string(JSON.stringify(Prompts.EXAMPLE_SPEC))
	spec.erase("place")
	assert_array(SchemaCheck.problems(spec, schema)).contains_exactly(["$: missing 'place'"])
	spec["kind"] = "travel"
	assert_array(SchemaCheck.problems(spec, schema)).is_not_empty()


func test_every_fixture_fits_the_schema_and_keeps_the_rules() -> void:
	var schema := SpecSchema.build(Catalogue.load_from())
	var fixtures := FakeBackend.load_fixtures(FakeBackend.FOLDER)
	assert_int(fixtures.size()).is_greater_equal(3)
	for fixture in fixtures:
		var spec = JSON.parse_string(JSON.stringify(fixture["spec"]))
		assert_array(SchemaCheck.problems(spec, schema)).override_failure_message("%s: %s" % [fixture["file"], SchemaCheck.problems(spec, schema)]).is_empty()
		assert_array(SpecRules.problems(spec)).override_failure_message("%s: %s" % [fixture["file"], SpecRules.problems(spec)]).is_empty()


func test_the_prompts_example_fits_the_schema() -> void:
	var schema := SpecSchema.build(Catalogue.load_from())
	var spec = JSON.parse_string(JSON.stringify(Prompts.EXAMPLE_SPEC))
	assert_array(SchemaCheck.problems(spec, schema)).is_empty()
	var journey = JSON.parse_string(JSON.stringify(Prompts.EXAMPLE_JOURNEY_SPEC))
	assert_array(SchemaCheck.problems(journey, schema)).is_empty()
	assert_array(SpecRules.problems(journey)).is_empty()


func test_each_fixture_is_the_one_its_own_narration_finds() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	for fixture in backend.fixtures:
		assert_str(backend.best_fixture(fixture["narration"])["file"]).is_equal(fixture["file"])
