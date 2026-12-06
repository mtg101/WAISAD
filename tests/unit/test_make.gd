extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Making anything (M11): every family builds from its defaults and from odd numbers; a thing is
## made its size and stood on the ground; parts attach where they're said to (78 cannons, all on the
## hull's sides, pointing out); patterns go on the parts named; the checks catch a hidden part, two
## in the same place, and a number not kept; the designer, on scripted replies, picks a family and
## then its numbers, and asks again with the problems; and the rig makes a thing, shows it and keeps
## a verdict.

const PartBuilder = preload("res://scripts/make/part_builder.gd")
const Families = preload("res://scripts/make/families.gd")
const Designer = preload("res://scripts/make/designer.gd")
const MadeShapes = preload("res://scripts/mesh/made_shapes.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")

const CANNONS := {"name": "cannons", "shape": "cylinder", "material": "iron", "colour": "#333333", "size": [1.5, 0.4, 0.4], "on": "hull", "side": "sides", "count": 78, "rows": 3, "facing": "out"}


func test_every_family_builds_from_its_defaults_and_odd_numbers() -> void:
	for family in Families.PARAMS:
		var parts := Families.parts(family, {})
		assert_array(parts).is_not_empty()
		var odd := {}
		for key in Families.PARAMS[family]:
			var given = Families.PARAMS[family][key][0]
			odd[key] = 0 if given is int else (-3.0 if given is float else given)
		var thing := PartBuilder.build({"family": family, "params": odd}, 5.0)
		assert_int(thing.get_child(0).get_child_count()).is_greater(0)
		thing.free()
		assert_str(Families.described(family)).contains("- ")


func test_a_thing_is_its_size_and_stands_on_the_ground() -> void:
	var thing := PartBuilder.build({"family": "tower", "params": {"height": 30.0, "width": 6.0}}, 12.0)
	var box := _world_box(thing)
	assert_float(maxf(box.size.x, maxf(box.size.y, box.size.z))).is_equal_approx(12.0, 0.05)
	assert_float(box.position.y).is_equal_approx(0.0, 0.05)
	thing.free()


func test_three_heads_ten_sails_and_an_airship_aloft() -> void:
	# Round 6: a three-headed dog had one head, a windmill's ten sails were missing, an airship sat on the ground.
	var dog := PartBuilder.build({"family": "creature", "params": {"heads": 3, "ears": true, "snout_length": 0.3}}, 2.0)
	assert_int(int(dog.get_meta("counts")["head"])).is_equal(3)
	assert_int(int(dog.get_meta("counts")["eyes"])).is_equal(6)
	assert_int(int(dog.get_meta("counts")["ears"])).is_equal(6)
	dog.free()
	# Round 7: the model added a "sail" of its own beside the family's sails; it's dropped, a flag isn't.
	var own := [{"name": "Sail", "shape": "box", "on": "tower"}, {"name": "flag", "shape": "box", "on": "tower"}]
	var mill := PartBuilder.build({"family": "tower", "params": {"height": 12.0, "width": 4.0, "sails": 10}, "parts": own}, 12.0)
	assert_int(int(mill.get_meta("counts")["sails"])).is_equal(10)
	assert_bool(mill.get_meta("counts").has("Sail")).is_false()
	assert_int(int(mill.get_meta("counts").get("flag", 0))).is_equal(1)
	assert_float(PartBuilder.extent(mill).position.y).is_equal_approx(0.0, 0.05)  # no sail through the ground
	mill.free()
	var airship := {"family": "vessel", "params": {"envelope": true}, "aloft_m": 12.0}
	var up := PartBuilder.build(airship, 20.0)
	assert_float(PartBuilder.extent(up).position.y).is_equal_approx(12.0, 0.05)
	up.free()
	var held := PartBuilder.build(airship, 20.0, false)
	assert_float(PartBuilder.extent(held).position.y).is_equal_approx(0.0, 0.05)
	held.free()


