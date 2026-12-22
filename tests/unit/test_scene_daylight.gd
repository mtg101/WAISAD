extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The clock (SceneDaylight): read from the sun's height and which way it's going, none when that's not
## said; the sun where the clock says; the clock in words; time going on travelling or stopped, the
## newest scene's light drawn again from it, more of the same at the clock's time; a new answer sets it. Lamps in windows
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


func test_the_clock_reads_the_sun_and_the_sun_follows_the_clock() -> void:
	assert_float(SceneDaylight.hour_of({"sun_height_deg": 0.0, "sun_going": "climbing"})).is_equal_approx(6.0, 0.001)  # sunrise
	assert_float(SceneDaylight.hour_of({"sun_height_deg": 0.0, "sun_going": "going down"})).is_equal_approx(18.0, 0.001)  # sunset
	assert_float(SceneDaylight.hour_of({"sun_height_deg": 60.0, "sun_going": "climbing"})).is_equal_approx(12.0, 0.001)  # noon
	assert_float(SceneDaylight.hour_of({"sun_height_deg": -30.0, "sun_going": "going down"})).is_equal_approx(20.0, 0.001)  # night
	assert_float(SceneDaylight.hour_of({"sun_height_deg": 10.0})).is_equal(-1.0)  # which way not said: no clock
	var dusk := {"sun_height_deg": 10.0, "sun_going": "going down", "sky_colour": "#c08040"}
	var hour := SceneDaylight.hour_of(dusk)
	assert_float(SceneDaylight.light_at(dusk, hour)["sun_height_deg"]).is_equal_approx(10.0, 0.001)  # the light as said, at its own hour
	assert_float(SceneDaylight.light_at(dusk, hour + 0.25)["sun_height_deg"]).is_less(10.0)  # a quarter of an hour on, lower
	assert_str(SceneDaylight.light_at(dusk, 11.0)["sun_going"]).is_equal("climbing")  # the morning: climbing again
	assert_str(SceneDaylight.light_at(dusk, 25.0)["sun_going"]).is_equal("climbing")  # round past midnight
	assert_str(SceneDaylight.light_at(dusk, 25.0)["sky_colour"]).is_equal("#c08040")  # the rest as said
	assert_str(SceneDaylight.clock(18.2)).is_equal("about 6 in the evening")
	assert_str(SceneDaylight.clock(11.6)).is_equal("about noon")
	assert_str(SceneDaylight.clock(23.7)).is_equal("about midnight")
	assert_str(SceneDaylight.clock(3.0)).is_equal("about 3 in the night")
	assert_str(SceneDaylight.clock(9.0)).is_equal("about 9 in the morning")
	assert_str(SceneDaylight.clock(14.0)).is_equal("about 2 in the afternoon")
	assert_str(SceneDaylight.clock(22.0)).is_equal("about 10 at night")


func test_the_time_told_says_which_way_the_sun_goes() -> void:
	assert_str(Language.time_told({"sun_height_deg": 12.4, "sun_going": "going down", "sky_colour": "#c08040"})).is_equal("a time when the sun is 12° above the horizon and going down and the sky is #c08040")
	assert_str(Language.time_told({"sun_height_deg": 30, "sky_colour": "#8fbfe8"})).is_equal("a time when the sun is 30° above the horizon and the sky is #8fbfe8")


