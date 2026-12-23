extends Node
# gdlint: disable=max-line-length
## Things made whole from every side (the plan's "Whole from every side"): a thing made from a picture
## comes first as TripoSR's shape (scene_maker.gd), which guesses the side the picture didn't show;
## then, when nothing else is waiting to be made, TRELLIS.2 makes it again from the same picture,
## whole from every side, and that takes its place (and is kept, so it comes whole next time).
##
## TRELLIS.2 runs in the game's ComfyUI from tools/made/trellis_api.json (tools/maker_try.py --export:
## udf rebuilding, no finer stage than 512, each sampler given only its own 1.2 GB part by our own node),
## about half a minute a thing, about 4.2 GB of the card at most. It never spills into ordinary memory
## (Russell, 21 Dec: it's the last stage, nobody waits on it): the shape-maker steps off the card while
## it runs, it starts only with ROOM_MB free (ComfyUI misjudges what's free beside the storyteller, so
## the card itself is read), and it's stopped if the card passes FULL_MB, to try again later.
##
##   whole.want(words)          # a made thing, to be made whole when there's time
##   whole.next(quiet)          # each frame: starts the nearest wanted, if quiet and there's room
##   signal made(words, glb)    # it's whole: draw it in place of TripoSR's

signal made(words: String, glb: String)

