extends Node
# gdlint: disable=max-line-length
## Things made from pictures, in the game (the plan's "Things made from pictures"): for a thing the storyteller has named, it
## writes a picture's prompt (`picture_prompt`, asked while the storyteller's free), a local image
## model paints it (FLUX.2 Klein 4B in ComfyUI, it and its text encoder at 4 bits through ComfyUI-GGUF, kept loaded between pictures: ComfyUI keeps 3 GB of the card spare) and TripoSR turns it into a shape
## (tools/made/shape_server.py, on the card at half precision), saved as a .glb. The scene drawer draws a design's
## `made` shape in place of its parts. Made shapes are kept (user://made/kept.json) and found again
## by their words. Untuned: what a thing looks like is entirely the AI's.
##
## ComfyUI and the shape server are started with no window if they aren't already answering, and
## stopped when the game ends. The asking is tools/made_try.py's (PROMPT_ASK), word for word.
##
##   var prompt := await maker.picture_prompt(backend, words, about, narration)   # "" if stopped or failed
##   var glb := await maker.paint_and_shape(words, prompt)                        # "" if it failed
##   var png := await maker.paint_tile(words)   # a ground's own words painted as a repeating tile (kept in tiles); "" if it failed

## ComfyUI and the shape server are up (or couldn't be started: broken says why).
signal got_ready

const RunLog = preload("res://scripts/util/run_log.gd")

const PROMPT_ASK := """A game builds a 3D world from what a player narrates. Each thing in it is made by painting a picture of it with an image model, then turning the picture into a 3D model. Write the image model's prompt for this one thing.

The thing: %s
%s
It's in this scene: "%s"

The picture must show the whole thing on its own, nothing cut off, seen at eye level from its front three-quarters, facing half-way between the viewer and the viewer's left, so its front and its left side both show (the camera level with the thing's middle, not looking down on it), in soft even light, on a flat background of one bright colour that's nowhere on the thing, so it can be cut out cleanly (name the colour): no ground under it, no shadow, no other things, no text. Say plainly what it looks like as it is in this scene: its shape and parts, what it's made of, its colours. One short paragraph, in "prompt"."""
## The picture's one view, the front three-quarters facing the viewer's left (tools/facing_try.py: about 14
## of 16 painted so, against a different view nearly every time asked "from a little to one side"), so TripoSR's
## shape, which faces as the picture did, is turned this far about its up to face the game's +x (checked on
## 8 shapes from 4 sides, reports/maker_try/triposr_turned/sheet.png).
const VIEW_TURN_DEG := 45.0
## A ground's tile: its own words (the storyteller's, "wet meadow grass") in a frame that makes a texture; tools/ground_try.py's, word for word.
const TILE_ASK := "A seamless tileable texture of %s, seen from directly above, filling the whole frame edge to edge. Flat, even daylight with no shadows, no horizon, no sky, no objects standing on it, no border, no text. Photographic, detailed."
const COMFY := "http://127.0.0.1:8188"
const SHAPES := "http://127.0.0.1:8199"
const WORKFLOW := "res://tools/made/klein_api.json"
const COMFY_PATH := "res://tools/comfyui_path.txt"
const SHAPE_SERVER := "res://tools/made/shape_server.py"
const SHAPE_PYTHON := "res://.venv-3d/Scripts/python.exe"
const NODES := "res://tools/made/comfy_nodes/waisad_nodes"
## KTBT's switches for ComfyUI beside Ollama on a 12 GB card (KTBT's portrait_maker.gd says why), with 3 GB kept
## spare, and each model moved off the card once used (--disable-smart-memory): the image model and its text encoder
## (4 bits: klein_api.json) take turns, so the shape-maker fits on the card too (painting peaks about 3.4 GB, not 6).
const COMFY_SWITCHES := ["--disable-dynamic-vram", "--disable-pinned-memory", "--reserve-vram", "3.0", "--cache-lru", "150", "--disable-smart-memory"]
## How long ComfyUI or the shape server may take to start.
const START_SECONDS := 180