func test_a_dead_tree_is_bare_and_a_part_bigger_than_the_thing_is_sent_back() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	FakeBackend.scripted = [JSON.stringify({"sketch": "a dark old yew", "usual_size_m": 12.0, "aloft_m": 0.0, "family": "tree"}),
		JSON.stringify({"params": {"crown": "cone", "height": 12.0}, "parts": [], "patterns": []})]
	var yew: Dictionary = await Designer.design_thing(backend, {"name": "yew tree", "looks_like": "a dark tree", "size_m": 12.0}, "Headstones lean under a dead yew.")
	FakeBackend.scripted = []
	assert_str(yew["design"]["params"]["crown"]).is_equal("bare")
	assert_float(float(yew["design"]["usual_size_m"])).is_equal(12.0)
	# A balloon three times the size of the gondola it's on.
	var big := {"parts": [{"name": "gondola", "shape": "box", "material": "wood", "colour": "#806040", "size": [3, 1, 2], "on": "ground", "side": "top", "count": 1, "rows": 1, "facing": "up"},
		{"name": "balloon", "shape": "sphere", "material": "canvas", "colour": "#c04040", "size": [9, 9, 9], "on": "gondola", "side": "top", "count": 1, "rows": 1, "facing": "up"}]}
	assert_str(" ".join(PackedStringArray(PartBuilder.problems(big, "a balloon")))).contains("one balloon is bigger than the whole gondola")


## The live bell tower's ten ivy leaves "in the middle" made an 18 m bar across a 3 m tower: a row
## that won't fit goes round instead, and a part far off the thing is sent back.
func test_a_part_far_off_its_thing_is_kept_near_or_sent_back() -> void:
	var tower := {"family": "tower", "params": {"height": 10.0, "width": 3.0, "shape": "square", "top": "dome", "windows": 4.0, "sails": 0.0},
		"parts": [{"name": "ivy", "shape": "wedge", "material": "wood", "colour": "#228B22", "size": [1.5, 3.0, 1.5], "on": "around", "side": "middle",
			"count": 10, "rows": 1, "facing": "up"}]}
	var foot := MadeShapes.measure_design(tower, 10.0)
	assert_float(maxf(foot[0], foot[1])).is_less(7.0)
	assert_array(PartBuilder.problems(tower, "a bell tower")).is_empty()
	var flagged := {"parts": [{"name": "post", "shape": "box", "material": "wood", "colour": "#806040", "size": [1, 3, 1], "on": "ground", "side": "top", "count": 1, "rows": 1, "facing": "up"},
		{"name": "sign", "shape": "box", "material": "wood", "colour": "#806040", "size": [1, 1, 0.1], "centre": [9, 2, 0]}]}
	assert_str(" ".join(PackedStringArray(PartBuilder.problems(flagged, "a signpost")))).contains("a sign is far off the post")


func test_parts_attach_where_they_are_said_to() -> void:
	var design := {"family": "vessel", "params": {"length": 40.0, "beam": 8.0, "hull_height": 5.0, "envelope": true}, "parts": [CANNONS]}
	var thing := PartBuilder.build(design, 40.0)
	assert_int(thing.get_meta("counts")["cannons"]).is_equal(78)
	var boxes: Dictionary = thing.get_meta("boxes")
	var hull: AABB = boxes["hull"][0]
	var left := 0
	for cannon in boxes["cannons"]:
		var at: Vector3 = (cannon as AABB).get_center()
		# Out past the hull's sides, along its length, no higher than its top.
		assert_float(absf(at.z)).is_greater(hull.size.z / 2.0 * 0.9)
		assert_float(at.x).is_between(hull.position.x - 1.0, hull.end.x + 1.0)
		left += 1 if at.z < 0 else 0
	assert_int(left).is_equal(39)
	assert_array(PartBuilder.problems(design, "an airship with 78 cannons")).is_empty()
	thing.free()


func test_patterns_go_on_the_parts_named() -> void:
	var parts := PartBuilder.all_parts({"family": "building", "params": {"footprint": "round", "roof": "cone"}, "patterns": [{"part": "roof", "pattern": "stripes", "colour2": "#ffffff"}]})
	var roof: Array = parts.filter(func(p): return p["name"] == "roof")
	assert_str(roof[0]["pattern"]).is_equal("stripes")
	var thing := PartBuilder.build({"parts": [roof[0]]}, 5.0)
	var material: StandardMaterial3D = (thing.get_child(0).get_child(0) as MeshInstance3D).material_override
	assert_object(material.albedo_texture).is_not_null()
	thing.free()


