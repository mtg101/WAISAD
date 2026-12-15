extends RefCounted
## Our own reader (plan: "Our own reader, trained"), the quick second look where the two readers
## disagree: Qwen 3.5 4B trained on narrations Claude labelled blind (tools/reader_train.py), put
## into Ollama as a model of its own (tools/reader_to_ollama.py --game, which saves this file).
## It answers one thing, the movement, asked exactly as in its training: the question's in the file
## (with {context} and {narration} to fill in), never in code, and thinking's off as it was then.

const PATH := "res://data/trained_reader.json"
const TITLE := "movement"

## Its name in Ollama.
var model := ""
var question := ""
var moves: Array = []
## {movement: true if the traveller ends it stopped at a place}.
var stops := {}


## The saved reader; null if there's none or it doesn't make sense.
static func load_from(path: String = PATH) -> RefCounted:
	if not FileAccess.file_exists(path):
		return null
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary) or not (data.get("moves", null) is Array) or str(data.get("model", "")) == "":
		return null
	var reader = new()
	reader.model = str(data["model"])
	reader.question = str(data.get("question", ""))
	reader.moves = data["moves"]
	reader.stops = data.get("stops", {})
	if not ("{context}" in reader.question and "{narration}" in reader.question):
		return null
	return reader


## The answer's shape: one movement of its own.
func schema() -> Dictionary:
	return {"title": TITLE, "type": "object", "properties": {"movement": {"type": "string", "enum": moves}}, "required": ["movement"]}


## Asks it what a narration makes happen: {movement, stops, ms}; {} if it couldn't say.
func read(backend: Node, where: String, said: String) -> Dictionary:
	var asked := question.format({"context": where, "narration": said})
	var reply: Dictionary = await backend.ask_json([{"role": "user", "content": asked}], schema())  # list-check: not content (the chat's keys)
	if not reply.get("ok", false):
		return {}
	var data = JSON.parse_string(str(reply.get("text", "")))
	if not (data is Dictionary) or not (str(data.get("movement", "")) in moves):
		return {}
	var found := str(data["movement"])
	return {"movement": found, "stops": bool(stops.get(found, false)), "ms": reply.get("ms", 0)}
