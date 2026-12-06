extends "res://scripts/sketch/sketch.gd"
# gdlint: disable=max-line-length
## A picture of a scene the storyteller designed (M11's "make anything" try-out, tools/compose_try.py):
## MadeScene builds it, in its time of day and weather, seen from above the road, the narration
## written at the top.
##
## After  --:  --file=<design.json>
##              --clear     in clear daylight, whatever the scene's look (to judge the shapes)
##              --hero      only the first thing, alone, framed close

const MadeScene = preload("res://scripts/make/made_scene.gd")


func build() -> void:
	var path := ""
	var clear := false
	var hero := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--file="):
			path = arg.trim_prefix("--file=")
		clear = clear or arg == "--clear"
		hero = hero or arg == "--hero"
	var made = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not made is Dictionary:
		push_error("No design at %s" % path)
		return
	var scene: Dictionary = made["scene"]
	var time := str(scene.get("time_of_day", "day"))
	if clear:
		atmosphere.set_state("day", "clear", 0.0)
	else:
		atmosphere.set_state("dusk" if time == "dawn" else time, str(scene.get("weather", "clear")), 0.0)
	var view := MadeScene.new()
	add_child(view)
	var framed := view.show_made(made, hero)
	var reach: float = framed["reach"]
	var camera := Camera3D.new()
	camera.fov = 55
	camera.far = 2000
	add_child(camera)
	var look: Vector3 = framed["middle"]
	if hero:
		camera.look_at_from_position(look + Vector3(reach * 0.9, reach * 0.25, reach * 1.1), look)
	else:
		camera.look_at_from_position(look + Vector3(reach * 0.15, reach * 0.45, reach * 1.25), look)
	_caption(str(made.get("narration", "")))


func scene_name() -> String:
	return "compose"


func _caption(text: String) -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.text = text
	label.position = Vector2(20, 14)
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 8)
	layer.add_child(label)
