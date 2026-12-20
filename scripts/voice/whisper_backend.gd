extends "res://scripts/voice/speech_backend.gd"
# gdlint: disable=max-line-length
## Speech to text on this PC, through whisper.cpp's server (whisper-server): a recording's POSTed
## to /inference and the words come back as JSON. If the server isn't running, warm_up starts it
## (hidden, no console window) from where toolchain.md installs it, and it's stopped again when
## the game ends; one that was already running is left alone.

## Not 8080 (whisper-server's own default, and everyone else's). 127.0.0.1 for the same reason as
## Ollama's: on Windows "localhost" can resolve to IPv6 first.
@export var server := "http://127.0.0.1:8178"
## Where toolchain.md installs it (Settings' [voice] server and model can say otherwise).
@export var executable := OS.get_environment("LOCALAPPDATA").path_join("Programs/whisper.cpp/whisper-server.exe")
## small.en on the processor (20 Dec), so the graphics card's 1.1 GB go to making things: about 3.5 s
## a sentence, and the test recording heard word for word. large-v3-turbo hears better but takes
## 17 s a sentence on the processor (0.15 s on the card), with on_card.
@export var model := OS.get_environment("LOCALAPPDATA").path_join("Programs/whisper.cpp/models/ggml-small.en.bin")
## On the graphics card, or the processor (whisper-server's -ng).
@export var on_card := false
## What whisper's told to expect before it listens: the setting's words, so "an inn" isn't heard as
## "them in" (M8). Tried on silence and hiss, it doesn't make whisper say them.
@export var prompt := "A traveller tells the story of a journey by carriage, boat or train: an inn, a hamlet, a mill, a chapel, a shrine, a well, a jetty, a ford, a bridge, the river, the road."
## Long enough for a long sentence on the CPU; on the GPU one takes under half a second.
@export var hear_seconds := 20.0
## How long to wait for a server that's just been started to load its model.
@export var start_seconds := 30.0

## The server's process id, if this started it (it's stopped when this goes).
var _pid := -1


func describe() -> String:
	return "whisper " + model.get_file().trim_prefix("ggml-").trim_suffix(".bin")


func transcribe(wav: PackedByteArray) -> Dictionary:
	var started := Time.get_ticks_msec()
	var boundary := "waisad%d" % started
	var body := PackedByteArray()
	body.append_array(_part(boundary, "response_format", "json"))
	body.append_array(_part(boundary, "temperature", "0"))
	if prompt != "":
		body.append_array(_part(boundary, "prompt", prompt))
	body.append_array(("--%s\r\nContent-Disposition: form-data; name=\"file\"; filename=\"said.wav\"\r\nContent-Type: audio/wav\r\n\r\n" % boundary).to_utf8_buffer())
	body.append_array(wav)
	body.append_array(("\r\n--%s--\r\n" % boundary).to_utf8_buffer())
	var reply := await _request("/inference", HTTPClient.METHOD_POST, PackedStringArray(["Content-Type: multipart/form-data; boundary=" + boundary]), body, hear_seconds)
	var ms := Time.get_ticks_msec() - started
	if not reply["ok"]:
		return {"ok": false, "text": "", "error": reply["error"], "ms": ms}
	var data = reply["data"]
	if not (data is Dictionary) or not data.has("text"):
		return {"ok": false, "text": "", "error": "whisper sent back something unexpected.", "ms": ms}
	return {"ok": true, "text": clean(str(data["text"])), "error": "", "ms": ms}


func started_here() -> bool:
	return _pid > 0


## Stops whisper-server if the game started it (one that was already running is left alone).
func let_go() -> bool:
	if _pid <= 0:
		return false
	OS.kill(_pid)
	_pid = -1
	return true


## Ready if the server answers; if it doesn't, starts it and waits for it to load its model.
func warm_up() -> Dictionary:
	var started := Time.get_ticks_msec()
	if await _healthy():
		return {"ok": true, "error": "", "ms": Time.get_ticks_msec() - started}
	if not FileAccess.file_exists(executable):
		return {"ok": false, "error": "whisper.cpp isn't installed at %s (see toolchain.md)" % executable, "ms": 0}
	if not FileAccess.file_exists(model):
		return {"ok": false, "error": "the speech model isn't at %s (see toolchain.md)" % model, "ms": 0}
	var port := server.get_slice(":", 2)
	_pid = OS.create_process(executable, ["-m", model, "--host", "127.0.0.1", "--port", port, "-nt", "-l", "en"] + ([] if on_card else ["-ng"]), false)
	if _pid <= 0:
		return {"ok": false, "error": "couldn't start %s" % executable, "ms": 0}
	while Time.get_ticks_msec() - started < start_seconds * 1000.0:
		await get_tree().create_timer(0.25).timeout
		if not is_inside_tree():
			break
		if await _healthy():
			return {"ok": true, "error": "", "ms": Time.get_ticks_msec() - started}
	return {"ok": false, "error": "whisper-server didn't start within %d seconds" % int(start_seconds), "ms": Time.get_ticks_msec() - started}


## Whether the server's already up (started by the game or anyone), so nothing new will load.
func running() -> bool:
	return await _healthy()


func _exit_tree() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1


func _healthy() -> bool:
	var reply := await _request("/health", HTTPClient.METHOD_GET, PackedStringArray(), PackedByteArray(), 2.0)
	return reply["ok"]


static func _part(boundary: String, field: String, value: String) -> PackedByteArray:
	return ("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % [boundary, field, value]).to_utf8_buffer()


## A request to the server: {"ok", "data" (the parsed reply), "error"}.
func _request(path: String, method: int, headers: PackedStringArray, body: PackedByteArray, seconds: float) -> Dictionary:
	if not is_inside_tree():
		return {"ok": false, "data": null, "error": "gone"}
	var http := HTTPRequest.new()
	http.timeout = seconds
	add_child(http)
	var err := http.request_raw(server + path, headers, method, body)
	if err != OK:
		http.queue_free()
		return {"ok": false, "data": null, "error": "Couldn't start the request (Godot error %d)." % err}
	var result: Array = await http.request_completed
	http.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS:
		match int(result[0]):
			HTTPRequest.RESULT_TIMEOUT:
				return {"ok": false, "data": null, "error": "whisper took longer than %d seconds." % int(seconds)}
			_:
				return {"ok": false, "data": null, "error": "Can't reach whisper-server at %s." % server}
	var text := (result[3] as PackedByteArray).get_string_from_utf8()
	var data = JSON.parse_string(text) if text != "" else null
	if int(result[1]) != 200:
		return {"ok": false, "data": data, "error": "whisper said no (HTTP %d): %s" % [int(result[1]), text.left(200)]}
	return {"ok": true, "data": data, "error": ""}