func test_the_checks_catch_hidden_parts_doubles_and_numbers_not_kept() -> void:
	var box := {"name": "body", "shape": "box", "material": "wood", "colour": "#806040", "size": [4, 4, 4], "on": "ground", "side": "top", "count": 1, "rows": 1, "facing": "up"}
	var inside: Dictionary = box.duplicate()
	inside.merge({"name": "heart", "size": [1, 1, 1], "on": "body", "side": "middle"}, true)
	var twin: Dictionary = box.duplicate()
	twin.merge({"name": "twin", "on": "ground"}, true)
	var wrong := PartBuilder.problems({"parts": [box, inside, twin]}, "a thing with 12 legs")
	assert_str("; ".join(PackedStringArray(wrong))).contains("heart is hidden inside the body").contains("same place").contains("told 12")
	assert_array(PartBuilder.problems({"parts": []}, "")).contains(["there are no parts"])


func test_a_scene_keeps_what_is_named_and_few_extras() -> void:
	var things := [{"name": "rocks"}, {"name": "seaweed"}, {"name": "grass"}, {"name": "whale jawbones"}, {"name": "the gate"}]
	var kept: Array = Designer.named_first(things, "The jawbones of a great whale arch over the road like a gate.").map(func(t): return t["name"])
	assert_array(kept).is_equal(["whale jawbones", "the gate", "rocks", "seaweed"])


func test_a_part_on_something_not_there_goes_on_the_main_body() -> void:
	var walls := {"name": "walls", "shape": "cylinder", "material": "stone", "colour": "#a09080", "size": [6, 4, 6], "on": "ground", "side": "top", "count": 1, "rows": 1, "facing": "up"}
	var spout := {"name": "spout", "shape": "cylinder", "material": "stone", "colour": "#a09080", "size": [2, 0.6, 0.6], "on": "body", "side": "front", "count": 1, "rows": 1, "facing": "out"}
	var thing := PartBuilder.build({"parts": [walls, spout]}, 6.0)
	var spout_box: AABB = thing.get_meta("boxes")["spout"][0]
	assert_float(spout_box.get_center().x).is_greater(3.0)
	thing.free()


func test_the_designer_picks_a_family_then_its_numbers_and_asks_again() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	var bad := {"params": {"legs": 4, "body_length": 2.0}, "parts": [{"name": "crest", "shape": "box", "material": "scales", "colour": "#405030", "size": [0.1, 0.1, 0.1], "on": "body", "side": "middle", "count": 1, "rows": 1, "facing": "up"}], "patterns": []}
	var good := {"params": {"legs": 4, "body_length": 2.0, "tail_length": 1.8, "snout_length": 0.6}, "parts": [], "patterns": []}
	FakeBackend.scripted = [
		JSON.stringify({"ground": "swamp", "ground_colour": "#404a30", "water": 0.5, "water_colour": "#304030", "time_of_day": "day", "weather": "fog",
			"things": [{"name": "alligator", "looks_like": "long and low", "count": 3, "arrangement": "cluster", "size_m": 3.5}]}),
		JSON.stringify({"sketch": "a long low scaly body on four short legs", "family": "creature"}),
		JSON.stringify(bad), JSON.stringify(good)]
	var stages := []
	var made: Dictionary = await Designer.design(backend, "Alligators bask in the swamp.", func(s): stages.append(s))
	FakeBackend.scripted = []
	var gator: Dictionary = made["things"]["alligator"]
	assert_str(gator["family"]).is_equal("creature")
	assert_str(gator["sketch"]).contains("four short legs")
	assert_float(float(gator["params"]["tail_length"])).is_equal(1.8)
	assert_int(made["tries"]["alligator"]).is_equal(2)
	assert_array(made["problems"]["alligator"]).is_empty()
	assert_str(" | ".join(PackedStringArray(stages))).contains("designing the scene").contains("the alligator (1 of 1)").contains("its numbers as a creature").contains("again: the crest is hidden")


