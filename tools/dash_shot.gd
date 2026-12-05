extends SceneTree
## A screenshot of the testing dashboard, filled from a run log (the newest game run, or --log=),
## one picture per tab, to look at it without playing: reports/shots/dashboard/<tab>.png. Needs a
## window (Godot only draws in one): it opens, takes the pictures and closes.
##
##   godot --path . -s tools/dash_shot.gd [-- --log=logs/run_....jsonl]

const Dashboard = preload("res://scripts/dash/dashboard.gd")
const Trail = preload("res://scripts/game/trail.gd")
const OUT := "res://reports/shots/dashboard"


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var log_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--log="):
			log_path = arg.trim_prefix("--log=")
	if log_path == "":
		log_path = _newest_game_log()
	root.size = Vector2i(1360, 860)
	var dash := Dashboard.new()
	dash.position = Vector2i.ZERO
	root.add_child(dash)
	var lines := FileAccess.get_file_as_string(log_path).split("\n", false)
	var trail := []
	for text in lines:
		var line = JSON.parse_string(text)
		if line is Dictionary:
			dash.add(line)
			trail.append_array(Trail.lines(line))
	dash.trail = trail
	dash.show()
	dash.refresh()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var tabs: TabContainer = dash.find_children("*", "TabContainer", true, false)[0]
	for i in tabs.get_tab_count():
		tabs.current_tab = i
		for frame in 6:
			await process_frame
		var path := "%s/%d_%s.png" % [OUT, i, tabs.get_tab_title(i).to_lower()]
		dash.get_texture().get_image().save_png(path)
		print("Saved %s (%d lines of %s)" % [ProjectSettings.globalize_path(path), lines.size(), log_path.get_file()])
	quit()


func _newest_game_log() -> String:
	var folder := ProjectSettings.globalize_path("res://logs")
	var best := ""
	var best_time := 0
	for file in DirAccess.get_files_at(folder):
		if not file.begins_with("run_"):
			continue
		var path := folder.path_join(file)
		var text := FileAccess.get_file_as_string(path)
		if not text.contains("\"event\":\"sent\"") or text.contains("Bench"):
			continue
		var when := FileAccess.get_modified_time(path)
		if when > best_time:
			best_time = when
			best = path
	return best
