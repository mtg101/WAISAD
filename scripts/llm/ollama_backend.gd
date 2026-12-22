extends "res://scripts/llm/llm_backend.gd"
## The local LLM, through Ollama's HTTP API: /api/chat for specs (with the schema as `format`,
## which constrains the reply to it) and /api/embed for embeddings.

const RunLog = preload("res://scripts/util/run_log.gd")

## What some embedding models want before each text, by kind: embeddinggemma's from Google's model
## card, nomic-embed-text's its own (both tried in KTBT).
const EMBED_PREFIXES := {
	"embeddinggemma": {"query": "task: search result | query: ", "document": "title: none | text: "},
	"nomic-embed-text": {"query": "search_query: ", "document": "search_document: "},
}

## 127.0.0.1 rather than "localhost": on Windows localhost can resolve to IPv6 first, and Ollama
## only listens on IPv4 by default (found in KTBT).
@export var server := "http://127.0.0.1:11434"
@export var model := "waisad-storyteller"
@export var embed_model := "embeddinggemma"
## How long Ollama keeps a model loaded after a request: the slow first load happens once a session.
@export var keep_alive := "30m"
## Long enough for a slow reply; past it, the service retries and then falls back to keywords.
@export var chat_seconds := 30.0
@export var embed_seconds := 20.0
## Passed with embeddings only: {"num_gpu": 0} puts the embedder on the processor.
@export var embed_options := {}
## The warm-up's own wait: loading the storyteller onto the card takes about 27 s alone, longer while
## the makers load beside it; hanging up sooner makes Ollama drop the half-loaded model.
@export var warm_seconds := 120.0
## Passed to the model. A fixed seed makes replies repeatable for the same prompt.
@export var options := {"temperature": 0.7, "seed": 1}
## Whether Qwen3.5 thinks before answering: off for the storyteller (up to minutes a reply, for little
## gain); on for the second look where two readers disagree, which has time.
@export var think := false
## The most a reply may run to. Replies need about 40 tokens (half of them), 500 (99%), 1,050 (99.9%;
## 99,000 replies in Ollama's logs to 10 Dec). The third night, a runaway (JSON that never closed)
## ran 3,500 tokens at 130 a second until the 30 s timeout, and its retry did the same: 18 turns
## stuck a minute. Cut at this, a runaway's over in about 16 s, and its text comes back to log.
## 3,072 since 22 Dec: at a place with 8 or more things round the traveller, readings that give them
## all again ran past 2,048 (5 of 15 that day), well formed and near their end, not loops; the
## storyteller "didn't catch" them twice running in play (Russell). A runaway now takes about 24 s.
@export var reply_tokens := 3072
## After a runaway or a timeout, the next ask (its retry) is seeded differently: the night's stuck
## sightings ran away on both tries, asked the same thing with the same seed.
var _reseed := false
## The requests in flight, for stop().
var _flying: Array = []


func describe() -> String:
	return "ollama %s" % model


func ask_json(messages: Array, schema: Dictionary) -> Dictionary:
	var started := Time.get_ticks_msec()
	var body := {
		"model": model,
		"messages": messages,
		"format": schema,
		"stream": false,
		"think": think,  # Qwen3.5 thinks by default: off unless asked (llm-tuning.md)
		"keep_alive": keep_alive,
		"options": options.merged({"num_predict": reply_tokens, "seed": int(options.get("seed", 1)) + (7919 if _reseed else 0)}, true),
	}
	_reseed = false
	var reply := await _post("/api/chat", body, chat_seconds)
	var ms := Time.get_ticks_msec() - started
	if not reply["ok"]:
		_reseed = reply["error"] != STOPPED
		return {"ok": false, "text": "", "error": reply["error"], "ms": ms}
	var data = reply["data"]
	if not (data is Dictionary) or not (data.get("message", null) is Dictionary):
		return {"ok": false, "text": "", "error": "Ollama sent back something unexpected.", "ms": ms}
	var text := str(data["message"].get("content", ""))
	if str(data.get("done_reason", "")) == "length":
		_reseed = true
		RunLog.write("runaway", {"tokens": reply_tokens, "ms": ms, "start": text.left(200), "end": text.right(200)})
		return {"ok": false, "text": text, "error": "The reply ran on past %d tokens." % reply_tokens, "ms": ms}
	return {"ok": true, "text": text, "error": "", "ms": ms}


func embed(texts: Array, kind: String = "") -> Array:
	if texts.is_empty():
		return []
	var prefix := str(EMBED_PREFIXES.get(embed_model.trim_suffix(":latest"), {}).get(kind, ""))
	var body := {"model": embed_model, "input": texts.map(func(t): return prefix + str(t)), "keep_alive": keep_alive}
	if not embed_options.is_empty():
		body["options"] = embed_options
	var reply := await _post("/api/embed", body, embed_seconds)
	if not reply["ok"]:
		return []
	var vectors := embeddings_of(reply["data"])
	return vectors if vectors.size() == texts.size() else []


## Loads the chat model without asking it anything (a generate request with no prompt).
## Loads the model, with the backend's options: where it's loaded (num_gpu) and its context
## (num_ctx) are set as it loads, so one meant for the processor isn't put on the card.
func warm_up() -> Dictionary:
	var started := Time.get_ticks_msec()
	var body := {"model": model, "keep_alive": keep_alive}
	if not options.is_empty():
		body["options"] = options
	var reply := await _post("/api/generate", body, warm_seconds)
	return {"ok": reply["ok"], "error": reply["error"], "ms": Time.get_ticks_msec() - started}


## The vectors in an /api/embed reply ({"embeddings": [[numbers]]}); [] if it isn't one.
static func embeddings_of(data: Variant) -> Array:
	if not (data is Dictionary) or not (data.get("embeddings", null) is Array):
		return []
	var out := []
	for each in data["embeddings"]:
		if not (each is Array) or (each as Array).is_empty():
			return []
		out.append(PackedFloat32Array(each))
	return out


## Each request in flight dropped (Ollama stops a reply when its asker hangs up) and answered at
## once as STOPPED.
func stop() -> void:
	for http in _flying.duplicate():
		http.set_meta(STOPPED, true)
		http.cancel_request()
		http.request_completed.emit(HTTPRequest.RESULT_REQUEST_FAILED, 0, PackedStringArray(), PackedByteArray())


## A POST to Ollama: {"ok", "data" (the parsed reply), "error"}.
func _post(path: String, body: Dictionary, seconds: float) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = seconds
	add_child(http)
	var err := http.request(server + path, PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(body, "", false))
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
	var data = null
	if text != "":
		data = JSON.parse_string(text)
	if result[0] != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "data": null, "error": _describe_result(int(result[0]), seconds)}
	if int(result[1]) != 200:
		var detail := str(data["error"]) if data is Dictionary and data.has("error") else text
		return {"ok": false, "data": data, "error": "Ollama said no (HTTP %d): %s" % [int(result[1]), detail]}
	return {"ok": true, "data": data, "error": ""}


func _describe_result(result: int, seconds: float) -> String:
	match result:
		HTTPRequest.RESULT_CANT_CONNECT, HTTPRequest.RESULT_CONNECTION_ERROR, HTTPRequest.RESULT_CANT_RESOLVE:
			return "Can't reach Ollama at %s. Is it running? (Look for the llama icon in the system tray.)" % server
		HTTPRequest.RESULT_TIMEOUT:
			return "Ollama took longer than %d seconds to reply." % int(seconds)
	return "The request to Ollama failed (HTTPRequest result %d)." % result