func test_a_castle_is_walls_towers_a_keep_and_a_gate() -> void:
	# M11's castle came out a three-storey house with a gable roof.
	var castle := PartBuilder.build({"family": "fortress", "params": {"width": 30.0, "depth": 24.0, "towers": 6, "tower_tops": "cone"}}, 30.0)
	var counts: Dictionary = castle.get_meta("counts")
	assert_int(int(counts["towers"])).is_equal(6)
	assert_int(int(counts["tower tops"])).is_equal(6)
	assert_int(int(counts["keep"])).is_equal(1)
	assert_int(int(counts["gate"])).is_equal(1)
	assert_int(int(counts["battlements"])).is_greater(20)
	assert_float(PartBuilder.extent(castle).position.y).is_equal_approx(0.0, 0.05)
	castle.free()
	var ruin := PartBuilder.build({"family": "fortress", "params": {"ruined": true, "keep": false, "gate": false, "towers": 2}}, 20.0)
	assert_bool(ruin.get_meta("counts").has("battlements")).is_false()
	ruin.free()
	assert_str(Designer.plain_family("grey castle")).is_equal("fortress")
	# A hut on stilts stands on six posts, its floor 2 m up.
	var hut := {"family": "building", "params": {"width": 4.0, "depth": 4.0, "stilts": 2.0}}
	var built := PartBuilder.build(hut, 0.0)
	assert_int(int(built.get_meta("counts")["stilts"])).is_equal(6)
	var walls: AABB = built.get_meta("boxes")["walls"][0]
	assert_float(walls.position.y).is_equal_approx(2.0, 0.05)
	built.free()


func test_a_plain_word_settles_the_family() -> void:
	# Autoplay: a gate was designed as a building.
	assert_str(Designer.plain_family("wooden gate")).is_equal("arch")
	assert_str(Designer.plain_family("gates")).is_equal("arch")
	assert_str(Designer.plain_family("old windmill")).is_equal("tower")
	assert_str(Designer.plain_family("dead yew")).is_equal("tree")
	assert_str(Designer.plain_family("monument")).is_equal("")
	assert_str(Designer.plain_family("nets")).is_equal("none")  # live: designed as a boat
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	FakeBackend.scripted = [JSON.stringify({"sketch": "a wooden gate", "usual_size_m": 3, "aloft_m": 0, "family": "building"}),
		JSON.stringify({"params": {}, "parts": [], "patterns": []})]
	var made: Dictionary = await Designer.design_thing(backend, {"name": "gate", "looks_like": "a wooden gate", "size_m": 3.0}, "We pass a wooden gate.")
	FakeBackend.scripted = []
	assert_str(made["design"]["family"]).is_equal("arch")


func test_a_group_is_its_kinds_designed_and_laid_out() -> void:
	# A graveyard: the family pick says group, the scene step says headstones in a grid and a
	# yew, and each is designed (the fake's post with a ball) and built as many times as said.
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	FakeBackend.scripted = [
		JSON.stringify({"sketch": "rows of grey headstones round an old yew", "family": "group"}),
		JSON.stringify({"ground": "grass", "ground_colour": "#405030", "water": 0.0, "water_colour": "#304050", "time_of_day": "dusk", "weather": "fog",
			"things": [{"name": "headstone", "looks_like": "a grey stone slab", "count": 12, "arrangement": "grid", "size_m": 1.2},
				{"name": "graveyard", "looks_like": "itself", "count": 1, "arrangement": "one", "size_m": 20},
				{"name": "yew", "looks_like": "a dark old tree", "count": 1, "arrangement": "one", "size_m": 9}]})]
	var stages := []
	var made: Dictionary = await Designer.design_thing(backend, {"name": "graveyard", "looks_like": "graveyard", "size_m": 20.0}, "We pass a graveyard.", func(s): stages.append(s))
	FakeBackend.scripted = []
	var design: Dictionary = made["design"]
	assert_str(design["family"]).is_equal("group")
	assert_array(design["members"].map(func(m): return m["name"])).is_equal(["headstone", "yew"])
	assert_bool(PartBuilder.all_parts(design).is_empty()).is_false()
	assert_str(" | ".join(PackedStringArray(stages))).contains("a group: what's in it").contains("headstone (1 of 2)")
	var thing := PartBuilder.build(design, 20.0)
	assert_dict(thing.get_meta("counts")).is_equal({"headstone": 12, "yew": 1})
	var box := PartBuilder.extent(thing)
	assert_float(maxf(box.size.x, box.size.z)).is_between(6.0, 21.0)
	assert_float(box.size.y).is_equal_approx(9.0, 0.1)  # the yew's height, not scaled up
	assert_float(box.position.y).is_equal_approx(0.0, 0.01)
	thing.free()


