extends "res://scripts/sketch/sketch.gd"
# gdlint: disable=max-line-length
## The shapes LLaMA-Mesh made in the try-out (M9, tools/mesh_try.py), in a grid on the grass, in
## the painterly look, each named with how long it took and how many faces it has. Each is 2.4 m
## at its biggest, so they can be compared; a kit cottage stands at the back for scale.
##
## After  --:  --dir=<folder>   where the try-out left its OBJs and summary.json
##              --page=<n>       close up: only the nth four (from 1), in a row

const ObjMesh = preload("res://scripts/mesh/obj_mesh.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const Builder = preload("res://scripts/build/builder.gd")

const SPACING := 4.5
const COLUMNS := 6

var folder := ""
var page := 0


func build() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):
			folder = arg.trim_prefix("--dir=")
		elif arg.begins_with("--page="):
			page = int(arg.trim_prefix("--page="))
	_ground()
	var summary := {}
	var text := FileAccess.get_file_as_string(folder.path_join("summary.json"))
	var parsed = JSON.parse_string(text)
	if parsed is Dictionary:
		summary = parsed
	var runs: Array = summary.get("runs", [])
	runs = runs.filter(func(r): return r.get("file", "") != "")
	var per_row := COLUMNS
	if page > 0:
		runs = runs.slice((page - 1) * 4, page * 4)
		per_row = 4
	for i in runs.size():
		var run: Dictionary = runs[i]
		var shape := ObjMesh.parse(FileAccess.get_file_as_string(folder.path_join(str(run["file"]))))
		var at := Vector3((i % per_row) * SPACING, 0, -int(i / float(per_row)) * SPACING)
		if not (shape["faces"] as Array).is_empty():
			var thing := MeshInstance3D.new()
			thing.mesh = ObjMesh.to_mesh(shape, 2.4)
			thing.position = at
			thing.rotation.y = -0.5
			add_child(thing)
		var label := Label3D.new()
		label.text = "%s\n%.0f s, %d faces" % [run["thing"], float(run["seconds"]), (shape["faces"] as Array).size()]
		label.font_size = 64 if page == 0 else 40
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = at + Vector3(0, 0.2, SPACING * (0.4 if page == 0 else 0.3))
		label.modulate = Color(1, 1, 0.85)
		label.outline_size = 12
		add_child(label)
	var rows := maxi(1, ceili(runs.size() / float(per_row)))
	var columns := clampi(runs.size(), 1, per_row)
	var middle := Vector3((columns - 1) * SPACING / 2.0, 0, -(rows - 1) * SPACING / 2.0)
	var cottage := Builder.make(Catalogue.find(Catalogue.load_from(), "building_cottage"))
	cottage.position = Vector3(columns * SPACING + 3.0, 0, -(rows - 1) * SPACING)
	add_child(cottage)
	var camera := Camera3D.new()
	camera.fov = 50
	add_child(camera)
	var back := SPACING * (rows + 1.6) if page == 0 else 9.0
	camera.look_at_from_position(middle + Vector3(0, back * 0.5, back), middle + Vector3(0, 1.0, -SPACING * 0.2))


func scene_name() -> String:
	return "shapes"


func _ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	ground.mesh = plane
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.36, 0.44, 0.22)
	ground.material_override = grass
	add_child(ground)