## The fake: a made shape is the test post, after this long.
static var fake_seconds := 0.2
## Where made shapes are kept for the fake AI (tests set their own), so it never adds to the real ones in user://made.
static var fake_folder := "user://made_fake"

var fake := false
## Where made shapes and kept.json are: user://made, or fake_folder for the fake AI.
var folder := ""
## A shape's being painted or made (one at a time), and the words of the one being made.
var busy := false
var making := ""
## {words: .glb path}: every shape made, kept between runs.
var kept := {}
## {words: design}: every thing's design (its parts, as the storyteller shaped it), kept between runs,
## so a thing shaped in an earlier play is drawn at once, not shaped again (Russell, 22 Dec).
var shapes := {}
## {words: .png path}: every ground tile painted, kept between runs.
var tiles := {}
## {words: times done over} (redone.json): each do-over's picture and shapes are files of their own,
## so the old shape stays drawn till the new one's made, and nothing loaded is overwritten.
var redone := {}
## Tiles and things waiting for the painter: they take turns (a tile, then a thing, then a tile), so
## neither holds the other back for long; with only one kind waiting, it goes.
var tiles_waiting := 0
var things_waiting := 0
## Why making can't go on ("" while it can): ComfyUI or the shape server wouldn't start.
var broken := ""

var _started: Array = []
var _getting_ready := false
var _last_was_tile := false


func _ready() -> void:
	if folder == "":
		folder = fake_folder if fake else "user://made"
	DirAccess.make_dir_recursive_absolute(folder)
	if not fake:
		_stop_leftovers()
	kept = _kept_list("kept.json")
	tiles = _kept_list("tiles.json")
	var saved = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("designs.json"))) if FileAccess.file_exists(folder.path_join("designs.json")) else null
	shapes = saved if saved is Dictionary else {}
	var done_over = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("redone.json"))) if FileAccess.file_exists(folder.path_join("redone.json")) else null
	redone = done_over if done_over is Dictionary else {}


func _kept_list(file: String) -> Dictionary:
	var out := {}
	var saved = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(file))) if FileAccess.file_exists(folder.path_join(file)) else null
	if saved is Dictionary:
		for words in saved:
			if FileAccess.file_exists(str(saved[words])):
				out[words] = str(saved[words])
	return out


## kept.json written again (a thing made whole now comes whole: scene_whole.gd).
func keep_kept() -> void:
	_keep("kept.json", kept)


## A design kept (designs.json written again); and {words: the design with the kept one under it} (what
## it has already, made or a stand-in, stays), or {} if none was kept.
func keep_design(words: String, design: Dictionary) -> void:
	shapes[words] = design
	_keep("designs.json", shapes)


func kept_design(words: String, design: Dictionary) -> Dictionary:
	return {words: design.merged(shapes[words])} if shapes.has(words) else {}


func _keep(file: String, list: Dictionary) -> void:
	var out := FileAccess.open(folder.path_join(file), FileAccess.WRITE)
	out.store_string(JSON.stringify(list, " "))
	out.close()


func _exit_tree() -> void:
	for pid in _started:
		OS.kill(pid)
	if not _started.is_empty() and FileAccess.file_exists(folder.path_join("started.json")):
		DirAccess.remove_absolute(folder.path_join("started.json"))


## What a game that crashed left running (ComfyUI, the shape server), stopped: only processes this
## game started (their ids kept in started.json) and still running that program, never another's.
func _stop_leftovers() -> void:
	var listed = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("started.json"))) if FileAccess.file_exists(folder.path_join("started.json")) else null
	if not listed is Array:
		return
	for pid in listed:
		var script := "Get-CimInstance Win32_Process -Filter 'ProcessId=%d' | Where-Object { $_.CommandLine -like '*ComfyUI*main.py*' -or $_.CommandLine -like '*shape_server.py*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force; 'stopped' }" % int(pid)
		var said := []
		OS.execute("powershell", ["-NoProfile", "-Command", script], said)
		RunLog.write("made_leftover", {"pid": int(pid), "stopped": "stopped" in str(said)})
	DirAccess.remove_absolute(folder.path_join("started.json"))


