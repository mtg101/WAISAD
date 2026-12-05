extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Making each catalogue entry's 3D thing: every build resolves, variants are picked by the seed
## (the same seed, the same pick), and recipes make houses or parts.
## Needs the kit's models (Git LFS) for the building tests: skipped where they're only pointers.

const Builder = preload("res://scripts/build/builder.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const KitTest = preload("res://tests/data/test_kit.gd")


func test_every_catalogue_entry_can_be_built() -> void:
	assert_array(Builder.problems(Catalogue.load_from())).is_empty()


func test_an_unknown_model_or_recipe_is_a_problem() -> void:
	var catalogue := {"assets": [
		{"id": "ghost", "build": {"model": "village/No_Such_Thing"}},
		{"id": "spectre", "build": {"recipe": "no_such_recipe"}},
		{"id": "nothing"},
	]}
	var found := Builder.problems(catalogue)
	assert_int(found.size()).is_equal(3)
	assert_str(found[0]).contains("No_Such_Thing")


func test_model_paths_name_the_pack() -> void:
	assert_str(Builder.model_path("village/Prop_Wagon")).is_equal("res://assets/kit/quaternius/medieval_village/Prop_Wagon.gltf")
	assert_str(Builder.model_path("nature/Pine_1")).is_equal("res://assets/kit/quaternius/stylized_nature/Pine_1.gltf")
	assert_str(Builder.model_path("elsewhere/Thing")).is_equal("")


@warning_ignore("unused_parameter")
# gdlint: disable=unused-argument
func test_the_same_seed_picks_the_same_variant(do_skip := not KitTest.have_models(), skip_reason := "kit models are Git LFS pointers here") -> void:
	var pine: Dictionary = Catalogue.find(Catalogue.load_from(), "tree_pine")
	var first: Node3D = auto_free(Builder.make(pine, 7))
	var again: Node3D = auto_free(Builder.make(pine, 7))
	assert_str(first.name).is_equal("tree_pine")
	assert_str(first.get_child(0).name).is_equal(again.get_child(0).name)


@warning_ignore("unused_parameter")
func test_recipes_make_houses_and_parts(do_skip := not KitTest.have_models(), skip_reason := "kit models are Git LFS pointers here") -> void:
	var catalogue := Catalogue.load_from()
	var inn: Node3D = auto_free(Builder.make(Catalogue.find(catalogue, "building_inn")))
	assert_int(inn.get_children().filter(func(n): return str(n.name).begins_with("Door_")).size()).is_equal(1)
	var campfire: Node3D = auto_free(Builder.make(Catalogue.find(catalogue, "campfire")))
	assert_int(campfire.get_children().filter(func(n): return n is OmniLight3D).size()).is_equal(1)
	assert_int(campfire.get_children().filter(func(n): return str(n.name).begins_with("Pebble_Round_")).size()).is_equal(9)


@warning_ignore("unused_parameter")
func test_buildings_come_in_variants(do_skip := not KitTest.have_models(), skip_reason := "kit models are Git LFS pointers here") -> void:
	var cottage: Dictionary = Catalogue.find(Catalogue.load_from(), "building_cottage")
	assert_int(Builder.variants(cottage)).is_equal(3)
	assert_array(Builder.recipe_of(cottage, 1)["size"]).is_equal([3.0, 2.0])
	var long_one: Node3D = auto_free(Builder.make(cottage, 0, 1))
	assert_int(long_one.get_children().filter(func(n): return str(n.name).begins_with("WindowShutters_")).size()).is_greater(0)
