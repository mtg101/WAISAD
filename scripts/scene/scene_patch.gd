extends RefCounted
## A thing's own ground (from draft 39: a garden round a cottage, a yard by an inn, a lawn round a
## chapel): a flat patch of it round the thing where it stands, just above the land, and a path from
## it to the way if the answer says one leads there. What it is stays the model's words;
## the drawer reads the answer and this only lays it out.

## How thick a patch is drawn, above the land; the most it reaches past the thing's sides; a path's width.
const THICK := 0.06
const MOST := 60.0
const PATH_WIDTH := 1.6
## The most copies of one thing given a patch each (a flock of 200 sheep with a field each would be wrong anyway).
const MOST_COPIES := 24
## How high a side way's top is: just under the way's own (the drawer lifts the way 0.08 m), so it reads as a road joining it.
const ON_WAY := 0.075


## A side way (from what's expected: a lane, a farm track joining the traveller's way): a flat strip
## from where it leaves the way, at `heading` (degrees, the way's own sense), `length_m` long.
static func side_way(start: Vector3, heading: float, length_m: float, width_m: float, paint: Material) -> MeshInstance3D:
	var h := deg_to_rad(heading)
	var run := Vector3(cos(h), 0.0, sin(h)) * clampf(length_m, 2.0, MOST * 4.0)
	var strip := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(run.length(), THICK, clampf(width_m, 0.5, 12.0))
	strip.mesh = box
	strip.material_override = paint
	strip.position = start + run * 0.5 + Vector3.UP * (ON_WAY - THICK * 0.5)  # its top just under the way's, where they meet
	strip.rotation.y = atan2(-run.z, run.x)
	strip.name = "SideWay"
	return strip


## One copy of many (a cottage of a village's five): a patch round it where it stands, out past its
## sides (size_m: width, depth, height) by reach_m.
static func disc_at(centre: Vector3, size: Vector3, reach_m: float) -> Vector4:
	return Vector4(centre.x, centre.y, centre.z, maxf(size.x, size.y) * 0.5 + clampf(reach_m, 0.0, MOST))


## A patch round a thing as (centre, radius): its middle where it stands, out past its sides by reach_m.
static func disc(round_thing: Node3D, reach_m: float) -> Vector4:
	var c: Vector3 = round_thing.get_meta("centre", round_thing.position)  # (a thing's group stays at the origin; its centre is kept)
	return Vector4(c.x, c.y, c.z, float(round_thing.get_meta("reach", 4.0)) * 0.5 + clampf(reach_m, 0.0, MOST))


## The patch, painted, and a path to `to` (a point on the way; null for none), painted.
static func build(thing_name: String, patch: Vector4, paint: Material, to: Variant, path_paint: Material) -> Node3D:
	var node := Node3D.new()
	node.name = "Patch_" + thing_name
	var centre := Vector3(patch.x, patch.y, patch.z)
	var flat := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = patch.w
	cylinder.bottom_radius = patch.w
	cylinder.height = THICK
	cylinder.radial_segments = 32
	flat.mesh = cylinder
	flat.material_override = paint
	flat.position = centre + Vector3.UP * THICK * 0.5
	node.add_child(flat)
	if to is Vector3:
		var run := Vector3((to as Vector3).x - centre.x, 0.0, (to as Vector3).z - centre.z)
		if run.length() > 0.5:
			var path := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(run.length(), THICK, PATH_WIDTH)
			path.mesh = box
			path.material_override = path_paint
			path.position = centre + run * 0.5 + Vector3.UP * THICK * 0.75
			path.rotation.y = atan2(-run.z, run.x)
			path.name = "Path"
			node.add_child(path)
	return node