static func prompt_schema() -> Dictionary:
	return {"title": "picture prompt", "type": "object", "properties": {"prompt": {"type": "string"}}, "required": ["prompt"]}


static func asking(words: String, about: String, narration: String) -> String:
	return PROMPT_ASK % [words, about, narration]


## The storyteller writes the picture's prompt: "" if it was stopped (asked again later) or failed.
func picture_prompt(backend: Node, words: String, about: String, narration: String) -> String:
	var reply: Dictionary = await backend.ask_json([{"role": "user", "content": asking(words, about, narration)}], prompt_schema())  # list-check: not content (the chat's keys)
	var parsed = JSON.parse_string(str(reply.get("text", ""))) if reply.get("ok", false) else null
	var prompt := str(parsed.get("prompt", "")).strip_edges() if parsed is Dictionary else ""
	RunLog.write("picture_prompt", {"what": words, "ms": int(reply.get("ms", 0)), "prompt": prompt, "error": str(reply.get("error", ""))})
	return prompt


## The picture painted and made into a shape: the .glb's path, or "" if it failed.
func paint_and_shape(words: String, prompt: String) -> String:
	things_waiting += 1
	while busy or (tiles_waiting > 0 and not _last_was_tile):  # one picture at a time, taking turns with tiles
		await get_tree().process_frame
	things_waiting -= 1
	_last_was_tile = false
	busy = true
	making = words
	var named := stem(words)
	var glb := ProjectSettings.globalize_path(folder.path_join(named + ".glb"))
	var started := Time.get_ticks_msec()
	var problem := ""
	var cut := ""
	var levelled := 0.0
	if fake:
		await get_tree().create_timer(fake_seconds).timeout
		DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/data/made_post.glb"), glb)
	else:
		problem = await get_ready()
		var png := ProjectSettings.globalize_path(folder.path_join(named + ".png"))
		if problem == "":
			problem = await _paint(prompt, png)
		var painted := Time.get_ticks_msec()
		if problem == "":
			var shaped := await ask(HTTPClient.METHOD_POST, SHAPES + "/shape", JSON.stringify({"picture": png, "out": glb, "turn_deg": VIEW_TURN_DEG}), 600.0)
			var reply = JSON.parse_string(shaped.get("body", PackedByteArray()).get_string_from_utf8()) if shaped["ok"] else null
			cut = str(reply.get("cut", "")) if reply is Dictionary else ""
			levelled = float(reply.get("levelled", 0.0)) if reply is Dictionary else 0.0
			if not (reply is Dictionary and reply.get("ok", false)):
				problem = "the shape: %s" % (str(reply.get("error", "")) if reply is Dictionary else str(shaped.get("error", "")))
		RunLog.write("made_timing", {"what": words, "paint_ms": painted - started, "shape_ms": Time.get_ticks_msec() - painted, "cut": cut, "levelled": levelled})
	busy = false
	making = ""
	var ok := problem == "" and FileAccess.file_exists(glb)
	RunLog.write("made", {"what": words, "ok": ok, "ms": Time.get_ticks_msec() - started, "problem": problem, "glb": glb if ok else ""})
	if not ok:
		return ""
	kept[words] = glb
	_keep("kept.json", kept)
	return glb


