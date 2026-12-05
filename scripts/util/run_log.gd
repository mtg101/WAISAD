extends RefCounted
## The run log: one JSON object per line, one file per run, so a log alone shows what happened
## (narration, the AI's raw reply, the spec, timings, and later every placement).
##
## Written to logs/ in the project when running from the editor or the tests (gitignored), or to
## the user folder in an exported game.

## Where the log files go. Tests point this somewhere of their own.
static var folder := ""
## This run's file name; made at the first write.
static var _file_name := ""
## Called with each line as it's written (the game's F1 trail): on the main thread, even when the
## line was written on a worker thread.
static var watchers: Array[Callable] = []


static func log_folder() -> String:
	if folder != "":
		return folder
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://logs")
	return OS.get_user_data_dir().path_join("logs")


## This run's log file (whether or not anything's been written yet).
static func path() -> String:
	if _file_name == "":
		_file_name = "run_%s.jsonl" % Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	return log_folder().path_join(_file_name)


## Starts a new file at the next write (tests, or a new world).
static func new_file() -> void:
	_file_name = ""


## Adds one line: {"t": time, "event": event, "at_ms": milliseconds since the game started
## (for timings finer than t's seconds: the dashboard's), ...data}.
static func write(event: String, data: Dictionary = {}) -> void:
	var line := {"t": Time.get_datetime_string_from_system(false, true), "event": event, "at_ms": Time.get_ticks_msec()}
	line.merge(data)
	watchers = watchers.filter(func(w: Callable) -> bool: return w.is_valid())
	for watcher in watchers:
		if OS.get_thread_caller_id() == OS.get_main_thread_id():
			watcher.call(line)
		else:
			watcher.call_deferred(line)
	DirAccess.make_dir_recursive_absolute(log_folder())
	var file_path := path()
	var file := FileAccess.open(file_path, FileAccess.READ_WRITE if FileAccess.file_exists(file_path) else FileAccess.WRITE)
	if file == null:
		push_warning("Couldn't write the run log at %s (error %d)" % [file_path, FileAccess.get_open_error()])
		return
	file.seek_end()
	file.store_line(JSON.stringify(line, "", false))
	file.close()


## Every line of this run's log, parsed (for tests and tools).
static func read_all() -> Array:
	var out := []
	if not FileAccess.file_exists(path()):
		return out
	for text in FileAccess.get_file_as_string(path()).split("\n", false):
		var parsed = JSON.parse_string(text)
		if parsed is Dictionary:
			out.append(parsed)
	return out
