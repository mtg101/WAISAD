extends "res://scripts/llm/llm_backend.gd"
# gdlint: disable=max-line-length
## A model through llama.cpp's llama-server (the plan's "fast then right": the bigger model that
## corrects a fast first reading). llama-server can keep a mixture-of-experts model's experts in the
## PC's memory and the rest on the card, which Ollama can't. Its OpenAI-style /v1/chat/completions
## takes the schema as a JSON-schema response format; thinking is off, as with Ollama.
##
## Started here with no window if it isn't answering, from the folder in tools/llama_path.txt (this
## PC's own; setup in toolchain.md), and stopped when this backend goes.

const RunLog = preload("res://scripts/util/run_log.gd")
const PATH_FILE := "res://tools/llama_path.txt"

@export var server := "http://127.0.0.1:8080"
@export var model_file := "Qwen3.5-35B-A3B-Q4_K_M.gguf"
## Layers whose experts stay in the PC's memory: all 40, so the card keeps room for the fast model.
@export var n_cpu_moe := 40
@export var chat_seconds := 120.0
@export var start_seconds := 180.0
@export var options := {"temperature": 0.7, "seed": 1}
@export var reply_tokens := 3072  # as OllamaBackend's (22 Dec)

var _started := -1
var _flying: Array = []


func describe() -> String:
	return "llama-server %s" % model_file.get_basename()


func ask_json(messages: Array, schema: Dictionary) -> Dictionary:
	var started := Time.get_ticks_msec()
	var body := {
		"messages": messages,
		"temperature": options.get("temperature", 0.7),
		"seed": int(options.get("seed", 1)),
		"max_tokens": reply_tokens,
		"response_format": {"type": "json_schema", "json_schema": {"name": "answer", "schema": schema}},
		"chat_template_kwargs": {"enable_thinking": false},
	}
	var reply := await _send(HTTPClient.METHOD_POST, "/v1/chat/completions", JSON.stringify(body, "", false), chat_seconds)
	var ms := Time.get_ticks_msec() - started
	if not reply["ok"]:
		return {"ok": false, "text": "", "error": reply["error"], "ms": ms}
	var data = reply["data"]
	var choices = data.get("choices", []) if data is Dictionary else []
	if not (choices is Array) or choices.is_empty() or not (choices[0] is Dictionary):
		return {"ok": false, "text": "", "error": "llama-server sent back something unexpected.", "ms": ms}
	var text := str(choices[0].get("message", {}).get("content", ""))
	if str(choices[0].get("finish_reason", "")) == "length":
		return {"ok": false, "text": text, "error": "The reply ran on past %d tokens." % reply_tokens, "ms": ms}
	return {"ok": true, "text": text, "error": "", "ms": ms}


## Started if it isn't answering, then waited for (loading the model takes about 15 s).
func warm_up() -> Dictionary:
	var started := Time.get_ticks_msec()
	if (await _send(HTTPClient.METHOD_GET, "/health", "", 5.0))["ok"]:
		return {"ok": true, "error": "", "ms": Time.get_ticks_msec() - started}
	var folder := FileAccess.get_file_as_string(PATH_FILE).strip_edges() if FileAccess.file_exists(PATH_FILE) else ""
	if folder == "":
		return {"ok": false, "error": "no llama.cpp folder in %s" % PATH_FILE, "ms": 0}
	var args := ["-m", folder.path_join("models").path_join(model_file), "-ngl", "99", "--n-cpu-moe", str(n_cpu_moe), "-c", "8192", "-np", "1",
		"-fa", "on", "--port", server.get_slice(":", 2), "--jinja"]
	_started = OS.create_process(folder.path_join("bin").path_join("llama-server.exe"), args)
	RunLog.write("llama_server_started", {"pid": _started, "model": model_file, "n_cpu_moe": n_cpu_moe})
	if _started <= 0:
		return {"ok": false, "error": "llama-server wouldn't start", "ms": 0}
	while Time.get_ticks_msec() - started < start_seconds * 1000.0:
		await get_tree().create_timer(2.0).timeout
		if not OS.is_process_running(_started):
			return {"ok": false, "error": "llama-server stopped as it started", "ms": Time.get_ticks_msec() - started}
		if (await _send(HTTPClient.METHOD_GET, "/health", "", 5.0))["ok"]:
			return {"ok": true, "error": "", "ms": Time.get_ticks_msec() - started}
	return {"ok": false, "error": "llama-server didn't answer in %d s" % start_seconds, "ms": Time.get_ticks_msec() - started}


func stop() -> void:
	for http in _flying.duplicate():
		http.set_meta(STOPPED, true)
		http.cancel_request()
		http.request_completed.emit(HTTPRequest.RESULT_REQUEST_FAILED, 0, PackedStringArray(), PackedByteArray())


func _exit_tree() -> void:
	if _started > 0 and OS.is_process_running(_started):
		OS.kill(_started)


func _send(method: int, path: String, body: String, seconds: float) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = seconds
	add_child(http)
	var err := http.request(server + path, PackedStringArray(["Content-Type: application/json"]), method, body)
	if err != OK:
		http.queue_free()
		return {"ok": false, "data": null, "error": "Couldn't start the request (Godot error %d)." % err}
	_flying.append(http)
	var result: Array = await http.request_completed
	_flying.erase(http)
	http.queue_free()
	if http.has_meta(STOPPED):
		return {"ok": false, "data": null, "error": STOPPED}
	var text := (result[3] as PackedByteArray).get_string_from_utf8()
	var data = JSON.parse_string(text) if text != "" else null
	if result[0] != HTTPRequest.RESULT_SUCCESS or int(result[1]) != 200:
		return {"ok": false, "data": data, "error": "llama-server: result %d, HTTP %d" % [int(result[0]), int(result[1])]}
	return {"ok": true, "data": data, "error": ""}
