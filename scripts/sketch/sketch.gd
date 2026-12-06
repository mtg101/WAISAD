extends Node3D
# gdlint: disable=max-line-length
## What the sketch scenes share: the atmosphere (time of day and weather) and the painterly look
## over whatever the scene builds in build(). In a window, T changes the time of day and W the
## weather, smoothly.
##
## After  --  on Godot's command line (tools/shot.py passes these):
##   --time=dusk --weather=rain   start in that look
##   --sky=rainbow,aurora         sights in the sky (sky_sights.gd), where they can be seen
##   --shot=<file.png>            save one screenshot and quit
##   --looks=<folder>             save all 9 looks (time × weather), then a sheet of them, and quit

const Atmosphere = preload("res://scripts/look/atmosphere.gd")
const Painterly = preload("res://scripts/look/painterly.gd")

## Frames to wait before a screenshot, and after each change of look (fog and rain settle).
const SETTLE_FRAMES := 40

var atmosphere: Atmosphere
var shot_path := ""
var looks_dir := ""
var _hint: Label
var _frames := 0
var _looks_left: Array = []
var _looks_saved: Array = []


func _ready() -> void:
	atmosphere = Atmosphere.new()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot_path = arg.trim_prefix("--shot=")
		elif arg.begins_with("--looks="):
			looks_dir = arg.trim_prefix("--looks=")
		elif arg.begins_with("--time="):
			atmosphere.time_of_day = arg.trim_prefix("--time=")
		elif arg.begins_with("--weather="):
			atmosphere.weather = arg.trim_prefix("--weather=")
		elif arg.begins_with("--sky="):
			atmosphere.sights = Array(arg.trim_prefix("--sky=").split(",", false))
	add_child(atmosphere)
	build()
	Painterly.paint(self)
	if looks_dir != "":
		for time in Atmosphere.TIMES_OF_DAY:
			for sky in Atmosphere.WEATHERS:
				_looks_left.append([time, sky])
		atmosphere.set_state(_looks_left[0][0], _looks_left[0][1], 0.0)
	elif shot_path == "":
		_show_hint()


## The scene's own things (overridden by each sketch).
func build() -> void:
	pass


## False while the scene is still getting ready (a place waiting for the model).
func ready_to_shoot() -> bool:
	return true


## The name of the scene's file (for screenshot names).
func scene_name() -> String:
	return scene_file_path.get_file().get_basename()


func _process(_delta: float) -> void:
	if shot_path == "" and looks_dir == "":
		return
	_frames += 1
	if _frames < SETTLE_FRAMES or not ready_to_shoot():
		return
	_frames = 0
	if shot_path != "":
		_save(shot_path)
		get_tree().quit()
		return
	var done: Array = _looks_left.pop_front()
	var path := "%s/%s_%s_%s.png" % [looks_dir, scene_name(), done[0], done[1]]
	_save(path)
	_looks_saved.append(path)
	if _looks_left.is_empty():
		_save_sheet()
		get_tree().quit()
		return
	atmosphere.set_state(_looks_left[0][0], _looks_left[0][1], 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var times: Array = Atmosphere.TIMES_OF_DAY
	var skies: Array = Atmosphere.WEATHERS
	if event.keycode == KEY_T:
		atmosphere.set_state(times[(times.find(atmosphere.time_of_day) + 1) % times.size()], atmosphere.weather, 3.0)
	elif event.keycode == KEY_W:
		atmosphere.set_state(atmosphere.time_of_day, skies[(skies.find(atmosphere.weather) + 1) % skies.size()], 3.0)
	else:
		return
	if _hint != null:
		_hint.text = _hint_text()


func _save(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	get_viewport().get_texture().get_image().save_png(path)
	print("Saved %s" % path)


## All 9 looks on one sheet: a row per time of day (day, dusk, night), a column per weather
## (clear, rain, fog), each a third of the size.
func _save_sheet() -> void:
	var first := Image.load_from_file(_looks_saved[0])
	# A row for each time of day, a column for each weather.
	var columns: int = Atmosphere.WEATHERS.size()
	var rows: int = Atmosphere.TIMES_OF_DAY.size()
	var w := int(first.get_width() / float(columns))
	var h := int(first.get_height() / float(columns))
	var sheet := Image.create(w * columns, h * rows, false, first.get_format())
	for i in _looks_saved.size():
		var tile := Image.load_from_file(_looks_saved[i])
		tile.convert(first.get_format())
		tile.resize(w, h, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(tile, Rect2i(0, 0, w, h), Vector2i((i % columns) * w, int(i / float(columns)) * h))
	var path := "%s/%s_looks.png" % [looks_dir, scene_name()]
	sheet.save_png(path)
	print("Saved %s" % path)


func _show_hint() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hint = Label.new()
	_hint.position = Vector2(16, 12)
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.text = _hint_text()
	layer.add_child(_hint)


func _hint_text() -> String:
	return "T: time of day (%s)    W: weather (%s)" % [atmosphere.time_of_day, atmosphere.weather]