## A ground's own words painted as a texture seen from above and made to repeat (the shape server's
## /tile): the .png's path, or "" if it failed. Kept in tiles, found again by its words.
func paint_tile(words: String) -> String:
	tiles_waiting += 1
	while busy or (things_waiting > 0 and _last_was_tile):
		await get_tree().process_frame
	tiles_waiting -= 1
	_last_was_tile = true
	busy = true
	making = words
	var png := ProjectSettings.globalize_path(folder.path_join("tile_" + file_name(words) + ".png"))
	var started := Time.get_ticks_msec()
	var problem := ""
	if fake:
		await get_tree().create_timer(fake_seconds).timeout
		var made := Image.create(8, 8, false, Image.FORMAT_RGB8)
		made.fill(Color(0.4, 0.6, 0.3))
		made.save_png(png)
	else:
		problem = await get_ready()
		var painted := png.get_basename() + "_painted.png"
		if problem == "":
			problem = await _paint(TILE_ASK % words, painted)
		if problem == "":
			var asked := await ask(HTTPClient.METHOD_POST, SHAPES + "/tile", JSON.stringify({"picture": painted, "out": png}), 60.0)
			var reply = JSON.parse_string(asked.get("body", PackedByteArray()).get_string_from_utf8()) if asked["ok"] else null
			if not (reply is Dictionary and reply.get("ok", false)):
				problem = "the tile: %s" % (str(reply.get("error", "")) if reply is Dictionary else str(asked.get("error", "")))
	busy = false
	making = ""
	var ok := problem == "" and FileAccess.file_exists(png)
	RunLog.write("tile", {"what": words, "ok": ok, "ms": Time.get_ticks_msec() - started, "problem": problem, "png": png if ok else ""})
	if not ok:
		return ""
	tiles[words] = png
	_keep("tiles.json", tiles)
	return png


## A thing's files' name now: its words' (file_name), with how many times it's been done over.
func stem(words: String) -> String:
	return file_name(words) + ("_again%d" % int(redone[words]) if redone.has(words) else "")


## Done over (Russell, 23 Dec): made afresh next time it's asked for, under new file names, its kept
## design and shape forgotten (the old shape stays drawn till the new one comes).
func again(words: String) -> void:
	redone[words] = int(redone.get(words, 0)) + 1
	_keep("redone.json", redone)
	kept.erase(words)
	keep_kept()
	shapes.erase(words)
	_keep("designs.json", shapes)


## A thing's file name (its shape, its picture, its whole shape) from its words.
static func file_name(words: String) -> String:
	var plain := ""
	for c in words.to_lower():
		plain += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "_"
	return "%s_%s" % [plain.substr(0, 40), str(abs(words.hash()))]


## ComfyUI and the shape server answering: started with no window if they aren't. "" when ready.
## The game calls it as it starts (not waiting), so they're up by the first thing; a call while
## they're starting waits for that start rather than starting them again.
func get_ready() -> String:
	if _getting_ready:
		await got_ready
		return broken
	_getting_ready = true
	var why := await _ready_to_make()
	_getting_ready = false
	got_ready.emit()
	return why


func _ready_to_make() -> String:
	if broken != "":
		return broken
	if not FileAccess.file_exists(COMFY_PATH):
		broken = "no ComfyUI (tools/comfyui_path.txt)"
		return broken
	var comfy := FileAccess.get_file_as_string(COMFY_PATH).strip_edges()
	_install_nodes(comfy.path_join("ComfyUI/custom_nodes/waisad_nodes"))
	# Both started side by side (one after the other, the shape server waited about 18 s for ComfyUI).
	var said := {}
	var start_one := func(key: String, url: String, program: String, args: Array) -> void: said[key] = await _start(url, program, args)
	start_one.call("painter", COMFY + "/system_stats", comfy.path_join("python_embeded/python.exe"),
		["-s", comfy.path_join("ComfyUI/main.py"), "--windows-standalone-build", "--disable-auto-launch"] + COMFY_SWITCHES)
	start_one.call("shapes", SHAPES + "/ready", ProjectSettings.globalize_path(SHAPE_PYTHON), [ProjectSettings.globalize_path(SHAPE_SERVER), "--card", "--half"])
	while said.size() < 2:
		await get_tree().process_frame
	broken = str(said["painter"]) if str(said["painter"]) != "" else str(said["shapes"])
	return broken


func _start(ready_url: String, program: String, args: Array) -> String:
	if (await ask(HTTPClient.METHOD_GET, ready_url, "", 3.0))["ok"]:
		return ""
	if not FileAccess.file_exists(program):
		return "%s isn't there" % program
	var pid := OS.create_process(program, args, false)
	if pid <= 0:
		return "couldn't start %s" % program
	_started.append(pid)
	_keep_started()
	RunLog.write("made_started", {"program": program.get_file(), "args": args.slice(0, 2)})
	for _i in START_SECONDS:
		await get_tree().create_timer(1.0).timeout
		if not OS.is_process_running(pid):
			return "%s stopped as it started" % program.get_file()
		if (await ask(HTTPClient.METHOD_GET, ready_url, "", 3.0))["ok"]:
			return ""
	return "%s didn't answer in %d s" % [ready_url, START_SECONDS]



