extends Node
## Asks LLaMA-Mesh (in Ollama) for a low-poly shape of a thing: the reply is the shape as text
## (OBJ: corners and faces), read by obj_mesh.gd. The community copy's template is Llama Guard's,
## so the prompt is sent raw, in Llama 3.1's chat format (tools/mesh_try.py found this). One shape
## at a time; stop() abandons the one being made (a narration comes first).
##
##   var made := await maker.make("a windmill")   # {"ok", "text", "error", "ms"}

## The paper's wording, in Llama 3.1's chat format written out.
const PROMPT := "<|start_header_id|>user<|end_header_id|>\n\nCreate a low poly 3D model of %s.<|eot_id|><|start_header_id|>assistant<|end_header_id|>\n\n"

## 127.0.0.1 rather than "localhost" (see ollama_backend.gd).
@export var server := "http://127.0.0.1:11434"
## The 4-bit copy: the 6-bit was no better close up, and slower (llm-tuning.md).
@export var model := "hf.co/bartowski/LLaMA-Mesh-GGUF:Q4_K_M"
## Calmer than the first try's 0.9; with the paper's wording (both from the second try-out).
@export var temperature := 0.6
## A long shape takes about 80 s.
@export var make_seconds := 150.0
## Let go a few minutes after the last shape: the storyteller wants the room back.
@export var keep_alive := "2m"

var _http: HTTPRequest


func describe() -> String:
	return "LLaMA-Mesh " + model.get_slice(":", 1)


## What it's asked, in words ("Create a low poly 3D model of a windmill."): for the log.
func wording(thing: String) -> String:
	return "Create a low poly 3D model of %s." % thing


## The shape of a thing ("a windmill"): {"ok", "text" (the whole reply), "error", "ms"}.
func make(thing: String) -> Dictionary:
	var started := Time.get_ticks_msec()
	stop()
	_http = HTTPRequest.new()
	_http.timeout = make_seconds
	add_child(_http)
	var body := {"model": model, "prompt": PROMPT % thing, "raw": true, "stream": false, "keep_alive": keep_alive,
		"options": {"num_ctx": 8192, "num_predict": 7900, "temperature": temperature, "stop": ["<|eot_id|>"]}}
	var http := _http
	if http.request(server + "/api/generate", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		_drop()
		return {"ok": false, "text": "", "error": "couldn't start the request", "ms": 0}
	var result: Array = await http.request_completed
	if _http == http:
		_drop()
	var ms := Time.get_ticks_msec() - started
	if int(result[0]) == HTTPRequest.RESULT_REQUEST_FAILED or not is_instance_valid(http):
		return {"ok": false, "text": "", "error": "stopped", "ms": ms}
	if result[0] != HTTPRequest.RESULT_SUCCESS or int(result[1]) != 200:
		return {"ok": false, "text": "", "error": "LLaMA-Mesh didn't answer (result %d, HTTP %d)" % [int(result[0]), int(result[1])], "ms": ms}
	var data = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
	if not (data is Dictionary):
		return {"ok": false, "text": "", "error": "LLaMA-Mesh sent back something unexpected", "ms": ms}
	return {"ok": true, "text": str(data.get("response", "")), "error": "", "ms": ms}


## Loads the model without asking for anything (for the models' manager).
func warm_up() -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 60.0
	add_child(http)
	var body := {"model": model, "keep_alive": keep_alive}
	if http.request(server + "/api/generate", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		http.queue_free()
		return {"ok": false, "error": "couldn't start the request"}
	var result: Array = await http.request_completed
	http.queue_free()
	var ok: bool = result[0] == HTTPRequest.RESULT_SUCCESS and int(result[1]) == 200
	return {"ok": ok, "error": "" if ok else "LLaMA-Mesh didn't load (is it pulled? see toolchain.md)"}


## Abandons the shape being made, if there is one.
func stop() -> void:
	if _http != null:
		_http.cancel_request()
		_http.request_completed.emit(HTTPRequest.RESULT_REQUEST_FAILED, 0, PackedStringArray(), PackedByteArray())
		_drop()


func _drop() -> void:
	if _http != null:
		_http.queue_free()
		_http = null
