extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The kit matched by meaning (M9), with a stand-in embedder whose vectors are given: a close word
## counts as the entry, a near-ish one doesn't but keeps its nearest entry; each word and the
## entries are embedded once; with no embeddings it changes nothing. And coverage using it: "a
## hovel" checked as the hut, "a lighthouse" logged with its nearest.

const KitMeaning = preload("res://scripts/spec/kit_meaning.gd")
const Coverage = preload("res://scripts/spec/coverage.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")

const KIT := {"assets": [
	{"id": "building_hut", "kind": "building", "words": ["hut", "shed"]},
	{"id": "lantern", "kind": "prop", "words": ["lantern", "lamp"]},
	{"id": "building_inn", "kind": "building", "words": ["inn"]},
], "place_types": ["inn"]}


## Embeds from a table, counting the texts it's asked for.
class Table extends Node:
	var vectors := {}
	var asked := []

	func embed(texts: Array, _kind: String = "") -> Array:
		await get_tree().process_frame
		asked.append_array(texts)
		if vectors.is_empty():
			return []
		return texts.map(func(t): return PackedFloat32Array(vectors.get(t, [0.0, 0.0, 0.0, 1.0])))


var table: Table


func before_test() -> void:
	table = auto_free(Table.new())
	add_child(table)
	table.vectors = {
		"hut, shed": [1.0, 0.0, 0.0, 0.0], "lantern, lamp": [0.0, 1.0, 0.0, 0.0], "inn": [0.0, 0.0, 1.0, 0.0],
		"a hovel": [0.9, 0.1, 0.0, 0.0],  # close to the hut
		"a lighthouse": [0.0, 0.5, 0.0, 0.85],  # 0.51 to the lantern: not close enough
	}


func test_a_close_word_counts_and_a_near_one_keeps_its_nearest() -> void:
	var meaning := KitMeaning.new(table, KIT)
	var found: Dictionary = await meaning.meanings(["hovel", "lighthouse"])
	assert_str(found["hovel"]["asset"]).is_equal("building_hut")
	assert_bool(found["hovel"]["sure"]).is_true()
	assert_str(found["hovel"]["next"]).is_equal("lantern")
	assert_str(found["lighthouse"]["asset"]).is_equal("lantern")
	assert_float(found["lighthouse"]["closeness"]).is_between(0.5, KitMeaning.SURE)
	assert_bool(found["lighthouse"]["sure"]).is_false()


func test_each_word_and_the_entries_are_embedded_once() -> void:
	var meaning := KitMeaning.new(table, KIT)
	await meaning.meanings(["hovel"])
	await meaning.meanings(["hovel", "lighthouse", "hovel"])
	assert_array(table.asked).is_equal(["hut, shed", "lantern, lamp", "inn", "a hovel", "a lighthouse"])


func test_with_no_embeddings_nothing_is_matched() -> void:
	table.vectors = {}
	var meaning := KitMeaning.new(table, KIT)
	assert_dict(await meaning.meanings(["hovel"])).is_empty()


func test_a_hovel_is_checked_as_the_hut() -> void:
	var meanings := {"hovel": {"asset": "building_hut", "closeness": 0.55, "next": "lantern", "sure": true}}
	var inn_only := {"kind": "arrive", "place": {"type": "inn", "features": [{"id": "inn", "asset": "building_inn", "relations": []}], "props": []}, "substitutions": []}
	var found := Coverage.check("We came to an inn and a hovel.", inn_only, KIT, meanings)
	assert_array(found["missing"]).is_equal(["hovel"])
	assert_str(Coverage.problems(found)[0]).contains("(the kit's building_hut)")
	assert_array(found["substitutions"]).is_empty()
	# Built as the hut, under its own name: neither missing nor a substitution.
	var with_hut := inn_only.duplicate(true)
	with_hut["place"]["features"].append({"id": "hovel", "asset": "building_hut", "relations": []})
	found = Coverage.check("We came to an inn and a hovel.", with_hut, KIT, meanings)
	assert_array(found["missing"]).is_empty()
	assert_array(found["substitutions"]).is_empty()
	# Without the meaning, as before: the hovel is a thing the kit hasn't got.
	found = Coverage.check("We came to an inn and a hovel.", inn_only, KIT)
	assert_str(found["substitutions"][0]["asked"]).is_equal("hovel")


func test_a_thing_not_in_the_kit_is_logged_with_its_nearest() -> void:
	var meanings := {"lighthouse": {"asset": "lantern", "closeness": 0.51, "next": "building_hut", "sure": false}}
	var inn_only := {"kind": "arrive", "place": {"type": "inn", "features": [{"id": "inn", "asset": "building_inn", "relations": []}], "props": []}, "substitutions": []}
	var found := Coverage.check("We came to an inn by a lighthouse.", inn_only, KIT, meanings)
	assert_array(found["missing"]).is_empty()
	assert_dict(found["substitutions"][0]).contains_key_value("asked", "lighthouse").contains_key_value("used", "nothing").contains_key_value("nearest", "lantern")


func test_the_words_worth_matching_are_the_unknown_things() -> void:
	var catalogue := Catalogue.load_from()
	var spec := {"kind": "arrive", "place": {"type": "inn", "features": [{"id": "woodshed", "asset": "building_hut"}, {"id": "main_inn", "asset": "building_inn"}]},
		"substitutions": [{"asked": "a lighthouse", "used": "lantern"}]}
	# Not the inn (in the lists), the dusk (the scene), the innkeeper (a person) or the porch (a part).
	var unknown := Coverage.unknown("At dusk we came to an inn, a hovel, an innkeeper and a porch.", spec, catalogue)
	assert_array(unknown).is_equal(["hovel", "woodshed", "lighthouse"])
