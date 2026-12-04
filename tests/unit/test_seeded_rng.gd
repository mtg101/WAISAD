extends GdUnitTestSuite
## Seeded randomness: the same world seed and name always give the same numbers.

const SeededRng = preload("res://scripts/util/seeded_rng.gd")


func test_the_same_seed_and_name_give_the_same_numbers() -> void:
	var a := SeededRng.make(42, "place:1/layout")
	var b := SeededRng.make(42, "place:1/layout")
	for i in 20:
		assert_int(a.randi()).is_equal(b.randi())


func test_a_different_name_gives_different_numbers() -> void:
	assert_int(SeededRng.seed_for(42, "place:1/layout")).is_not_equal(SeededRng.seed_for(42, "place:2/layout"))
	assert_int(SeededRng.seed_for(42, "a")).is_not_equal(SeededRng.seed_for(43, "a"))


func test_seeds_are_stable_across_versions() -> void:
	# FNV-1a of "0:" (fixed here, so a change to the hashing shows up as a failure)
	assert_int(SeededRng.seed_for(0, "")).is_equal(0x17ed628f)
	assert_int(SeededRng.seed_for(0, "")).is_between(0, 0xFFFFFFFF)
