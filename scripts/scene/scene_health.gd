extends Node
## How the game holds up as a journey grows (plan: building the long run; golden rule 7, measure,
## don't guess): once a minute, the run log gets `health`: the game's memory, the video memory it's
## using, the frame rate, how many objects and nodes there are (and orphans: made and never freed),
## how many narrations are told, scenes kept, the save's size and the made things on disk. Nothing
## more is done with it here: tools/long_run.py reads it beside the graphics card's own figures and
## calls out anything that only climbs. A child of the game; cheap enough for every play.

const RunLog = preload("res://scripts/util/run_log.gd")

## Seconds between each `health` line (a test sets it shorter).
static var every := 60.0

var game: Node
var _since := 0.0


func _ready() -> void:
	game = get_parent()


func _process(delta: float) -> void:
	_since += delta / maxf(Engine.time_scale, 0.001)  # real seconds, at any autoplay speed
	if _since < every:
		return
	_since = 0.0
	RunLog.write("health", now())


## The figures as they are this moment.
func now() -> Dictionary:
	var mb := func(bytes: float) -> float: return snappedf(bytes / 1048576.0, 0.1)
	var out := {
		"memory_mb": mb.call(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"video_mb": mb.call(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		"texture_mb": mb.call(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
		"fps": Engine.get_frames_per_second(),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
	}
	var story = game.get("story") if game != null else null
	out["told"] = story.entries.size() if story != null else 0
	var ride = game.get("ride") if game != null else null
	out["scenes"] = ride.scenes.size() if ride != null else 0
	var world = game.get("world") if game != null else null
	out["save_kb"] = snappedf(_size(str(world.file)) / 1024.0, 0.1) if world != null and str(world.file) != "" else 0.0
	var made := _folder("user://made")
	out["made_files"] = made[0]
	out["made_mb"] = mb.call(made[1])
	return out


static func _size(path: String) -> float:
	var f := FileAccess.open(path, FileAccess.READ)
	return float(f.get_length()) if f != null else 0.0


## [how many files, their bytes] in a folder (not its folders).
static func _folder(path: String) -> Array:
	if not DirAccess.dir_exists_absolute(path):
		return [0, 0.0]
	var files := DirAccess.get_files_at(path)
	var total := 0.0
	for named in files:
		total += _size(path.path_join(named))
	return [files.size(), total]
