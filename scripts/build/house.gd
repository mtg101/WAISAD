extends RefCounted
## Builds a house from a recipe out of the Medieval Village kit's parts: walls (2 m wide, 3 m a
## storey), corner posts, a door, windows, a roof and its gable ends, a chimney. The first step to
## building things from parts (plan.md, M2's house recipes).
##
## A recipe: {
##   "size": [width, depth] in walls (2 m each; the front is along x, facing +z),
##   "storeys": 1 or more,
##   "walls": "plaster", "woodgrid" or "brick",   (the ground floor; upper floors use "upper", or the same)
##   "upper": optional wall style for the floors above,
##   "door": index along the front (0 = leftmost), or -1 for none,
##   "windows": true for windows in the other walls,
##   "roof": the roof model's name, e.g. "Roof_RoundTiles_6x8" (its footprint should match the size),
##   "gable": the gable-end model's name (e.g. "Roof_Front_Brick6"), or "" for none,
##   "chimney": true for a chimney,
##   "window_shape": "round" (the default) or "flat",
##   "shutters": true for open shutters beside the windows,
##   "door_model": the door's model (default "Door_1_Round"; flat windows go with a flat door),
## }
## The house's origin is the middle of its footprint at ground level.

const KIT := "res://assets/kit/quaternius/medieval_village/"
const WALL := 2.0
const STOREY := 3.0
## Wall models by style; "Round" becomes "Flat" for flat windows and doors.
const WALLS := {
	"plaster": {"plain": "Wall_Plaster_Straight", "door": "Wall_Plaster_Door_Round", "window": "Wall_Plaster_Window_Wide_Round"},
	"woodgrid": {"plain": "Wall_Plaster_WoodGrid", "door": "Wall_Plaster_Door_Round", "window": "Wall_Plaster_Window_Wide_Round"},
	"brick": {"plain": "Wall_UnevenBrick_Straight", "door": "Wall_UnevenBrick_Door_Round", "window": "Wall_UnevenBrick_Window_Wide_Round"},
}


## The house's walls' half width and half depth in metres (the roof overhangs them).
static func half_size(recipe: Dictionary) -> Vector2:
	return Vector2(int(recipe["size"][0]) * WALL / 2.0, int(recipe["size"][1]) * WALL / 2.0)


## A kit piece (an empty node if its model isn't there, e.g. Git LFS pointers not pulled).
static func piece(name: String) -> Node3D:
	var scene = load(KIT + name + ".gltf") if ResourceLoader.exists(KIT + name + ".gltf") else null
	return (scene as PackedScene).instantiate() if scene is PackedScene else Node3D.new()


static func build(recipe: Dictionary) -> Node3D:
	var house := Node3D.new()
	house.name = str(recipe.get("name", "House"))
	var nx: int = recipe["size"][0]
	var nz: int = recipe["size"][1]
	var storeys: int = recipe.get("storeys", 1)
	var half_w := nx * WALL / 2.0
	var half_d := nz * WALL / 2.0
	var flat := str(recipe.get("window_shape", "round")) == "flat"
	var shape := "Flat" if flat else "Round"
	var door_model := str(recipe.get("door_model", "Door_1_Flat" if flat else "Door_1_Round"))
	for storey in storeys:
		var style: Dictionary = WALLS[str(recipe.get("upper", recipe.get("walls", "plaster"))) if storey > 0 else str(recipe.get("walls", "plaster"))]
		var y := storey * STOREY
		# Each side: where its walls start, which way it runs, and which way it faces.
		var sides := [
			{"count": nx, "start": Vector3(-half_w, y, half_d), "step": Vector3(WALL, 0, 0), "turn": 0.0, "front": true},
			{"count": nx, "start": Vector3(half_w, y, -half_d), "step": Vector3(-WALL, 0, 0), "turn": PI, "front": false},
			{"count": nz, "start": Vector3(half_w, y, half_d), "step": Vector3(0, 0, -WALL), "turn": PI / 2, "front": false},
			{"count": nz, "start": Vector3(-half_w, y, -half_d), "step": Vector3(0, 0, WALL), "turn": -PI / 2, "front": false},
		]
		for side in sides:
			for i in side["count"]:
				var kind := "plain"
				if side["front"] and storey == 0 and i == int(recipe.get("door", -1)):
					kind = "door"
				elif recipe.get("windows", true) and i % 2 == (side["count"] + 1) % 2:
					kind = "window"
				var wall := piece(str(style[kind]).replace("Round", shape))
				wall.position = side["start"] + side["step"] * (i + 0.5)
				wall.rotation.y = side["turn"]
				house.add_child(wall, true)
				if kind == "window":
					var window := piece("Window_Wide_%s1" % shape)
					window.transform = wall.transform
					house.add_child(window, true)
					if recipe.get("shutters", false):
						var shutters := piece("WindowShutters_Wide_%s_Open" % shape)
						shutters.transform = wall.transform
						house.add_child(shutters, true)
				elif kind == "door":
					var door := piece(door_model)
					door.transform = wall.transform
					door.position += wall.transform.basis.x * -0.56
					house.add_child(door, true)
		for corner in [Vector3(-half_w, y, half_d), Vector3(half_w, y, half_d), Vector3(half_w, y, -half_d), Vector3(-half_w, y, -half_d)]:
			var post := piece("Corner_Exterior_Wood")
			post.position = corner
			house.add_child(post, true)
	var top := storeys * STOREY
	var roof := piece(str(recipe["roof"]))
	roof.position = Vector3(0, top, 0)
	house.add_child(roof, true)
	if str(recipe.get("gable", "")) != "":
		for z in [half_d, -half_d]:
			var gable := piece(str(recipe["gable"]))
			gable.position = Vector3(0, top, z)
			gable.rotation.y = 0.0 if z > 0 else PI
			house.add_child(gable, true)
	if recipe.get("chimney", false):
		var chimney := piece("Prop_Chimney")
		chimney.position = Vector3(half_w - 1.0, top, -half_d + 1.5)
		house.add_child(chimney, true)
	return house