func test_time_goes_on_travelling_or_stopped_and_a_new_answer_sets_the_clock() -> void:
	var ride: SceneRide = auto_free(SceneRide.new())
	add_child(ride)
	var answer := TestSceneGame.ANSWER.duplicate(true)
	answer["light"]["sun_going"] = "going down"
	ride.add(answer)
	var daylight: SceneDaylight = auto_free(SceneDaylight.new())
	daylight.ride = ride
	add_child(daylight)
	daylight.set_process(false)
	daylight._process(0.0)
	var sun_was: float = _sun(ride)
	daylight._process(SceneDaylight.HOUR_S / 2.0)  # travelling: time goes on all the same
	assert_float(daylight.hours).is_equal_approx(0.5, 0.001)
	assert_float(_sun(ride)).is_less(sun_was)  # drawn again, lower: the sun tilts nearer level
	assert_int(ride.scenes[-1]["node"].get_children().filter(func(c: Node) -> bool: return c.name == "Light").size()).is_equal(1)
	ride.add(answer.duplicate(true), true)  # more of the same: drawn at the clock's time, not the answer's
	daylight._process(0.0)
	assert_float(daylight.hours).is_equal_approx(0.5, 0.001)
	assert_float(_sun(ride)).is_less(sun_was)
	ride.be_there()
	daylight._process(SceneDaylight.HOUR_S / 2.0)  # stopped too
	assert_float(daylight.hours).is_equal_approx(1.0, 0.001)
	var night := TestSceneGame.ANSWER.duplicate(true)
	night["light"].merge({"sun_height_deg": -30.0, "sun_going": "going down"}, true)
	ride.add(night)  # "night falls": its own light sets the clock
	daylight._process(0.0)
	assert_float(daylight.hours).is_equal(0.0)
	assert_float(daylight.lamps.sun).is_equal_approx(-30.0, 0.001)


## How high the newest scene's sun is drawn (degrees above level).
func _sun(ride: SceneRide) -> float:
	var light: Node = ride.scenes[-1]["node"].get_node("Light")
	var sun: DirectionalLight3D = light.get_children().filter(func(c: Node) -> bool: return c is DirectionalLight3D)[0]
	return -sun.rotation_degrees.x


func test_lights_lit_as_said_and_those_from_dusk_one_by_one() -> void:
	var lamp := {"what": "a lamp over a shop door"}
	assert_bool(SceneLamps.lit(0, "now", 40.0, lamp)).is_true()  # said lit now
	assert_bool(SceneLamps.lit(1, "no", -20.0, lamp)).is_false()  # gives no light
	assert_bool(SceneLamps.lit(1, "from dusk", 40.0, lamp)).is_false()  # by day, not yet
	assert_bool(SceneLamps.lit(1, "from dusk", SceneLamps.DUSK_TO_DEG - 1.0, lamp)).is_true()  # after dusk, every one
	var moments := []
	for k in 6:
		moments.append(SceneLamps.moment(lamp, k))
		assert_float(moments[k]).is_between(SceneLamps.DUSK_TO_DEG, SceneLamps.DUSK_FROM_DEG)
	assert_int(moments.duplicate().filter(func(m): return m == moments[0]).size()).is_equal(1)  # each its own moment
	assert_float(SceneLamps.moment(lamp, 3)).is_equal(moments[3])  # the same each play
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


