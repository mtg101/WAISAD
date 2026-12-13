extends SceneTree
# gdlint: disable=max-line-length
## Pictures of scenes from the language (tools/scene_try.py): for each <id>.json in a folder (the
## language's answer, each thing's design, the narration), SceneDrawer draws it and its picture is
## saved beside it as <id>.png, without the words (so the AI eye can't read them; scene_try.py's
## index.md puts each beside its words for people). Needs a window: rendering doesn't work headless.
##   godot --path . --script res://tools/scene_shots.gd -- --dir=<folder> [--only=a,b]

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const Bench = preload("res://scripts/bench/bench.gd")


func _initialize() -> void:
	var worker := Node.new()
	root.add_child(worker)
	_run.call_deferred(worker)


func _run(worker: Node) -> void:
	var args := Bench._args()
	var folder := str(args.get("dir", ""))
	var only: Array = str(args.get("only", "")).split(",", false)
	var files := DirAccess.get_files_at(folder)
	var made := 0
	for name in files:
		if not name.ends_with(".json") or (not only.is_empty() and not only.has(name.get_basename())):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(name)))
		if not data is Dictionary:
			continue
		var scene := SceneDrawer.draw(data.get("answer", {}), data.get("designs", {}), 1)
		worker.add_child(scene)
		var camera := Camera3D.new()
		camera.fov = SceneDrawer.FOV
		camera.far = 8000
		scene.add_child(camera)
		camera.look_at_from_position(scene.get_meta("camera_at"), scene.get_meta("look_at"))
		camera.make_current()
		for k in 8:
			await process_frame
		var plain := root.get_texture().get_image()
		plain.save_png(folder.path_join(name.get_basename() + ".png"))
		scene.queue_free()
		await process_frame
		made += 1
		print("Saved %s" % name.get_basename())
	print("Pictures: %d" % made)
	quit(0)

