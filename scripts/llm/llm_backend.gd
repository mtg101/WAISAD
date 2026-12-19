extends Node
## What every AI backend offers: a JSON reply to a chat, kept to a schema, and embeddings.
## OllamaBackend talks to the local model; FakeBackend answers from canned fixtures (tests, offline
## play). Both are Nodes (HTTP requests and frame waits need the scene tree); add one as a child.
##
## Use with await:
##   var reply := await backend.ask_json(messages, schema)   # {ok, text, error, ms}
##   var vectors := await backend.embed(["a tent"], "query")  # [PackedFloat32Array] or []


## The error of an ask that stop() cut short.
const STOPPED := "stopped"


## Stops what this backend's asking now: each ask in flight comes back at once, not ok, its error
## STOPPED. For work in the background that something more urgent wants out of the way.
func stop() -> void:
	pass


## A short name for logs and the console ("ollama waisad-storyteller", "fake").
func describe() -> String:
	return "none"


## A chat (Array of {role, content}) answered as JSON kept to the schema.
## {"ok": bool, "text": the reply, "error": why not, "ms": how long it took}.
func ask_json(_messages: Array, _schema: Dictionary) -> Dictionary:
	await get_tree().process_frame
	return {"ok": false, "text": "", "error": "no backend", "ms": 0}


## One vector per text, in order; [] if there are none to be had.
## kind: "query" (what's being looked for) or "document" (what's searched), for models that
## mark each differently; "" for neither.
func embed(_texts: Array, _kind: String = "") -> Array:
	await get_tree().process_frame
	return []


## Gets the model ready (loads it), so the first real request isn't slowed by loading.
## {"ok": bool, "error": String, "ms": int}.
func warm_up() -> Dictionary:
	await get_tree().process_frame
	return {"ok": true, "error": "", "ms": 0}
