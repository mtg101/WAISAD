extends Node3D
# gdlint: disable=max-line-length
## M2's "done when": every catalogue entry built in a grid, named, so it can be checked by eye.
## Two views, since a building dwarfs a bucket: --view=big (buildings, ground, structures) or
## --view=small (props and foliage). Run with  -- --shot=<file.png>  to save a screenshot and quit.

const Catalogue = preload("res://scripts/spec/catalogue.gd")
const Builder = preload("res://scripts/build/builder.gd")

const BIG := ["building", "ground", "structure"]

var shot_path := ""
var view := "big"
var frames := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot_path = arg.trim_prefix("--shot=")
		elif arg.begins_with("--view="):
			view = arg.trim_prefix("--view=")
	_light()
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


func _process(_delta: float) -> void:
	if shot_path == "":
		return
	frames += 1
	if frames == 45:
		get_viewport().get_texture().get_image().save_png(shot_path)
		print("Saved %s" % shot_path)
		get_tree().quit()


func _light() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.55, 0.62, 0.7)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	environment.ambient_light_energy = 0.6
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-50, -35, 0)
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	ground.mesh = plane
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.36, 0.45, 0.28)
	ground.material_override = grass
	add_child(ground)
