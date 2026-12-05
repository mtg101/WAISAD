extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Houses from recipes: the right walls, one door on the front, the roof on top, gables at the ends.
## Needs the kit's models (Git LFS): skipped where they're only pointers.

const House = preload("res://scripts/build/house.gd")
const KitTest = preload("res://tests/data/test_kit.gd")

const INN := {"size": [3, 4], "storeys": 2, "walls": "brick", "upper": "woodgrid", "door": 1, "windows": true,
	"roof": "Roof_RoundTiles_6x8", "gable": "Roof_Front_Brick6", "chimney": true}


func _named(house: Node3D, prefix: String) -> Array:
	return house.get_children().filter(func(n): return str(n.name).begins_with(prefix))


@warning_ignore("unused_parameter")
# gdlint: disable=unused-argument
func test_an_inn_has_its_walls_door_roof_and_gables(do_skip := not KitTest.have_models(), skip_reason := "kit models are Git LFS pointers here") -> void:
	var house: Node3D = auto_free(House.build(INN))
	# 2 storeys of (3 + 4) * 2 walls, of every kind.
	assert_int(_named(house, "Wall_").size()).is_equal(28)
	assert_int(_named(house, "Wall_UnevenBrick_Door").size()).is_equal(1)
	assert_int(_named(house, "Door_").size()).is_equal(1)
	assert_int(_named(house, "Corner_").size()).is_equal(8)
	assert_int(_named(house, "Roof_RoundTiles").size()).is_equal(1)
	assert_int(_named(house, "Roof_Front").size()).is_equal(2)
	assert_int(_named(house, "Prop_Chimney").size()).is_equal(1)
	var roof: Node3D = _named(house, "Roof_RoundTiles")[0]
	assert_float(roof.position.y).is_equal(6.0)
	var door: Node3D = _named(house, "Door_")[0]
	assert_float(door.position.z).is_equal(4.0)


@warning_ignore("unused_parameter")
func test_a_house_without_windows_or_a_door_has_plain_walls(do_skip := not KitTest.have_models(), skip_reason := "kit models are Git LFS pointers here") -> void:
	var house: Node3D = auto_free(House.build({"size": [2, 2], "storeys": 1, "walls": "plaster", "door": -1, "windows": false, "roof": "Roof_RoundTiles_4x4"}))
	assert_int(_named(house, "Wall_Plaster_Straight").size()).is_equal(8)
	assert_int(_named(house, "Window_").size()).is_equal(0)
	assert_int(_named(house, "Door_").size()).is_equal(0)
