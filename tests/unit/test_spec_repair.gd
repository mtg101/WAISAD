extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Mending the mechanical slips before the checks: people and parts of buildings taken out of the
## features, and an unmarked implied feature marked. Cases from the M1 bench.

const SpecRepair = preload("res://scripts/spec/spec_repair.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const SpecRules = preload("res://scripts/spec/spec_rules.gd")

const INN := "As night approached the carriage pulled into an inn, just as the rain started to fall."

var catalogue: Dictionary


func before_test() -> void:
	catalogue = Catalogue.load_from()


func _feature(id: String, asset: String, target: String = "road") -> Dictionary:
	return {"id": id, "asset": asset, "implied": false, "relations": [{"rel": "near", "target": target}]}


func _arrival(features: Array) -> Dictionary:
	return {"kind": "arrive", "place": {"type": "inn", "features": features, "props": [{"asset": "lantern", "count": 1, "near": "innkeeper"}], "people_hints": []}, "twist": "x", "substitutions": []}


func test_people_and_parts_are_taken_out_and_what_pointed_at_them_moves() -> void:
	var spec := _arrival([_feature("inn", "building_inn"), _feature("innkeeper", "building_inn"), _feature("porch", "building_inn"), _feature("carriage", "carriage", "innkeeper")])
	var notes := SpecRepair.repair(INN, spec, catalogue)
	var ids: Array = spec["place"]["features"].map(func(f): return f["id"])
	assert_array(ids).is_equal(["inn", "carriage"])
	assert_str(spec["place"]["features"][1]["relations"][0]["target"]).is_equal("inn")
	assert_str(spec["place"]["props"][0]["near"]).is_equal("inn")
	assert_int(notes.size()).is_greater_equal(2)


func test_the_first_unnamed_feature_is_marked_implied() -> void:
	var spec := _arrival([_feature("inn", "building_inn"), _feature("carriage", "carriage"), _feature("stables", "building_stable"), _feature("yard", "ground_yard")])
	spec["place"]["props"] = []
	SpecRepair.repair(INN, spec, catalogue)
	var implied: Array = spec["place"]["features"].filter(func(f): return f["implied"]).map(func(f): return f["id"])
	assert_array(implied).is_equal(["stables"])
	assert_array(SpecRules.problems(spec)).is_empty()


func test_a_spec_that_needs_nothing_is_left_alone() -> void:
	var spec := _arrival([_feature("inn", "building_inn"), _feature("stables", "building_stable")])
	spec["place"]["features"][1]["implied"] = true
	spec["place"]["props"] = []
	var unchanged := spec.duplicate(true)
	assert_array(SpecRepair.repair(INN, spec, catalogue)).is_empty()
	assert_dict(spec).is_equal(unchanged)
