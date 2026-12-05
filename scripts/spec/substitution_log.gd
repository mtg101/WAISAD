extends RefCounted
## Every substitution ("asked for a tent, used the market stall"), kept across runs in
## logs/substitutions.jsonl: the list of assets to add next. tools/file_asset_requests.py turns it
## into asset-wanted issues.

const RunLog = preload("res://scripts/util/run_log.gd")
const FILE := "substitutions.jsonl"


static func path() -> String:
	return RunLog.log_folder().path_join(FILE)


## Adds one line per substitution: {"t", "asked", "used", "how", "narration", "backend"}, and
## "nearest" and "closeness" for something the kit hasn't got that was matched by meaning.
static func write(substitutions: Array, narration: String, backend: String) -> void:
	if substitutions.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(RunLog.log_folder())
	var file_path := path()
	var file := FileAccess.open(file_path, FileAccess.READ_WRITE if FileAccess.file_exists(file_path) else FileAccess.WRITE)
	if file == null:
		push_warning("Couldn't write the substitution log at %s" % file_path)
		return
	file.seek_end()
	for sub in substitutions:
		var line := {
			"t": Time.get_datetime_string_from_system(false, true),
			"asked": sub.get("asked", ""),
			"used": sub.get("used", ""),
			"how": sub.get("how", "declared"),
			"narration": narration,
			"backend": backend,
		}
		if sub.has("nearest"):
			line["nearest"] = sub["nearest"]
			line["closeness"] = sub["closeness"]
		file.store_line(JSON.stringify(line, "", false))
	file.close()


static func read_all() -> Array:
	var out := []
	if not FileAccess.file_exists(path()):
		return out
	for text in FileAccess.get_file_as_string(path()).split("\n", false):
		var parsed = JSON.parse_string(text)
		if parsed is Dictionary:
			out.append(parsed)
	return out
