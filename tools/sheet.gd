extends SceneTree
## Puts pictures on one sheet, in rows, each made smaller (for looking through a try-out's
## pictures at once). Headless:
##   godot --headless --path . --script res://tools/sheet.gd -- --out=<sheet.png> --columns=2 a.png b.png ...

const Bench = preload("res://scripts/bench/bench.gd")
const WIDTH := 800


func _initialize() -> void:
	var args := Bench._args()
	var files: Array = Array(OS.get_cmdline_user_args()).filter(func(a): return not str(a).begins_with("--"))
	var columns := int(args.get("columns", 2))
	if files.is_empty():
		quit(1)
		return
	var first := Image.load_from_file(files[0])
	var height := int(WIDTH * first.get_height() / float(first.get_width()))
	var rows := ceili(files.size() / float(columns))
	var sheet := Image.create(WIDTH * columns, height * rows, false, Image.FORMAT_RGB8)
	for i in files.size():
		var tile := Image.load_from_file(files[i])
		tile.convert(Image.FORMAT_RGB8)
		tile.resize(WIDTH, height, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(tile, Rect2i(0, 0, WIDTH, height), Vector2i((i % columns) * WIDTH, int(i / float(columns)) * height))
	sheet.save_png(str(args.get("out", "sheet.png")))
	print("Saved %s" % args.get("out", "sheet.png"))
	quit(0)
