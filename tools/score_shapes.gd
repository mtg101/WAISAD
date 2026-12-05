extends SceneTree
## Prints mesh_check.gd's measures for every shape in a folder, beside the verdicts by eye if there
## are any (verdicts.json), and what the checks say; --save also writes them to scores.json there.
## tools/mesh_try.py runs it on every try-out. Run headless:
##   godot --headless --path . --script res://tools/score_shapes.gd -- --dir=res://tests/data/shapes

const ObjMesh = preload("res://scripts/mesh/obj_mesh.gd")
const MeshCheck = preload("res://scripts/mesh/mesh_check.gd")


func _init() -> void:
	var folder := "res://tests/data/shapes"
	var save := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):
			folder = arg.trim_prefix("--dir=")
		save = save or arg == "--save"
	var scores := {}
	var passed := 0
	var verdicts := {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("verdicts.json")))
	if parsed is Dictionary:
		verdicts = parsed.get("verdicts", {})
	var names := Array(DirAccess.get_files_at(folder)).filter(func(f): return f.ends_with(".obj"))
	names.sort()
	print("%-16s %-5s %5s %6s %6s %6s %6s %6s %6s  %s" % ["shape", "eye", "faces", "pieces", "biggst", "float", "thin", "fill", "repeat", "checks"])
	for file in names:
		var name: String = file.get_basename()
		var found := MeshCheck.measure(ObjMesh.parse(FileAccess.get_file_as_string(folder.path_join(file))))
		var problems := MeshCheck.problems(found)
		found["problems"] = problems
		scores[name] = found
		passed += int(problems.is_empty())
		print("%-16s %-5s %5d %6d %6.2f %6.2f %6.2f %6.2f %6.2f  %s" % [name, verdicts.get(name, "?"), found["faces"], found["pieces"], found["biggest_piece"],
			found["floating"], found["thinnest"], found["fill"], found["repeats"], "; ".join(PackedStringArray(problems)) if not problems.is_empty() else "passes"])
	print("%d of %d pass the checks" % [passed, names.size()])
	if save:
		var file := FileAccess.open(folder.path_join("scores.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(scores, "  "))
	quit()
