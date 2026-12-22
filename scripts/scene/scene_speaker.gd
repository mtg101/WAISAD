extends Node
## The storyteller's reading spoken (the plan's "reading spoken", for playtesting): each scene's
## reading said aloud by Kokoro, a small local voice model on the processor
## (`tools/speak_server.py` on Kokoro's own Python, its folder in `tools/kokoro_path.txt`; started
## here with no window if it isn't running, and stopped with the game). A reading is said a
## sentence at a time, the next made while one plays, so the first words come quickly; a new
## reading drops what's not yet said of the last (it's out of date). Off with no Kokoro, headless
## and in the tests: the game goes on in silence, and says why once in the run log. The server stops
## itself when nobody's asked for 2 minutes (so it goes when the game does): while the game's on it's
## asked how it is every KEEP_SECONDS (a quiet spell stopped it: Russell, 22 Dec, readings unsaid),
## and if a sentence can't be said it's started again.

const RunLog = preload("res://scripts/util/run_log.gd")

const PATH_FILE := "res://tools/kokoro_path.txt"
const SERVER := "res://tools/speak_server.py"
const URL := "http://127.0.0.1:8198"
const START_SECONDS := 60.0
const SAY_SECONDS := 30.0
const KEEP_SECONDS := 30.0

## "off", "starting", "ready" or "failed".
var state := "off"
## The voice each sentence is said in ("": the server's own), and the voices Kokoro has (filled when ready).
var voice := ""
var voices: Array = []
var player := AudioStreamPlayer.new()
## Sentences waiting to be said, oldest first.
var waiting: Array = []
var _making := false
var _made: Array = []
var _started := -1
## Counts readings: a sentence made for an older one is dropped when it comes.
var _reading := 0
var _keep := KEEP_SECONDS


func _ready() -> void:
	add_child(player)
	player.finished.connect(_play_next)


func _process(delta: float) -> void:
	if state != "ready":
		return
	_keep -= delta
	if _keep <= 0.0:
		_keep = KEEP_SECONDS
		_healthy()  # kept going: being asked is what keeps it


## The service made ready: answering already, or started and waited for.
func start() -> void:
	if state != "off":
		return
	if DisplayServer.get_name() == "headless":
		state = "failed"
		return
	state = "starting"
	if await _healthy():
		state = "ready"
		_get_voices()
		return
	var folder := FileAccess.get_file_as_string(PATH_FILE).strip_edges() if FileAccess.file_exists(PATH_FILE) else ""
	var python := folder.path_join("python").path_join("pythonw.exe")
	if folder == "" or not FileAccess.file_exists(python):
		_fail("no Kokoro (its folder goes in %s: toolchain.md)" % PATH_FILE)
		return
	_started = OS.create_process(python, [ProjectSettings.globalize_path(SERVER)])
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < START_SECONDS * 1000.0:
		await get_tree().create_timer(1.0).timeout
		if await _healthy():
			state = "ready"
			RunLog.write("speaker_ready", {"ms": Time.get_ticks_msec() - began})
			_get_voices()
			return
	_fail("Kokoro didn't answer in %d s" % START_SECONDS)


## A reading said, a sentence at a time; what's not yet said of the last one is dropped.
func say(reading: String) -> void:
	if state != "ready":
		return
	waiting = sentences(reading)
	_made.clear()
	_reading += 1
	if not _making:
		_make_next()


## A reading's sentences, each with its end.
static func sentences(reading: String) -> Array:
	var out := []
	var now := ""
	for c in reading.strip_edges():
		now += c
		if c in ".!?" and now.strip_edges().length() > 1:
			out.append(now.strip_edges())
			now = ""
	if now.strip_edges() != "":
		out.append(now.strip_edges())
	return out


func _make_next() -> void:
	if waiting.is_empty():
		return
	_making = true
	var line: String = waiting.pop_front()
	var of := _reading
	var http := HTTPRequest.new()
	http.timeout = SAY_SECONDS
	add_child(http)
	var began := Time.get_ticks_msec()
	var asked := {"text": line, "voice": voice} if voice != "" else {"text": line}
	http.request(URL + "/say", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(asked))
	var result: Array = await http.request_completed
	http.queue_free()
	_making = false
	if of != _reading:
		pass  # made for a reading since replaced
	elif result[0] == HTTPRequest.RESULT_SUCCESS and int(result[1]) == 200:
		var sound := AudioStreamWAV.load_from_buffer(result[3])
		RunLog.write("spoken", {"text": line, "ms": Time.get_ticks_msec() - began, "seconds": snappedf(sound.get_length(), 0.1)})
		_made.append(sound)
		if not player.playing:
			_play_next()
	else:
		RunLog.write("spoken_failed", {"text": line, "result": int(result[0]), "http": int(result[1])})
		if result[0] != HTTPRequest.RESULT_SUCCESS and state == "ready":
			waiting.push_front(line)  # not there: started again, and said then
			state = "off"
			await start()
			if state != "ready":
				return
	_make_next()


func _play_next() -> void:
	if _made.is_empty():
		return
	player.stream = _made.pop_front()
	player.play()


## Asks the server which voices it has.
func _get_voices() -> void:
	var http := HTTPRequest.new()
	http.timeout = 5.0
	add_child(http)
	http.request(URL + "/voices")
	var result: Array = await http.request_completed
	http.queue_free()
	var listed = JSON.parse_string(result[3].get_string_from_utf8()) if result[0] == HTTPRequest.RESULT_SUCCESS and int(result[1]) == 200 else null
	voices = listed if listed is Array else []


func _healthy() -> bool:
	var http := HTTPRequest.new()
	http.timeout = 2.0
	add_child(http)
	http.request(URL + "/health")
	var result: Array = await http.request_completed
	http.queue_free()
	return result[0] == HTTPRequest.RESULT_SUCCESS and int(result[1]) == 200


func _fail(why: String) -> void:
	state = "failed"
	RunLog.write("speaker_off", {"why": why})


func _exit_tree() -> void:
	if _started > 0 and OS.is_process_running(_started):
		OS.kill(_started)
