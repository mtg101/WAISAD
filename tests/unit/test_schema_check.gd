extends GdUnitTestSuite
## The JSON schema checker, on small schemas.

const SchemaCheck = preload("res://scripts/spec/schema_check.gd")

const SCHEMA := {
	"type": "object",
	"properties": {
		"name": {"type": "string", "minLength": 1},
		"count": {"type": "integer", "minimum": 1, "maximum": 3},
		"colour": {"type": "string", "enum": ["red", "blue"]},
		"tags": {"type": "array", "items": {"type": "string"}, "minItems": 1},
		"on": {"type": "boolean"},
	},
	"required": ["name", "count"],
	"additionalProperties": false,
}


func test_a_fitting_value_has_no_problems() -> void:
	var value = JSON.parse_string('{"name": "inn", "count": 2, "colour": "red", "tags": ["a"], "on": true}')
	assert_array(SchemaCheck.problems(value, SCHEMA)).is_empty()


func test_each_kind_of_problem_is_reported_with_its_path() -> void:
	var value = JSON.parse_string('{"name": "", "count": 2.5, "colour": "green", "tags": [], "on": "yes", "extra": 1}')
	var problems := SchemaCheck.problems(value, SCHEMA)
	assert_array(problems).contains([
		"$.name: shorter than 1",
		"$.count: expected integer, got number",
		"$.colour: 'green' isn't one of [\"red\", \"blue\"]",
		"$.tags: fewer than 1 items",
		"$.on: expected boolean, got string",
		"$: unexpected 'extra'",
	])


func test_missing_required_and_out_of_range() -> void:
	var problems := SchemaCheck.problems({"count": 9.0}, SCHEMA)
	assert_array(problems).contains(["$: missing 'name'", "$.count: 9 is above 3"])


func test_whole_floats_count_as_integers() -> void:
	assert_array(SchemaCheck.problems({"name": "x", "count": 3.0}, SCHEMA)).is_empty()


func test_array_items_are_checked_with_their_index() -> void:
	var problems := SchemaCheck.problems({"name": "x", "count": 1, "tags": ["ok", 5]}, SCHEMA)
	assert_array(problems).contains_exactly(["$.tags[1]: expected string, got number"])
