extends "res://scripts/mesh/shape_maker.gd"
## A stand-in for LLaMA-Mesh, so shapes are made without a graphics card (tests, the fake AI):
## the try-outs' real shapes when there are some for the thing (tests/data/shapes: the 6-bit run's
## first, try by try), else a plain box. Tests can give each thing its replies.

const SHAPES := "res://tests/data/shapes"
## The corners of a box with a smaller one on top: what's made for a thing with no shape on file.
const BOX_CORNERS := "v 0 0 0\nv 1 0 0\nv 1 0 1\nv 0 0 1\nv 0 1.5 0\nv 1 1.5 0\nv 1 1.5 1\nv 0 1.5 1\n" \
	+ "v 0.2 1.5 0.2\nv 0.8 1.5 0.2\nv 0.8 1.5 0.8\nv 0.2 1.5 0.8\nv 0.2 2 0.2\nv 0.8 2 0.2\nv 0.8 2 0.8\nv 0.2 2 0.8\n"
## Each box's six sides, as corner numbers from 1.
const BOX_SIDES := [[1, 2, 3, 4], [5, 6, 7, 8], [1, 2, 6, 5], [2, 3, 7, 6], [3, 4, 8, 7], [4, 1, 5, 8]]


## {thing: [reply texts, one per try]}; a thing not here gets the try-outs' shapes or the box.
var replies := {}
## How long a shape takes.
var seconds := 0.0
## Every thing asked for, in order.
var asked := []
var _tries := {}
var _stopped := false


## The box as text, in triangles (24 of them: enough to pass the checks).
static func box() -> String:
	var out := BOX_CORNERS
	for first in [0, 8]:
		for side in BOX_SIDES:
			var c: Array = side.map(func(i): return i + first)
			out += "f %d %d %d\nf %d %d %d\n" % [c[0], c[1], c[2], c[0], c[2], c[3]]
	return out


func describe() -> String:
	return "fake shapes"


func make(thing: String) -> Dictionary:
	asked.append(thing)
	_stopped = false
	var n := int(_tries.get(thing, 0))
	_tries[thing] = n + 1
	if seconds > 0.0:
		await get_tree().create_timer(seconds).timeout
	else:
		await get_tree().process_frame
	if _stopped:
		return {"ok": false, "text": "", "error": "stopped", "ms": 0}
	if replies.has(thing):
		var given: Array = replies[thing]
		return {"ok": true, "text": str(given[mini(n, given.size() - 1)]), "error": "", "ms": int(seconds * 1000)}
	var stem := thing.trim_prefix("a ").trim_prefix("an ").replace(" ", "_")
	for file in ["q6_%s_%d.obj" % [stem, n + 1], "%s_%d.obj" % [stem, n + 1]]:
		if FileAccess.file_exists(SHAPES.path_join(file)):
			return {"ok": true, "text": FileAccess.get_file_as_string(SHAPES.path_join(file)), "error": "", "ms": int(seconds * 1000)}
	return {"ok": true, "text": box(), "error": "", "ms": int(seconds * 1000)}


func warm_up() -> Dictionary:
	await get_tree().process_frame
	return {"ok": true, "error": ""}


func stop() -> void:
	_stopped = true
