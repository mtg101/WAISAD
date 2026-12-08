extends RefCounted
# gdlint: disable=max-line-length
## Lessons: the storyteller learning from its own retries (the game improving itself, after the
## word book). When the checks catch a mistake and a retry gets the narration right, the narration
## (as the storyteller was told it) and the spec that passed are kept. A later narration like it
## (by meaning, the embedder) has the closest kept ones put before it in the chat, as worked
## examples: the player's own kind of story, told right, with no code.
##
## The game keeps them between sessions (open(path), user://lessons.json); with no path (tests,
## the bench) none are kept or used. The bench can be given a file to use without adding to it
## (--lessons=<file>), to measure what they do: never one made from the bench's own narrations.
##
##   chat = Lessons.before(chat, await Lessons.examples(backend, narration, here))
##   await Lessons.learn(backend, narration, told, spec, here, problems)

const RunLog = preload("res://scripts/util/run_log.gd")
const KitMeaning = preload("res://scripts/spec/kit_meaning.gd")

## How alike a kept narration must be to be used. Set on embeddinggemma (6 Dec): narrations alike
## (stopping at an inn at dusk, and at a tavern at nightfall) are 0.65 to 0.71, unlike ones 0.37
## to 0.48. 0.6 let in two lessons about stopping at an inn (0.63, 0.64), both at dusk, for "we stop
## at an inn for the night", and the time stayed at dusk, copied from them (bench, 7 Dec).
const CLOSE := 0.65
## So alike it's the same narration: the new lesson replaces the old.
const SAME := 0.95
## The most put before a narration.
const TAKE := 2
## The most kept: the oldest go.
const MOST := 200

## [{"narration", "told" (the user message), "reply" (the spec, as JSON), "here" (at a place),
## "problems" (what the first try got wrong), "vector"}].
static var kept: Array = []
static var path := ""
## Whether new lessons are kept (false for a file the bench only reads).
static var adding := false


## Uses the lessons kept at `at` ("" for none), adding new ones if `add`.
static func open(at: String, add := true) -> void:
	path = at
	adding = add and at != ""
	kept = []
	if at == "" or not FileAccess.file_exists(at):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(at))
	if data is Dictionary:
		for each in data.get("lessons", []):
			if each is Dictionary and each.get("vector", null) is Array:
				var lesson: Dictionary = each.duplicate()
				lesson["vector"] = PackedFloat32Array(each["vector"])
				kept.append(lesson)


static func save() -> void:
	if path == "" or not adding:
		return
	var out := kept.map(func(l):
		var each: Dictionary = l.duplicate()
		each["vector"] = Array(l["vector"]).map(func(x): return snappedf(x, 0.0001))
		return each)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"lessons": out}))


## The kept lessons most like `narration` (at most TAKE, at least CLOSE alike, from the same kind of
## chat: at a place or not), as chat messages: the narration as told, then the spec that passed.
static func examples(backend: Node, narration: String, here: bool) -> Array:
	var same_kind := kept.filter(func(l): return bool(l.get("here", false)) == here)
	if same_kind.is_empty() or backend == null:
		return []
	var vectors: Array = await backend.embed([narration], "document")
	if vectors.size() != 1:
		return []
	var scored := []
	for lesson in same_kind:
		var closeness := KitMeaning.cosine(vectors[0], lesson["vector"])
		if closeness >= CLOSE:
			scored.append([closeness, lesson])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	var out := []
	var used := []
	for each in scored.slice(0, TAKE):
		out.append({"role": "user", "content": each[1]["told"]})
		out.append({"role": "assistant", "content": each[1]["reply"]})
		used.append({"narration": each[1]["narration"], "closeness": snappedf(each[0], 0.001)})
	if not used.is_empty():
		RunLog.write("lessons_used", {"narration": narration, "used": used})
	return out


## The chat with the examples after the system prompt, before the narration.
static func before(chat: Array, examples_now: Array) -> Array:
	return chat if examples_now.is_empty() else chat.slice(0, 1) + examples_now + chat.slice(1)


## Keeps a narration the retry got right: `told` the user message it came in, `spec` what passed,
## `problems` what the first try got wrong. One just like it already kept is replaced.
static func learn(backend: Node, narration: String, told: String, spec: Dictionary, here: bool, problems: Array) -> void:
	if not adding or backend == null:
		return
	var vectors: Array = await backend.embed([narration], "document")
	if vectors.size() != 1:
		return
	kept = kept.filter(func(l): return KitMeaning.cosine(vectors[0], l["vector"]) < SAME)
	kept.append({"narration": narration, "told": told, "reply": JSON.stringify(spec, "", false), "here": here,
		"problems": problems, "vector": vectors[0]})
	if kept.size() > MOST:
		kept = kept.slice(kept.size() - MOST)
	RunLog.write("lesson_kept", {"narration": narration, "problems": problems, "kept": kept.size()})
	save()
