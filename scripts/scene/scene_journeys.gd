extends Control
# gdlint: disable=max-line-length
## Journeys, each its own save (SceneWorld's file) in FOLDER: at the start of a play, carry on one
## (shown by its last place and when it was last played, newest first) or begin a new one; an old
## one's deleted from the list, asked again first. The storyteller loads meanwhile (a warm-up started
## before the choice), so choosing adds no wait. Not asked when nothing's kept (tests, --say,
## --shots, autoplay), unless --journey says which: new, last, or a journey's last place.
##
##   var file := await SceneJourneys.choose(game, played)   # the journey's file ("" keeps nothing)
##
## The one save of before (user://scene_world.json) becomes the first journey. Logged: `journey`.

signal picked(file: String)

const RunLog = preload("res://scripts/util/run_log.gd")
const SceneWorld = preload("res://scripts/scene/scene_world.gd")

## Where journeys are kept (tests their own), and the old single save, moved in once.
static var folder := "user://journeys"
static var old_save := "user://scene_world.json"


var _list := VBoxContainer.new()
var _asking := ""


## The journey to play: --journey's, or the player's choice (shown over the game while the
## storyteller loads), or "" when nothing's kept.
static func choose(game: Node, played: bool) -> String:
	var said := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--journey="):
			said = arg.trim_prefix("--journey=")
	if said != "":
		var named := by_name(said)
		RunLog.write("journey", {"file": named, "asked": said})
		return named
	if not played:
		return ""
	var warm: Node = game._ollama()  # the storyteller loads while they choose (Ollama keeps it loaded)
	game.add_child(warm)
	warm.warm_up()
	var picker: Control = load("res://scripts/scene/scene_journeys.gd").new()
	var layer := CanvasLayer.new()
	layer.layer = 5
	layer.add_child(picker)
	game.add_child(layer)
	var file: String = await picker.picked
	layer.queue_free()
	warm.queue_free()
	RunLog.write("journey", {"file": file, "chosen": true})
	return file


## The journeys kept, newest played first: [{"file", "last": its last place, "when": "20 Dec 21:30", "told": narrations kept}].
static func journeys() -> Array:
	_move_old_save()
	var out := []
	for entry in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		if not entry.ends_with(".json"):
			continue
		var file := folder.path_join(entry)
		var world: RefCounted = SceneWorld.open(file)
		var stamp := FileAccess.get_modified_time(file)
		out.append({"file": file, "last": str(world.data["last"]), "when": Time.get_datetime_string_from_unix_time(stamp, true).substr(0, 16),
			"stamp": stamp, "told": world.data["story"].size()})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["stamp"] > b["stamp"])
	return out


## A new journey's file (nothing in it yet: saved once something's told).
static func new_journey() -> String:
	DirAccess.make_dir_recursive_absolute(folder)
	return folder.path_join("journey_%s.json" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_"))


## --journey's file: "new", "last" (the newest played, else new), or a journey by its last place.
static func by_name(said: String) -> String:
	var kept := journeys()
	if said == "last":
		return kept[0]["file"] if not kept.is_empty() else new_journey()
	for each in kept:
		if SceneWorld.key_of(str(each["last"])) == SceneWorld.key_of(said):
			return each["file"]
	return new_journey()


static func delete(file: String) -> void:
	if FileAccess.file_exists(file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	RunLog.write("journey_deleted", {"file": file})


## The one save of before: the first journey.
static func _move_old_save() -> void:
	if old_save == "" or not FileAccess.file_exists(old_save):
		return
	DirAccess.make_dir_recursive_absolute(folder)
	DirAccess.rename_absolute(ProjectSettings.globalize_path(old_save), ProjectSettings.globalize_path(folder.path_join("journey_first.json")))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.05, 0.07, 0.92)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	centre.add_child(column)
	var title := Label.new()
	title.text = "When All Is Said and Done"
	title.add_theme_font_size_override("font_size", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var hint := Label.new()
	hint.text = "Carry on a journey, or begin a new one. (The storyteller's getting ready meanwhile.)"
	hint.modulate = Color(0.8, 0.8, 0.78)
	column.add_child(hint)
	_list.add_theme_constant_override("separation", 8)
	column.add_child(_list)
	_fill()


## The list: a new journey first, then each kept one with its delete button.
func _fill() -> void:
	for child in _list.get_children():
		child.queue_free()
	var fresh := _button("Begin a new journey", func() -> void: picked.emit(new_journey()))
	_list.add_child(fresh)
	for each in journeys():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var file: String = each["file"]
		var where := str(each["last"]) if str(each["last"]) != "" else "on the road"
		var go := _button("Carry on from %s  (%s, %d told)" % [where, each["when"], each["told"]], func() -> void: picked.emit(file))
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(go)
		var gone := _button("Delete" if _asking != file else "Delete for good?", func() -> void: _delete_pressed(file))
		row.add_child(gone)
		_list.add_child(row)
	fresh.call_deferred("grab_focus")  # the pad and the keys move through the list


## Deleting asks again first: a second press deletes.
func _delete_pressed(file: String) -> void:
	if _asking == file:
		delete(file)
		_asking = ""
	else:
		_asking = file
	_fill()


static func _button(words: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.add_theme_font_size_override("font_size", 20)
	button.custom_minimum_size = Vector2(0, 44)
	button.pressed.connect(on_press)
	return button
