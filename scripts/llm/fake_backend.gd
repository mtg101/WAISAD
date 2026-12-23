extends "res://scripts/llm/llm_backend.gd"
## The fake AI: answers from canned fixtures in data/canned/, so everything runs and tests with no
## GPU or Ollama, and the same input always gives the same reply.
##
## A fixture is {"narration": "...", "spec": {...}}. The narration asked about is matched to the
## fixture whose narration shares the most words with it. Embeddings are hashed bags of words:
## deterministic, and texts sharing words come out similar, which is enough to test with.

const Prompts = preload("res://scripts/narration/prompts.gd")
const Language = preload("res://scripts/narration/language.gd")
const FakeVisit = preload("res://scripts/llm/fake_visit.gd")
const Suggestions = preload("res://scripts/narration/suggestions.gd")

const FOLDER := "res://data/canned"
const EMBED_SIZE := 256
const STOP_WORDS := ["a", "an", "the", "and", "or", "of", "to", "in", "on", "at", "as", "is", "was",
	"were", "with", "by", "for", "from", "into", "just", "his", "her", "their", "its", "it", "we", "i"]

## How long the fake "thinks" before replying (0: one frame), so tests can see what waiting looks like.
static var think_seconds := 0.0
## Replies to give instead of the fixtures, first in first out (tests: bad JSON, retries).
static var scripted: Array = []
## What's seen on a journey, when asked (sightings.gd): none unless a test says.
static var sighted: Array = []
## Where the language's answer leaves the traveller (Language.STILL_TRAVELLING or STOPPED), if a
## test says; otherwise as the reply that follows it will: the next scripted one's kind, or the
## matching fixture's.
static var language_ends := ""
## A test's own language answer (the scene game's), in place of the empty one; "ends" as above.
static var language_answer := {}
## The name a place is given when asked (scene_place_names.gd): "", none, by default.
static var place_name := ""
## The storybook's joining sentences for a way (scene_storybook.gd).
static var joining := "And so the way went on."
## The last language prompt asked (tests read what the storyteller was told).
static var asked_language := ""
## What's expected round a scene, when asked (scene_expected.gd): nothing unless a test says.
static var expected := {}
## Our own reader's answer, when asked the movement (trained_reader.gd): on the way unless a test says.
static var movement := "travelling_on"

var fixtures: Array = []
## How many sets of suggestions it's given (each set starts further along the fixtures).
var _suggested := 0
## How many times stop() has been called: an ask that sees it change while thinking is stopped.
var _stops := 0


func _init(folder: String = FOLDER) -> void:
	fixtures = load_fixtures(folder)


func describe() -> String:
	return "fake"


func ask_json(messages: Array, schema: Dictionary) -> Dictionary:
	if not await _think():
		return {"ok": false, "text": "", "error": STOPPED, "ms": 0}
	var title := str(schema.get("title", ""))
	# Suggestions and sightings come first, so a test's scripted narrations aren't used up by them.
	var text := JSON.stringify(suggestions(messages)) if title == "suggestions" else (JSON.stringify({"things": sighted}) if title == "sightings" else "")
	if title == "place name":
		text = JSON.stringify({"name": place_name})  # "": the place keeps its words
	if title == Language.TITLE:
		text = JSON.stringify(_shaped(language(messages), schema), "", false)
	if title == "movement":
		text = JSON.stringify({"movement": movement})
	if title == "design":
		text = JSON.stringify(scene_design(), "", false)
	if title == "stand in":
		text = JSON.stringify({"stand_in": schema["properties"]["stand_in"]["enum"][0]})
	if title == "expected":
		text = JSON.stringify(_shaped(expected, schema), "", false)
	if title == "sound":
		text = JSON.stringify({"sound": schema["properties"]["sound"]["enum"][0]})  # the nearest on the shortlist
	if title == "picture prompt":
		text = JSON.stringify({"prompt": "a plain wooden post, whole, on a white background"})
	if title == "storybook":
		text = JSON.stringify({"joining": joining})
	if title == "traveller":
		text = JSON.stringify({"quest": "Carry a letter to the sea.", "narration": suggestions()["journey"]})
	if text == "" and not scripted.is_empty():
		text = str(scripted.pop_front())
	elif text == "" and title in ["family", "thing"]:
		text = JSON.stringify(designed(title))
	elif text == "":
		text = FakeVisit.reply(messages)
	if text != "":
		return {"ok": true, "text": text, "error": "", "ms": 0}
	var narration := Prompts.narration_in(messages)
	var fixture := best_fixture(narration)
	if fixture.is_empty():
		return {"ok": false, "text": "", "error": "The fake AI has no canned reply for that.", "ms": 0}
	return {"ok": true, "text": JSON.stringify(fixture["spec"], "", false), "error": "", "ms": 0}


## The language's answer to a narration: where the traveller ends, as the spec that follows says
## (an arrival stops), and nothing built yet.
func language(messages: Array) -> Dictionary:
	var narration := Language.narration_in(messages)
	asked_language = str(messages[-1].get("content", "")) if not messages.is_empty() else ""
	var ends := language_ends
	if ends == "":
		var next: Dictionary = best_fixture(narration).get("spec", {})
		for reply in scripted:
			var parsed = JSON.parse_string(str(reply))
			if parsed is Dictionary and parsed.has("kind"):
				next = parsed
				break
		ends = Language.STOPPED if str(next.get("kind", "")) == "arrive" else Language.STILL_TRAVELLING
	if not language_answer.is_empty():
		var given := language_answer.duplicate(true)
		given["reading"] = narration
		if language_ends != "" or not given.has("ends"):
			given["ends"] = ends
		return given
	return {"reading": narration, "ends": ends, "somewhere_new": ends == Language.STOPPED, "place": "", "riding": Language.FIRST_RIDE, "riding_size_m": [],
		"stretches": [], "ground": [], "things": [], "particles": [],
		"light": {"sun_height_deg": 40, "sky_colour": "#87ceeb", "cloud": 0.2, "haze": 0.1}, "only_mentioned": []}