## Our own ComfyUI nodes (tools/made/comfy_nodes: TRELLIS.2 a part at a time) copied in before it starts.
static func _install_nodes(into: String) -> void:
	DirAccess.make_dir_recursive_absolute(into)
	var from := ProjectSettings.globalize_path(NODES)
	for file in DirAccess.get_files_at(from):
		if file.ends_with(".py"):
			DirAccess.copy_absolute(from.path_join(file), into.path_join(file))


## The processes this game started, kept so a crash's leftovers can be stopped next time.
func _keep_started() -> void:
	var file := FileAccess.open(folder.path_join("started.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_started))
	file.close()

## Klein paints the prompt into png: "" when it's there.
func _paint(prompt: String, png: String) -> String:
	var flow = JSON.parse_string(FileAccess.get_file_as_string(WORKFLOW))
	if not flow is Dictionary:
		return "no workflow"
	flow["76"]["inputs"]["value"] = prompt
	flow["77:86"]["inputs"]["noise_seed"] = 1
	flow["78"]["inputs"]["filename_prefix"] = "waisad_made"
	var sent := await ask(HTTPClient.METHOD_POST, COMFY + "/prompt", JSON.stringify({"prompt": whole_numbers(flow)}), 30.0)
	var queued = JSON.parse_string(sent.get("body", PackedByteArray()).get_string_from_utf8()) if sent["ok"] else null
	if not queued is Dictionary or not queued.has("prompt_id"):
		return "ComfyUI didn't take it (%s): %s" % [sent.get("error", ""), sent.get("body", PackedByteArray()).get_string_from_utf8().left(600)]
	var id := str(queued["prompt_id"])
	for _i in 600:
		await get_tree().create_timer(1.0).timeout
		var hist := await ask(HTTPClient.METHOD_GET, COMFY + "/history/" + id, "", 10.0)
		var done = JSON.parse_string(hist.get("body", PackedByteArray()).get_string_from_utf8()) if hist["ok"] else null
		if done is Dictionary and done.has(id):
			var images: Array = done[id].get("outputs", {}).get("78", {}).get("images", [])
			if images.is_empty():
				return "no picture"
			var image: Dictionary = images[0]
			var got := await ask(HTTPClient.METHOD_GET, "%s/view?filename=%s&subfolder=%s&type=%s" % [COMFY, str(image["filename"]).uri_encode(), str(image["subfolder"]).uri_encode(), str(image["type"])], "", 60.0)
			if not got["ok"]:
				return "the picture couldn't be fetched"
			var file := FileAccess.open(png, FileAccess.WRITE)
			file.store_buffer(got["body"])
			file.close()
			return ""
	return "no picture in 600 s"


## Godot reads every JSON number as a float and writes 0 back as 0.0; ComfyUI wants its links
## (["77:86", 0]) and counts as whole numbers, so whole floats go back to ints.
static func whole_numbers(value: Variant) -> Variant:
	if value is Dictionary:
		var out := {}
		for key in value:
			out[key] = whole_numbers(value[key])
		return out
	if value is Array:
		return (value as Array).map(whole_numbers)
	if value is float and value == floorf(value) and absf(value) < 1e15:
		return int(value)
	return value


## An HTTP request to ComfyUI or the shape server: {"ok", "error", "body"}.
func ask(method: int, url: String, body: String, timeout: float) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = timeout
	add_child(req)
	var err := req.request(url, ["Content-Type: application/json"], method, body)
	if err != OK:
		req.queue_free()
		return {"ok": false, "error": "request failed (%d)" % err}
	var got: Array = await req.request_completed
	req.queue_free()
	return {"ok": got[0] == HTTPRequest.RESULT_SUCCESS and int(got[1]) == 200, "error": "result %d, code %d" % [got[0], got[1]], "body": got[3]}