const RunLog = preload("res://scripts/util/run_log.gd")
const Card = preload("res://scripts/llm/card.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const RECIPE := "res://tools/made/trellis_api.json"
## A whole shape's file ends so.
const SUFFIX := "_whole.glb"
## Free card needed to start (MB): its most measured, 4.2 GB beside the storyteller, and 1 GB to spare.
const ROOM_MB := 5200
## Past this the card's about to spill (MB of the 12 GB card): stopped at once.
const FULL_MB := 11500
## How long between looks at the card while it runs, and before trying again when there's no room.
const LOOK_SECONDS := 0.5
const WAIT_SECONDS := 10.0
## Before trying again when there's no room even with ComfyUI's models let go (other programs on the card).
const NO_ROOM_SECONDS := 60.0
## A thing that filled the card this many times is left as made from its picture, in later plays too
## (too_big.json beside whole.json: a hedgerow filled it 13 times running, 22 Dec, the nearest ahead so
## always next, and again the next play): tried after the rest meanwhile.
const MOST_FULL := 2
## Longest a thing may take (the slowest measured: 39 s).
const LONGEST_SECONDS := 300.0
## Room kept for the storyteller when it isn't loaded (MB; models.gd's guess).
const STORYTELLER_MB := 3500

## The maker: its ComfyUI, its shape server and its kept shapes.
var maker: Node
## The ride, for what's nearest ahead (ahead_all); null in tests that don't need it.
var ride: Node
## The storyteller's Ollama model: measured loaded beside TRELLIS.2, so if it isn't loaded, its room's kept for it too.
var storyteller := ""
## {words: .glb}: things made whole, kept between runs (whole.json in the maker's folder).
var whole := {}
## Made things waiting to be made whole.
var wanted: Array = []
## The thing being made whole ("" none).
var making := ""
## When the one being made whole started (seconds), and how long the last few took (for the list on screen).
var since := 0.0
var took: Array = []
## Why it can't go on ("" while it can): no recipe, ComfyUI refused it.
var broken := ""

var _card := Card.new()
var _used_mb := 0
var _total_mb := 12288
var _looking := false
var _not_before := 0.0
var _stop := false
## The last try was cut short (no room, the card nearly full, stopped): it's wanted again.
var _again := false
## {words: times it filled the card}, kept between plays.
var _too_big := {}
## ComfyUI's id for what's being made.
var _id := ""
## A thing done over while it was being made whole: what comes of that is not kept.
var _forgot := ""


static func made_for(by: Node, riding: Node, storyteller_model: String) -> Node:
	var made_whole = load("res://scripts/scene/scene_whole.gd").new()
	made_whole.maker = by
	made_whole.ride = riding
	made_whole.storyteller = storyteller_model
	return made_whole


func _ready() -> void:
	add_child(_card)
	var saved = JSON.parse_string(FileAccess.get_file_as_string(_kept_file())) if FileAccess.file_exists(_kept_file()) else null
	if saved is Dictionary:
		for words in saved:
			if FileAccess.file_exists(str(saved[words])):
				whole[words] = str(saved[words])
	var full = JSON.parse_string(FileAccess.get_file_as_string(_too_big_file())) if FileAccess.file_exists(_too_big_file()) else null
	_too_big = full if full is Dictionary else {}
	for words in maker.kept:  # made before, in an earlier play, but not yet whole
		want(str(words))


func _kept_file() -> String:
	return maker.folder.path_join("whole.json")


func _too_big_file() -> String:
	return maker.folder.path_join("too_big.json")


## A made thing, to be made whole when there's time (nothing if it's whole already or has no picture).
func want(words: String) -> void:
	if whole.has(words) or wanted.has(words) or making == words or int(_too_big.get(words, 0)) >= MOST_FULL or not (maker.fake or FileAccess.file_exists(_picture(words))):
		return
	wanted.append(words)


## Done over (scene_do_over.gd): not whole any more, and not waiting to be; wanted again once
## its new shape's made. One being made whole now finishes, under its old name, and is forgotten too.
func forget(words: String) -> void:
	wanted.erase(words)
	if whole.has(words):
		whole.erase(words)
		var out := FileAccess.open(_kept_file(), FileAccess.WRITE)
		out.store_string(JSON.stringify(whole, " "))
		out.close()
	if making == words:
		_forgot = words


## The picture it was made from, kept beside its shape (scene_maker.gd).
func _picture(words: String) -> String:
	return ProjectSettings.globalize_path(maker.folder.path_join(maker.stem(words) + ".png"))


## Starts the nearest wanted thing, if the game's quiet (nothing being read, designed or made) and it's
## not waiting out a full card.
func next(quiet: bool) -> void:
	if not quiet or making != "" or wanted.is_empty() or broken != "" or maker.busy or Time.get_ticks_msec() / 1000.0 < _not_before:
		return
	var best: String = in_order()[0]
	wanted.erase(best)
	_make(best)


## A try cut short: wanted again later, unless it's filled the card MOST_FULL times this play.
func _failed(words: String, problem: String) -> void:
	if problem == "the card was nearly full":
		_too_big[words] = int(_too_big.get(words, 0)) + 1
		var out := FileAccess.open(_too_big_file(), FileAccess.WRITE)
		out.store_string(JSON.stringify(_too_big, " "))
		out.close()
	if not _again:
		return
	if int(_too_big.get(words, 0)) >= MOST_FULL:
		RunLog.write("whole_given_up", {"what": words, "full_times": _too_big[words]})  # kept as made from its picture
		return
	wanted.append(words)  # tried again later
	_not_before = Time.get_ticks_msec() / 1000.0 + (NO_ROOM_SECONDS if problem == "no room" else WAIT_SECONDS)


## What's wanted, in the order it'll be made whole: the ride first (always in view, and only its whole
## shape is sure to face the way it goes), then the nearest ahead, then the rest, newest wanted first;
## one that's filled the card after all of them.
func in_order() -> Array:
	var away: Dictionary = ride.ahead_all() if ride != null else {}
	var order := []
	for i in range(wanted.size() - 1, -1, -1):
		order.append(str(wanted[i]))
	var ridden: String = ride.vehicle.words if ride != null else ""
	order.sort_custom(func(x: String, y: String) -> bool:
		if _too_big.has(x) != _too_big.has(y):
			return _too_big.has(y)
		var ax: float = -1.0 if x == ridden else float(away.get(x, INF))
		var ay: float = -1.0 if y == ridden else float(away.get(y, INF))
		return ax < ay)
	return order


## The ride's waiting to be made whole and could start now: it goes ahead of things still to be made,
## since it's always in view and only its whole shape is sure to face the way it goes (kept ones from
## before the picture's one view face as their picture did).
func urgent() -> bool:
	return ride != null and wanted.has(ride.vehicle.words) and making == "" and broken == "" and not maker.busy and Time.get_ticks_msec() / 1000.0 >= _not_before


## How long making a thing whole usually takes (the last few this play, else about 45 s: measured 23 to 40, ComfyUI starting aside).
func usual() -> float:
	return 45.0 if took.is_empty() else took.reduce(func(a, b): return a + b, 0.0) / took.size()


## Stops what's being made (the card's needed, or the game's ending): it's wanted again.
func stop() -> void:
	_stop = true


func _make(words: String) -> void:
	making = words
	since = Time.get_ticks_msec() / 1000.0
	maker.busy = true  # ComfyUI and the shape server are TRELLIS.2's till it's done
	maker.making = words
	var started := Time.get_ticks_msec()
	var glb := ProjectSettings.globalize_path(maker.folder.path_join(maker.stem(words) + SUFFIX))
	var problem := ""
	if maker.fake:
		problem = await _fake(glb)
	else:
		problem = await _trellis(words, glb)
	maker.busy = false
	maker.making = ""
	making = ""
	var ok := problem == "" and FileAccess.file_exists(glb)
	RunLog.write("made_whole", {"what": words, "ok": ok, "ms": Time.get_ticks_msec() - started, "problem": problem, "card_mb": _used_mb, "glb": glb if ok else ""})
	if not ok:
		_failed(words, problem)
		return
	took = (took + [Time.get_ticks_msec() / 1000.0 - since]).slice(-10)
	if _forgot == words:  # done over meanwhile: its new shape's coming
		_forgot = ""
		return
	whole[words] = glb
	var out := FileAccess.open(_kept_file(), FileAccess.WRITE)
	out.store_string(JSON.stringify(whole, " "))
	out.close()
	maker.kept[words] = glb  # comes whole next time
	maker.keep_kept()
	made.emit(words, glb)


func _fake(glb: String) -> String:
	await get_tree().create_timer(SceneMaker.fake_seconds).timeout
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/data/made_post.glb"), glb)
	return ""


## TRELLIS.2 in ComfyUI: "" when glb is there.
func _trellis(words: String, glb: String) -> String:
	_stop = false
	_again = false
	var problem: String = await maker.get_ready()
	if problem == "":
		problem = await _room()
	if problem == "":
		problem = await _send(words)
	if problem != "":
		return problem
	var waited := 0.0
	while waited < LONGEST_SECONDS:
		await get_tree().create_timer(LOOK_SECONDS).timeout
		waited += LOOK_SECONDS
		_look()
		if _used_mb > FULL_MB or _stop:
			_again = true
			await _halt()
			return "the card was nearly full" if not _stop else "stopped"
		var hist: Dictionary = await maker.ask(HTTPClient.METHOD_GET, SceneMaker.COMFY + "/history/" + _id, "", 10.0)
		var done = JSON.parse_string(hist.get("body", PackedByteArray()).get_string_from_utf8()) if hist["ok"] else null
		if done is Dictionary and done.has(_id):
			await _free()
			return await _finish(glb.get_file().trim_suffix(SUFFIX), glb, done[_id])  # the name it started under (done over meanwhile: a new one)
	await _halt()
	return "no shape in %d s" % LONGEST_SECONDS


## The shape-maker off the card, then the card read: "" if there's room (for the storyteller too, if it
## isn't loaded); short of it, ComfyUI's models let go first and the card read again.
func _room() -> String:
	await maker.ask(HTTPClient.METHOD_POST, SceneMaker.SHAPES + "/rest", "{}", 10.0)
	await _look()
	var there: Dictionary = await _card.loaded()
	var keep := 0 if storyteller == "" or not there["ok"] or not Card.find(there["models"], storyteller).is_empty() else STORYTELLER_MB
	if _total_mb - _used_mb < ROOM_MB + keep:
		await _free()  # the painter's still on the card from the last picture (22 Dec: 150 MB short, tried every 10 s): loaded again for the next
		await get_tree().create_timer(LOOK_SECONDS).timeout
		await _look()
	_again = _total_mb - _used_mb < ROOM_MB + keep
	return "no room" if _again else ""


## The recipe sent with this thing's picture: "" once ComfyUI has queued it (_id).
func _send(words: String) -> String:
	var recipe = JSON.parse_string(FileAccess.get_file_as_string(RECIPE)) if FileAccess.file_exists(RECIPE) else null
	if not recipe is Dictionary:
		broken = "no TRELLIS.2 recipe (%s)" % RECIPE
		return broken
	var stem: String = maker.stem(words)
	DirAccess.copy_absolute(_picture(words), _comfy().path_join("ComfyUI/input/waisad_whole_%s.png" % stem))
	recipe["img"]["inputs"]["image"] = "waisad_whole_%s.png" % stem
	recipe["save"]["inputs"]["filename_prefix"] = "waisad_whole/%s" % stem
	var sent: Dictionary = await maker.ask(HTTPClient.METHOD_POST, SceneMaker.COMFY + "/prompt", JSON.stringify({"prompt": SceneMaker.whole_numbers(recipe)}), 30.0)
	var queued = JSON.parse_string(sent.get("body", PackedByteArray()).get_string_from_utf8()) if sent["ok"] else null
	if not queued is Dictionary or not queued.has("prompt_id"):
		broken = "ComfyUI didn't take TRELLIS.2 (%s): %s" % [sent.get("error", ""), sent.get("body", PackedByteArray()).get_string_from_utf8().left(600)]
		return broken
	_id = str(queued["prompt_id"])
	return ""


static func _comfy() -> String:
	return FileAccess.get_file_as_string(SceneMaker.COMFY_PATH).strip_edges()


## ComfyUI's shape put in TripoSR's form (the shape server's /whole: its colours as the game draws them).
func _finish(stem: String, glb: String, done: Dictionary) -> String:
	if str(done.get("status", {}).get("status_str", "")) != "success":
		return "TRELLIS.2 failed: %s" % str(done.get("status", {}).get("messages", [])).right(400)
	var folder := _comfy().path_join("ComfyUI/output/waisad_whole")
	var newest := ""
	for file in DirAccess.get_files_at(folder):
		if file.begins_with(stem) and file.ends_with(".glb") and file > newest:
			newest = file
	if newest == "":
		return "no shape saved"
	var asked: Dictionary = await maker.ask(HTTPClient.METHOD_POST, SceneMaker.SHAPES + "/whole", JSON.stringify({"made": folder.path_join(newest), "out": glb}), 60.0)
	var reply = JSON.parse_string(asked.get("body", PackedByteArray()).get_string_from_utf8()) if asked["ok"] else null
	DirAccess.remove_absolute(folder.path_join(newest))
	return "" if reply is Dictionary and reply.get("ok", false) else "the whole shape: %s" % (str(reply.get("error", "")) if reply is Dictionary else str(asked.get("error", "")))


## Stopped where it is, and ComfyUI told to let its models go.
func _halt() -> void:
	await maker.ask(HTTPClient.METHOD_POST, SceneMaker.COMFY + "/interrupt", "{}", 5.0)
	await maker.ask(HTTPClient.METHOD_POST, SceneMaker.COMFY + "/queue", JSON.stringify({"clear": true}), 5.0)
	await _free()


func _free() -> void:
	await maker.ask(HTTPClient.METHOD_POST, SceneMaker.COMFY + "/free", JSON.stringify({"unload_models": true, "free_memory": true}), 10.0)


## The card read off the main thread (nvidia-smi takes about a tenth of a second); awaited, or not.
func _look() -> void:
	if _looking:
		return
	_looking = true
	var reading := _card
	WorkerThreadPool.add_task(func(): _looked.call_deferred(reading.memory()))
	while _looking:
		await get_tree().process_frame


func _looked(mem: Dictionary) -> void:
	_looking = false
	if mem.get("ok", false):
		_used_mb = int(mem["used_mb"])
		_total_mb = int(mem["total_mb"])
