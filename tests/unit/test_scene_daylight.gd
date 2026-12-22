extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The light moving on while the traveller stays (SceneDaylight): the sun goes the way the light says,
## never when it doesn't say, and not past its limits; stopped, the scene's light is drawn again from
## it and the time told on; travelling, it stays; a new answer brings its own light. Lamps in windows
## (SceneLamps): lit as said, and the rest one by one at dusk. Far-off things (SceneHorizon) on the skyline;
## small things far off as their pictures on cards (SceneCards).

const SceneDaylight = preload("res://scripts/scene/scene_daylight.gd")
const SceneLamps = preload("res://scripts/scene/scene_lamps.gd")
const SceneHorizon = preload("res://scripts/scene/scene_horizon.gd")
const SceneCards = preload("res://scripts/scene/scene_cards.gd")
const SceneNames = preload("res://scripts/scene/scene_names.gd")
const SceneRide = preload("res://scripts/scene/scene_ride.gd")
const Language = preload("res://scripts/narration/language.gd")
const TestSceneGame = preload("res://tests/unit/test_scene_game.gd")


func test_the_sun_goes_the_way_said_and_only_then() -> void:
	var down := {"sun_height_deg": 10.0, "sun_going": "going down"}
	assert_float(SceneDaylight.going(down, 0.0, 15.0)).is_equal_approx(-1.0, 0.001)  # a degree in 15 s
	assert_float(SceneDaylight.going({"sun_height_deg": 10.0, "sun_going": "climbing"}, 0.0, 15.0)).is_equal_approx(1.0, 0.001)
	assert_float(SceneDaylight.going({"sun_height_deg": 10.0}, 0.0, 600.0)).is_equal(0.0)  # not said: it stays
	assert_float(SceneDaylight.going(down, 0.0, 100000.0)).is_equal(SceneDaylight.LEAST_DEG - 10.0)  # deep night, no lower
	assert_float(SceneDaylight.going({"sun_height_deg": 70.0, "sun_going": "climbing"}, 0.0, 600.0)).is_equal(0.0)  # already past the top: no higher
	assert_float(SceneDaylight.moved_on(down, -2.5)["sun_height_deg"]).is_equal(7.5)


func test_the_time_told_says_which_way_the_sun_goes() -> void:
	assert_str(Language.time_told({"sun_height_deg": 12.4, "sun_going": "going down", "sky_colour": "#c08040"})).is_equal("a time when the sun is 12° above the horizon and going down and the sky is #c08040")
	assert_str(Language.time_told({"sun_height_deg": 30, "sky_colour": "#8fbfe8"})).is_equal("a time when the sun is 30° above the horizon and the sky is #8fbfe8")


func test_stopped_the_light_moves_on_and_a_new_answer_brings_its_own() -> void:
	var ride: SceneRide = auto_free(SceneRide.new())
	add_child(ride)
	var answer := TestSceneGame.ANSWER.duplicate(true)
	answer["ends"] = "stopped or staying"
	answer["light"]["sun_going"] = "going down"
	ride.add(answer)
	var daylight: SceneDaylight = auto_free(SceneDaylight.new())
	daylight.ride = ride
	add_child(daylight)
	daylight.set_process(false)
	var sun_was: float = _sun(ride)
	daylight._process(30.0)  # travelling yet: the light stays
	assert_float(daylight.moved).is_equal(0.0)
	ride.be_there()
	daylight._process(30.0)
	assert_float(daylight.moved).is_equal_approx(-2.0, 0.001)
	assert_float(_sun(ride)).is_less(sun_was)  # drawn again, lower: the sun tilts nearer level
	assert_int(ride.scenes[-1]["node"].get_children().filter(func(c: Node) -> bool: return c.name == "Light").size()).is_equal(1)
	ride.add(TestSceneGame.ANSWER.duplicate(true))  # the next answer: its own light, nothing moved
	daylight._process(0.0)
	assert_float(daylight.moved).is_equal(0.0)


## How high the newest scene's sun is drawn (degrees above level).
func _sun(ride: SceneRide) -> float:
	var light: Node = ride.scenes[-1]["node"].get_node("Light")
	var sun: DirectionalLight3D = light.get_children().filter(func(c: Node) -> bool: return c is DirectionalLight3D)[0]
	return -sun.rotation_degrees.x


