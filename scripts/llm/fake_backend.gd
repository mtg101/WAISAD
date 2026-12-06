extends "res://scripts/llm/llm_backend.gd"
## The fake AI: answers from canned fixtures in data/canned/, so everything runs and tests with no
## GPU or Ollama, and the same input always gives the same reply.
##
## A fixture is {"narration": "...", "spec": {...}}. The narration asked about is matched to the
## fixture whose narration shares the most words with it. Embeddings are hashed bags of words:
## deterministic, and texts sharing words come out similar, which is enough to test with.

const Prompts = preload("res://scripts/narration/prompts.gd")

const FOLDER := "res://data/canned"
const EMBED_SIZE := 256
const STOP_WORDS := ["a", "an", "the", "and", "or", "of", "to", "in", "on", "at", "as", "is", "was",
	"were", "with", "by", "for", "from", "into", "just", "his", "her", "their", "its", "it", "we", "i"]

## How long the fake "thinks" before replying (0: one frame), so tests can see what waiting looks like.
static var think_seconds := 0.0
## Replies to give instead of the fixtures, first in first out (tests: bad JSON, retries).
static var scripted: Array = []

var fixtures: Array = []
## How many sets of suggestions it's given (each set starts further along the fixtures).
var _suggested := 0


func _init(folder: String = FOLDER) -> void:
	fixtures = load_fixtures(folder)


func describe() -> String:
	return "fake"


func ask_json(messages: Array, schema: Dictionary) -> Dictionary:
	await _think()
	if str(schema.get("title", "")) == "suggestions":
		return {"ok": true, "text": JSON.stringify(suggestions()), "error": "", "ms": 0}
	if not scripted.is_empty():
		return {"ok": true, "text": str(scripted.pop_front()), "error": "", "ms": 0}
	var narration := Prompts.narration_in(messages)
	var fixture := best_fixture(narration)
	if fixture.is_empty():
		return {"ok": false, "text": "", "error": "The fake AI has no canned reply for that.", "ms": 0}
	return {"ok": true, "text": JSON.stringify(fixture["spec"], "", false), "error": "", "ms": 0}


## Suggestions for what happens next: the fixtures' own narrations (so a picked one is understood),
## a journey's for carrying on and for a change, an arrival's for arriving, and an elephant.
func suggestions() -> Dictionary:
	var journeys := fixtures.filter(func(f): return str(f["spec"].get("kind", "")) != "arrive")
	var arrivals := fixtures.filter(func(f): return str(f["spec"].get("kind", "")) == "arrive")
	_suggested += 1
	var pick := func(from: Array, n: int) -> String: return str(from[n % from.size()]["narration"]) if not from.is_empty() else ""
	return {"journey": pick.call(journeys, _suggested), "arrive": pick.call(arrivals, _suggested), "change": pick.call(journeys, _suggested + 1),
		"odd": "We passed an elephant standing by the water, watching us go by."}


func embed(texts: Array, _kind: String = "") -> Array:
	await _think()
	return texts.map(func(t): return hashed_vector(str(t)))


func warm_up() -> Dictionary:
	await _think()
	return {"ok": true, "error": "", "ms": 0}


## The fixture whose narration shares the most words with this one; {} if none shares any.
func best_fixture(narration: String) -> Dictionary:
	var words := word_set(narration)
	var best := {}
	var best_score := 0.0
	for fixture in fixtures:
		var theirs := word_set(str(fixture.get("narration", "")))
		var shared := 0
		for w in words:
			if theirs.has(w):
				shared += 1
		var union := words.size() + theirs.size() - shared
		var score := float(shared) / union if union > 0 else 0.0
		if score > best_score:
			best_score = score
			best = fixture
	return best


## Every fixture in the folder, by file name, each with its "file" added.
static func load_fixtures(folder: String) -> Array:
	var out := []
	var files := Array(DirAccess.get_files_at(folder))
	files.sort()
	for file in files:
		if not file.ends_with(".json"):
			continue
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(file)))
		if parsed is Dictionary and parsed.has("narration") and parsed.has("spec"):
			parsed["file"] = file
			out.append(parsed)
		else:
			push_warning("Not a fixture (needs narration and spec): %s" % file)
	return out


## The text's words, lower case, without the commonest small ones: {word: true}.
static func word_set(text: String) -> Dictionary:
	var out := {}
	var regex := RegEx.create_from_string("[a-z']+")
	for found in regex.search_all(text.to_lower()):
		var word := found.get_string().trim_suffix("'s").trim_prefix("'").trim_suffix("'")
		if word.length() > 1 and not STOP_WORDS.has(word):
			out[word] = true
	return out


## A deterministic stand-in embedding: each word adds to one of EMBED_SIZE slots (by its hash),
## then the vector's scaled to length 1.
static func hashed_vector(text: String) -> PackedFloat32Array:
	var v := PackedFloat32Array()
	v.resize(EMBED_SIZE)
	for word in word_set(text):
		var h := 2166136261
		for byte in str(word).to_utf8_buffer():
			h = ((h ^ byte) * 16777619) & 0xFFFFFFFF
		v[h % EMBED_SIZE] += 1.0
	var length := 0.0
	for x in v:
		length += x * x
	if length > 0.0:
		length = sqrt(length)
		for i in v.size():
			v[i] /= length
	return v


func _think() -> void:
	if think_seconds > 0.0:
		await get_tree().create_timer(think_seconds).timeout
	else:
		await get_tree().process_frame