## A language answer as Ollama shapes it to the schema: every field the schema asks for is there, an
## empty one where the answer scripted doesn't say ('' for words, 0, false, none), down through
## its things and grounds (already_there from draft 27, the ride's size from 37, own_ground, the
## weather and what's heard from 39).
static func _shaped(answer: Variant, schema: Dictionary) -> Variant:
	if answer is Dictionary and schema.get("type", "") == "object":
		var out: Dictionary = (answer as Dictionary).duplicate(true)
		var props: Dictionary = schema.get("properties", {})
		for key in schema.get("required", []):
			if not out.has(key) and props.has(key):
				out[key] = _empty(props[key])
		for key in out:
			if props.has(key):
				out[key] = _shaped(out[key], props[key])
		return out
	if answer is Array and schema.get("type", "") == "array" and schema.get("items", {}) is Dictionary:
		return (answer as Array).map(func(each: Variant) -> Variant: return _shaped(each, schema["items"]))
	return answer


static func _empty(schema: Dictionary) -> Variant:
	match str(schema.get("type", "")):
		"object":
			return _shaped({}, schema)
		"array":
			return []
		"number", "integer":
			return 0
		"boolean":
			return false
	return schema["enum"][0] if schema.get("enum", []) is Array and not schema.get("enum", []).is_empty() else ""  # one of the choices: the first


## A scene's thing designed (SceneDesigns.ask): a post with a ball on top.
static func scene_design() -> Dictionary:
	return {"looks": "a post with a ball on top", "parts": [
		{"part": "post", "shape": "cylinder", "size_m": [0.3, 2.0, 0.3], "at_m": [0, 0, 0], "turn_deg": [0, 0, 0], "colour": "#806040"},
		{"part": "ball", "shape": "sphere", "size_m": [0.6, 0.6, 0.6], "at_m": [0, 2.0, 0], "turn_deg": [0, 0, 0], "colour": "#c0a060"}]}


## A thing designed (Designer.design_thing): no family, then three parts, a post with a ball on
## top and a board on its front.
func designed(step: String) -> Dictionary:
	if step == "family":
		return {"sketch": "a post with a ball on top and a board on its front", "family": "none"}
	var part := func(n: String, shape: String, size: Array, on: String, side: String) -> Dictionary:
		return {"name": n, "shape": shape, "material": "wood", "colour": "#806040", "size": size, "on": on, "side": side, "count": 1, "rows": 1, "facing": "up"}
	return {"sketch": "a post with a ball on top", "parts": [part.call("post", "cylinder", [0.4, 2.0, 0.4], "ground", "top"),
		part.call("ball", "sphere", [0.6, 0.6, 0.6], "post", "top"), part.call("board", "box", [0.8, 0.5, 0.1], "post", "front")]}


## Suggestions for what happens next: the fixtures' own narrations (so a picked one is understood),
## a journey's for carrying on and for a change, an arrival's for arriving, and an elephant. Stopped
## at a place: going to its first three things (or the yard), leaving, a forge, night falling, the
## elephant turning up, and an arrival's for going on somewhere new.
func suggestions(messages: Array = []) -> Dictionary:
	var journeys := fixtures.filter(func(f): return str(f["spec"].get("kind", "")) != "arrive")
	var arrivals := fixtures.filter(func(f): return str(f["spec"].get("kind", "")) == "arrive")
	_suggested += 1
	var pick := func(from: Array, n: int) -> String: return str(from[n % from.size()]["narration"]) if not from.is_empty() else ""
	var system := str(messages[0].get("content", "")) if not messages.is_empty() else ""
	if not system.contains(Suggestions.STOPPED):
		return {"journey": pick.call(journeys, _suggested), "arrive": pick.call(arrivals, _suggested), "change": pick.call(journeys, _suggested + 1),
			"odd": "We passed an elephant standing by the water, watching us go by."}
	var content := str(messages[-1].get("content", ""))
	var at := content.find(Suggestions.THINGS)
	var listed := content.substr(at + Suggestions.THINGS.length()).get_slice("\n", 0).trim_suffix(".")
	var things := listed.split(", ", false) if at >= 0 else PackedStringArray(["yard"])
	var out := {"leave": "We leave and set off along the road again.", "visit_new": "Let's go to the forge.",
		"change": "Night falls while we're here, and lamps are lit in the windows.", "odd": "An elephant wanders in and stands watching us.",
		"move_on": pick.call(arrivals, _suggested)}
	for i in 3:
		out["visit_%d" % (i + 1)] = "Let's go to the %s." % things[i % things.size()].replace("_", " ")
	return out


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


func stop() -> void:
	_stops += 1


## Waits think_seconds (at least a frame): false if stopped meanwhile.
func _think() -> bool:
	var was := _stops
	var until := Time.get_ticks_msec() + int(think_seconds * 1000.0)
	await get_tree().process_frame
	while Time.get_ticks_msec() < until and _stops == was:
		await get_tree().process_frame
	return _stops == was