func test_lamps_lit_as_said_and_the_rest_one_by_one_at_dusk() -> void:
	var house := {"what": "a thatched cottage"}
	assert_bool(SceneLamps.lit(0, 1, false, 40.0, house)).is_true()  # said lit now
	assert_bool(SceneLamps.lit(1, 1, false, -20.0, house)).is_false()  # not said, and no one lights lamps there
	assert_bool(SceneLamps.lit(1, 1, true, 40.0, house)).is_false()  # by day, not yet
	assert_bool(SceneLamps.lit(1, 1, true, SceneLamps.DUSK_TO_DEG - 1.0, house)).is_true()  # after dusk, every one
	var moments := []
	for k in 6:
		moments.append(SceneLamps.moment(house, k))
		assert_float(moments[k]).is_between(SceneLamps.DUSK_TO_DEG, SceneLamps.DUSK_FROM_DEG)
	assert_int(moments.duplicate().filter(func(m): return m == moments[0]).size()).is_equal(1)  # each its own moment
	assert_float(SceneLamps.moment(house, 3)).is_equal(moments[3])  # the same each play
	assert_float(SceneLamps.brightness(-10.0)).is_equal(1.0)
	assert_float(SceneLamps.brightness(40.0)).is_equal(0.0)  # a lamp at noon can't be seen
	assert_float(SceneLamps.brightness(5.0)).is_between(0.2, 0.9)  # fading in through dusk


func test_a_lamp_sits_on_the_wall_not_the_box_round_its_eaves() -> void:
	var house: Node3D = auto_free(Node3D.new())
	add_child(house)
	var walls := MeshInstance3D.new()
	walls.mesh = BoxMesh.new()
	(walls.mesh as BoxMesh).size = Vector3(4, 3, 4)
	house.add_child(walls)
	var roof := MeshInstance3D.new()
	roof.mesh = BoxMesh.new()
	(roof.mesh as BoxMesh).size = Vector3(6, 1, 6)  # eaves standing out a metre each side
	roof.position = Vector3(0, 2, 0)
	house.add_child(roof)
	var hit := SceneLamps.on_wall(house, Vector3(10, 0.5, 0), Vector3.LEFT)
	assert_float((hit["position"] as Vector3).x).is_equal_approx(2.0, 0.001)  # the wall, not the eaves at 3
	assert_float((hit["normal"] as Vector3).x).is_equal_approx(1.0, 0.001)  # facing out
	assert_bool(SceneLamps.on_wall(house, Vector3(10, 9, 0), Vector3.LEFT).is_empty()).is_true()  # above it: nothing


func test_a_lit_thing_gets_lamps_on_its_ones_and_dusk_lights_the_rest() -> void:
	var ride: SceneRide = auto_free(SceneRide.new())
	add_child(ride)
	var answer := TestSceneGame.ANSWER.duplicate(true)
	var cottage: Dictionary = answer["things"][0]
	cottage.merge({"what": "a thatched cottage", "count": 3, "arrangement": "in a line", "extent_m": 30, "lit_windows": 1, "lit_at_dusk": true}, true)
	answer["things"] = [cottage]
	ride.add(answer)
	var lamps: SceneLamps = auto_free(SceneLamps.new())
	lamps.ride = ride
	add_child(lamps)
	lamps.set_process(false)
	lamps.sun = 30.0
	lamps.step()
	assert_int(_lamps_lit(ride)).is_equal(1)  # the one said lit
	lamps.sun = -10.0
	lamps.step()
	assert_int(_lamps_lit(ride)).is_equal(3)  # night: every one


func _lamps_lit(ride: SceneRide) -> int:
	var group: Node3D = ride.scenes[0]["node"].get_node("Made").get_meta("placed")[0]
	var n := 0
	for piece in group.get_children():
		var lamp: Node = piece.get_node_or_null("Lamp")
		if lamp != null and lamp.visible:
			n += 1
	return n


