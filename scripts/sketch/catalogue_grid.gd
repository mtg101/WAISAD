extends "res://scripts/sketch/sketch.gd"
# gdlint: disable=max-line-length
## Every catalogue entry built in a grid and named, to check by eye, in the painterly look.
## Two views, since a building dwarfs a bucket: --view=big (buildings, ground, structures) or
## --view=small (props and foliage). T and W change the time of day and the weather; see sketch.gd
## for screenshots.

const Catalogue = preload("res://scripts/spec/catalogue.gd")
const Builder = preload("res://scripts/build/builder.gd")

const BIG := ["building", "ground", "structure"]

var view := "big"


func build() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			view = arg.trim_prefix("--view=")
	_ground()
	var entries: Array = Catalogue.load_from()["assets"].filter(func(a): return BIG.has(a["kind"]) == (view == "big"))
	var spacing := 16.0 if view == "big" else 3.6
	var columns := 4 if view == "big" else 6
	for i in entries.size():
		var thing := Builder.make(entries[i])
		thing.position = Vector3((i % columns) * spacing, 0, -int(i / float(columns)) * spacing)
		add_child(thing)
		var label := Label3D.new()
		label.text = entries[i]["id"] + (" (stand-in)" if entries[i]["build"].has("stand_in") else "")
		label.font_size = 160 if view == "big" else 48
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = thing.position + Vector3(0, 0.3, spacing * 0.42)
		label.modulate = Color(1, 1, 0.85)
		label.outline_size = 12
		add_child(label)
	var rows := ceili(entries.size() / float(columns))
	var middle := Vector3((columns - 1) * spacing / 2.0, 0, -(rows - 1) * spacing / 2.0)
	var camera := Camera3D.new()
	camera.fov = 50
	add_child(camera)
	var back := spacing * (rows + 1.2)
	camera.look_at_from_position(middle + Vector3(0, back * 1.1, back * 0.75), middle + Vector3(0, 0, -spacing * 0.15))


func scene_name() -> String:
	return "catalogue_" + view


func _ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	ground.mesh = plane
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.36, 0.44, 0.22)
	ground.material_override = grass
	add_child(ground)
