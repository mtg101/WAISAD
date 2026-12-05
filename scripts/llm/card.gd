extends Node
## What's on the graphics card: memory in use (nvidia-smi) and what Ollama has loaded, and how
## much of each model is on the card (/api/ps: a model short of the card is partly in ordinary
## memory, "spilled"). Models (models.gd) asks it before loading anything; tests use FakeCard.

## 127.0.0.1 rather than "localhost" (see ollama_backend.gd).
@export var server := "http://127.0.0.1:11434"


## {"ok", "used_mb", "total_mb", "error"}. Reading it takes about a tenth of a second (it runs
## nvidia-smi), so it's only read when something's about to load.
func memory() -> Dictionary:
	var output := []
	var code := OS.execute("nvidia-smi", ["--query-gpu=memory.used,memory.total", "--format=csv,noheader,nounits"], output, true)
	if code != 0 or output.is_empty():
		return {"ok": false, "used_mb": 0, "total_mb": 0, "error": "nvidia-smi didn't answer"}
	return parse_memory(str(output[0]))


## nvidia-smi's "9477, 12288" as {"ok", "used_mb", "total_mb", "error"} (the first card's).
static func parse_memory(text: String) -> Dictionary:
	var parts := text.strip_edges().split("\n")[0].split(",")
	if parts.size() < 2 or not parts[0].strip_edges().is_valid_int() or not parts[1].strip_edges().is_valid_int():
		return {"ok": false, "used_mb": 0, "total_mb": 0, "error": "nvidia-smi said something unexpected: " + text.left(80)}
	return {"ok": true, "used_mb": int(parts[0]), "total_mb": int(parts[1]), "error": ""}


## What Ollama has loaded: {"ok", "models": [{"name", "mb" (all of it), "card_mb" (on the card)}]}.
func loaded() -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 5.0
	add_child(http)
	if http.request(server + "/api/ps") != OK:
		http.queue_free()
		return {"ok": false, "models": []}
	var result: Array = await http.request_completed
	http.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS or int(result[1]) != 200:
		return {"ok": false, "models": []}
	return {"ok": true, "models": parse_loaded(JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8()))}


## /api/ps's reply as [{"name", "mb", "card_mb"}].
static func parse_loaded(data: Variant) -> Array:
	var out := []
	if not (data is Dictionary) or not (data.get("models", null) is Array):
		return out
	for m in data["models"]:
		if m is Dictionary:
			out.append({"name": str(m.get("name", "")), "mb": int(float(m.get("size", 0)) / 1048576.0),
				"card_mb": int(float(m.get("size_vram", 0)) / 1048576.0)})
	return out


## Tells Ollama to let a model go now (keep_alive 0). Only ever for a model the game loaded.
func unload(model_name: String, embedder := false) -> void:
	var http := HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var path := "/api/embed" if embedder else "/api/generate"
	var body := {"model": model_name, "keep_alive": 0}
	if embedder:
		body["input"] = []
	if http.request(server + path, PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		http.queue_free()
		return
	await http.request_completed
	http.queue_free()


## Lets go of a model there and then, waiting at most `seconds` (for quitting, when there are no
## more frames to wait on a request). Whether Ollama said yes.
func unload_now(model_name: String, embedder := false, seconds := 2.0) -> bool:
	var address := server.trim_prefix("http://")
	var client := HTTPClient.new()
	if client.connect_to_host(address.get_slice(":", 0), int(address.get_slice(":", 1))) != OK:
		return false
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	while client.get_status() in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING]:
		if Time.get_ticks_msec() > deadline:
			return false
		client.poll()
		OS.delay_msec(5)
	if client.get_status() != HTTPClient.STATUS_CONNECTED:
		return false
	var body := {"model": model_name, "keep_alive": 0}
	if embedder:
		body["input"] = []
	var path := "/api/embed" if embedder else "/api/generate"
	if client.request(HTTPClient.METHOD_POST, path, PackedStringArray(["Content-Type: application/json"]), JSON.stringify(body)) != OK:
		return false
	while client.get_status() == HTTPClient.STATUS_REQUESTING:
		if Time.get_ticks_msec() > deadline:
			return false
		client.poll()
		OS.delay_msec(5)
	var ok := client.has_response() and client.get_response_code() == 200
	client.close()
	return ok


## A model's entry in loaded()'s list, by name ("embeddinggemma" finds "embeddinggemma:latest"); {}.
static func find(models: Array, model_name: String) -> Dictionary:
	for m in models:
		var there := str(m["name"])
		if there == model_name or there == model_name + ":latest":
			return m
	return {}