func test_far_off_things_stand_on_the_skyline_where_said_the_same_size_to_the_eye() -> void:
	var ride: SceneRide = auto_free(SceneRide.new())
	add_child(ride)
	var answer := TestSceneGame.ANSWER.duplicate(true)
	answer["far_off"] = [{"what": "blue hills", "colour": "#8090b0", "bearing_deg": 0, "distance_m": 7000, "height_m": 300, "width_m": 4000},
		{"what": "a cathedral spire", "colour": "#9098a8", "bearing_deg": 90, "distance_m": 1500, "height_m": 80, "width_m": 10}]
	ride.add(answer)
	var horizon: SceneHorizon = auto_free(SceneHorizon.new())
	horizon.ride = ride
	add_child(horizon)
	horizon.set_process(false)
	horizon.sun = 30.0
	horizon.step()
	var node: Node3D = ride.scenes[-1]["node"]
	var drawn: Array = node.get_node("FarOff").get_children()
	assert_int(drawn.size()).is_equal(2)
	var way: Dictionary = node.get_meta("way")
	var end: Vector3 = way["points"][-1]
	var hills: MeshInstance3D = drawn[0]
	assert_float(Vector2(hills.position.x - end.x, hills.position.z - end.z).length()).is_equal_approx(SceneHorizon.FARTHEST_M, 1.0)  # past the view: drawn nearer
	assert_float(hills.mesh.get_aabb().size.y).is_less(300.0 * SceneHorizon.FARTHEST_M / 7000.0 * 1.3)  # and smaller, the same to the eye
	assert_float(hills.mesh.get_aabb().size.x).is_equal_approx(4000.0 * SceneHorizon.FARTHEST_M / 7000.0, 1.0)
	var spire: MeshInstance3D = drawn[1]
	assert_float(Vector2(spire.position.x - end.x, spire.position.z - end.z).length()).is_equal_approx(1500.0, 1.0)
	ride.add(TestSceneGame.ANSWER.duplicate(true))  # the next scene: one skyline, the newest's
	horizon.step()
	await get_tree().process_frame
	assert_object(node.get_node_or_null("FarOff")).is_null()
	horizon.step()
	assert_int(ride.scenes[-1]["node"].get_node("FarOff").get_child_count()).is_equal(0)


func test_a_small_thing_far_off_is_its_picture_on_a_card_and_its_shape_near() -> void:
	var folder := "user://test_scene_cards"
	DirAccess.make_dir_recursive_absolute(folder)
	var png := ProjectSettings.globalize_path(folder.path_join("a_walker_1.png"))
	var image := Image.create(16, 16, false, Image.FORMAT_RGB8)
	image.fill(Color(0.1, 0.9, 0.2))  # painted on bright green, as the picture's question let it choose
	image.fill_rect(Rect2i(5, 2, 6, 12), Color(0.3, 0.25, 0.2))
	image.fill_rect(Rect2i(7, 5, 2, 2), Color(0.1, 0.9, 0.2))  # the same green inside the figure stays
	image.save_png(png)
	var glb := png.trim_suffix(".png") + ".glb"
	assert_str(SceneCards.picture_of({"made": glb})).is_equal(png)
	assert_str(SceneCards.picture_of({"made": png.trim_suffix(".png") + "_whole.glb"})).is_equal(png)  # made whole: the same picture
	assert_str(SceneCards.picture_of({})).is_equal("")
	var texture: Texture2D = null
	for i in 200:
		texture = SceneCards.cleared(png)  # cleared on a worker: null till it's done
		if texture != null:
			break
		await get_tree().process_frame
	assert_object(texture).is_not_null()
	assert_float(texture.get_image().get_pixel(0, 0).a).is_equal(0.0)  # the background clear
	assert_float(texture.get_image().get_pixel(6, 3).a).is_equal(1.0)  # the figure kept
	assert_float(texture.get_image().get_pixel(7, 5).a).is_equal(1.0)  # and its own green, not reached from the edge
	var ride: SceneRide = auto_free(SceneRide.new())
	add_child(ride)
	var answer := TestSceneGame.ANSWER.duplicate(true)
	var walker: Dictionary = (answer["things"][0] as Dictionary).duplicate(true)
	walker.merge({"what": "a walker", "count": 1, "arrangement": "just one", "size_m": [0.6, 0.4, 1.8]}, true)
	walker["at"]["distance_m"] = 400.0
	answer["things"] = [walker]
	ride.add(answer)
	var cards: SceneCards = auto_free(SceneCards.new())
	cards.ride = ride
	add_child(cards)
	cards.game = _WithDesigns.new({"a walker": {"made": glb}})
	cards.set_process(false)
	cards.step()
	var piece: Node3D = ride.scenes[0]["node"].get_node("Made").get_meta("placed")[0].get_children()[0]
	var card: MeshInstance3D = piece.get_node_or_null("Card")
	assert_object(card).is_not_null()
	assert_bool(card.visible).is_true()
	assert_float((card.mesh as QuadMesh).size.y).is_equal_approx(1.8 / SceneCards.FILLS, 0.01)
	ride.camera.global_position = SceneNames._box(piece).get_center() + Vector3(5, 0, 0)  # come near
	cards.step()
	assert_bool(card.visible).is_false()
	DirAccess.remove_absolute(png)
	cards.game.free()


class _WithDesigns extends Node:
	var designs := {}

	func _init(said: Dictionary) -> void:
		designs = said