func test_a_groups_spots_are_rows_rings_and_scatters_inside_it() -> void:
	var rng := RandomNumberGenerator.new()
	var grid := PartBuilder.group_spots("grid", 9, 1.0, 20.0, 0, rng)
	assert_int(grid.size()).is_equal(9)
	assert_int(grid.map(func(p): return snappedf(p.z, 0.01)).reduce(func(seen, z): return seen if seen.has(z) else seen + [z], []).size()).is_equal(3)
	for spot in PartBuilder.group_spots("ring", 8, 1.0, 20.0, 1, rng) + PartBuilder.group_spots("scattered", 8, 2.0, 20.0, 1, rng):
		assert_float(Vector2(spot.x, spot.z).length()).is_less_equal(10.0 * sqrt(2.0))
	assert_vector(PartBuilder.group_spots("one", 1, 5.0, 20.0, 0, rng)[0]).is_equal(Vector3.ZERO)


func test_the_rig_makes_a_thing_shows_it_and_keeps_a_verdict() -> void:
	var runs := "user://test_rig_runs"
	var judged := "user://test_rig_judged"
	for folder in [runs, judged]:
		for file in DirAccess.get_files_at(ProjectSettings.globalize_path(folder)):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(folder).path_join(file))
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	var rig: Control = auto_free(load("res://scenes/rig.tscn").instantiate())
	rig.backend = backend
	rig.runs_folder = runs
	rig.judged_folder = judged
	add_child(rig)
	await get_tree().process_frame
	FakeBackend.scripted = [
		JSON.stringify({"ground": "grass", "ground_colour": "#507030", "water": 0, "water_colour": "#304050", "time_of_day": "day", "weather": "clear",
			"things": [{"name": "gate", "looks_like": "a whalebone arch", "count": 1, "arrangement": "one", "size_m": 8}]}),
		JSON.stringify({"sketch": "two curved bones meeting overhead", "family": "arch"}),
		JSON.stringify({"params": {"span": 6.0, "height": 7.0, "material": "bone", "colour": "#e8e0c8"}, "parts": [], "patterns": []})]
	await rig.make("The jawbones of a whale arch over the road.")
	FakeBackend.scripted = []
	assert_bool(rig.busy).is_false()
	assert_int(rig.runs.size()).is_equal(1)
	assert_str(rig.shown["made"]["things"]["gate"]["family"]).is_equal("arch")
	assert_int(rig._made.get_child_count()).is_greater(2)
	assert_str(rig._details.get_parsed_text()).contains("arch").contains("two curved bones")
	rig._note.text = "reads as an arch"
	rig.judge("good")
	var kept := DirAccess.get_files_at(ProjectSettings.globalize_path(judged))
	assert_int(kept.size()).is_equal(1)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path(judged).path_join(kept[0])))
	assert_str(saved["verdict"]).is_equal("good")
	assert_str(saved["note"]).is_equal("reads as an arch")
	# A second make while one's going is turned away.
	rig.busy = true
	await rig.make("Something else")
	assert_int(rig.runs.size()).is_equal(1)


func _world_box(thing: Node3D) -> AABB:
	var body: Node3D = thing.get_child(0)
	var box := AABB()
	var first := true
	for piece in body.get_children():
		var moved: AABB = body.transform * ((piece as Node3D).transform * (piece as MeshInstance3D).get_aabb())
		box = moved if first else box.merge(moved)
		first = false
	return box