## Glowing windows said to hang on cottages go on their walls, lit at dusk one by one; a lantern
## lit now has its light from the start.
func test_lights_hang_on_their_whole_and_glow_as_said() -> void:
	var ride: SceneRide = auto_free(SceneRide.new())
	add_child(ride)
	var answer := TestSceneGame.ANSWER.duplicate(true)
	var cottage: Dictionary = answer["things"][0]
	cottage.merge({"id": "cottages", "what": "a thatched cottage", "count": 3, "arrangement": "in a line", "extent_m": 30, "size_m": [6, 5, 5], "gives_light": "no"}, true)
	var windows := cottage.duplicate(true)
	windows.merge({"id": "windows", "what": "a glowing window", "count": 3, "size_m": [0.8, 0.1, 1.0], "arrangement": "just one", "extent_m": 0, "hangs_on": "cottages", "gives_light": "from dusk", "light_colour": "#ffb060"}, true)
	windows["at"]["height_m"] = 2.0
	var lantern := cottage.duplicate(true)
	lantern.merge({"id": "lantern", "what": "a lantern on a post", "count": 1, "size_m": [0.3, 0.3, 2], "arrangement": "just one", "extent_m": 0, "gives_light": "now", "light_colour": ""}, true)
	answer["things"] = [cottage, windows, lantern]
	ride.add(answer)
	var lamps: SceneLamps = auto_free(SceneLamps.new())
	lamps.ride = ride
	add_child(lamps)
	lamps.set_process(false)
	var placed: Array = ride.scenes[0]["node"].get_node("Made").get_meta("placed")
	for group in placed:
		(group as Node3D).scale = Vector3.ONE  # grown in (no time passes here)
	lamps.sun = 30.0
	lamps.step()
	for piece in placed[0].get_children():
		if piece is Node3D and not piece is Label3D:
			var shape := BoxMesh.new()
			shape.size = Vector3(6, 5, 5)
			(piece.get_child(0) as MeshInstance3D).mesh = shape  # made now: hung again on its shape
			(piece.get_child(0) as MeshInstance3D).transform = Transform3D(Basis.IDENTITY, Vector3(0, 2.5, 0))
			(piece as Node3D).scale = Vector3(1.0, 1.4, 0.8)  # made things are stretched to their size unevenly
	lamps.sun = 30.0
	lamps.step()
	assert_int(_lit(placed[1])).is_equal(0)  # from dusk: not yet
	assert_int(_lit(placed[2])).is_equal(1)  # the lantern, lit now
	var houses: Array = placed[0].get_children().filter(func(c: Node) -> bool: return c is Node3D and not c is Label3D)
	for window in placed[1].get_children():
		if not window is Node3D or window is Label3D:
			continue
		assert_bool(window.has_meta("hung")).is_true()
		var middle := SceneNames._box(window as Node3D).get_center()
		var on := houses.map(func(h: Node3D) -> bool: return SceneNames._box(h).grow(0.5).has_point(middle))
		assert_bool(on.has(true)).is_true()  # on a cottage's wall, not where it was drawn
		var b: Basis = (window as Node3D).global_basis
		assert_float(absf(b.x.normalized().dot(b.y.normalized()))).is_less(0.01)  # not sheared
	lamps.sun = -10.0
	lamps.step()
	assert_int(_lit(placed[1])).is_equal(3)  # night: every window
	var light: OmniLight3D = placed[1].get_children()[0].get_meta("light")
	assert_bool(light.visible).is_true()
	assert_str(light.light_color.to_html(false)).is_equal("ffb060")  # its said colour


func _lit(group: Node3D) -> int:
	var n := 0
	for piece in group.get_children():
		if piece.has_meta("light") and is_instance_valid(piece.get_meta("light")):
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
	var drawn: Array = ride.get_node("FarOff").get_children()
	assert_int(drawn.size()).is_equal(2)
	var way: Dictionary = node.get_meta("way")
	var end: Vector3 = way["points"][-1]
	var hills: MeshInstance3D = drawn[0]
	assert_float(Vector2(hills.position.x - end.x, hills.position.z - end.z).length()).is_equal_approx(SceneHorizon.FARTHEST_M, 1.0)  # past the view: drawn nearer
	assert_float(hills.mesh.get_aabb().size.y).is_less(300.0 * SceneHorizon.FARTHEST_M / 7000.0 * 1.3)  # and smaller, the same to the eye
	assert_float(hills.mesh.get_aabb().size.x).is_equal_approx(4000.0 * SceneHorizon.FARTHEST_M / 7000.0, 1.0)
	var spire: MeshInstance3D = drawn[1]
	assert_float(Vector2(spire.position.x - end.x, spire.position.z - end.z).length()).is_equal_approx(1500.0, 1.0)
	var at: Vector3 = ride.vehicle.global_position
	var spire_from_traveller := spire.global_position - at
	assert_float(Vector2(spire_from_traveller.x, spire_from_traveller.z).length()).is_equal_approx(1500.0, 1.0)  # as far as said from where the traveller is now
	ride.vehicle.global_position += Vector3(200, 0, 50)
	horizon.follow()
	var moved_with := spire.global_position - ride.vehicle.global_position
	assert_float(moved_with.distance_to(spire_from_traveller)).is_less(0.01)  # gone on with them: far things barely move
	ride.add(answer.duplicate(true), true)  # more of the same, travelling: the skyline stays
	horizon.step()
	assert_int(ride.get_node("FarOff").get_child_count()).is_equal(2)
	ride.add(TestSceneGame.ANSWER.duplicate(true))  # the next said scene: its own, here nothing
	horizon.step()
	await get_tree().process_frame
	assert_int(ride.find_children("FarOff*", "", false, false).filter(func(f: Node) -> bool: return f.get_child_count() > 0).size()).is_equal(0)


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
