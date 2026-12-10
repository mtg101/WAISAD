extends RefCounted
# gdlint: disable=max-line-length
## Lessons: the storyteller learning from its own retries (the game improving itself, after the
## word book). When the checks catch a mistake and a retry gets the narration right, the narration
## (as the storyteller was told it) and the spec that passed are kept. A later narration like it
## (by meaning, the embedder) has the closest kept ones put before it in the chat, as worked
## examples: the player's own kind of story, told right, with no code.
##
## Kept but not shown since the third night (10 Dec): first tries were less often right with a
## lesson than without (SHOWN). They're still kept, for the morning report and the bench (which
## can still show a file of them, to measure).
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
## Whether the game shows lessons. Off since the third night (10 Dec, 2,457 narrations): first tries
## right at a place 87% with a lesson, 95% without; on the way 89% and 90%; and the closer the
## lesson the worse (57% above 0.80 alike), as if the model copies the old answer instead of reading
## the new narration. The code's mends had taken the common mistakes; what's left, lessons mislead on.
const SHOWN := false
## The most put before a narration.
const TAKE := 2
## The most kept: the oldest go.
const MOST := 200
## The code that judges a narration: when it changes, a lesson is judged again before it's used
## (examples(), with NarrationService.still_right), as a lesson is only as good as the check that
## passed it.
const CHECKS := ["res://scripts/narration/narration_service.gd", "res://scripts/spec/spec_rules.gd", "res://scripts/spec/coverage.gd",
	"res://scripts/spec/spec_repair.gd", "res://scripts/spec/schema_check.gd", "res://scripts/narration/mends.gd"]

## [{"narration", "told" (the user message), "reply" (the spec, as JSON), "here" (at a place),
## "problems" (what the first try got wrong), "first" (its reply), "place" and "where" (where the
## traveller was), "checks" (the checks it was judged by: checks_now()), "vector"}].
static var kept: Array = []
static var path := ""
## Whether new lessons are kept (false for a file the bench only reads).
static var adding := false
## Whether they're put before a narration (SHOWN for the game; the bench's --lessons shows them).
static var showing := false
static var _checks_now := ""


## Uses the lessons kept at `at` ("" for none), adding new ones if `add`, showing them if `show`.
static func open(at: String, add := true, show := SHOWN) -> void:
	path = at
	adding = add and at != ""
	showing = show and at != ""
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


## The checks as they are: the code that judges a narration, fingerprinted.
static func checks_now() -> String:
	if _checks_now == "":
		_checks_now = "".join(PackedStringArray(CHECKS.map(func(f): return FileAccess.get_md5(f)))).md5_text()
	return _checks_now


## The kept lessons most like `narration` (at most TAKE, at least CLOSE alike, from the same kind of
## chat: at a place or not), as chat messages: the narration as told, then the spec that passed.
## `still_right` (NarrationService.still_right): a lesson kept under other checks is judged again
## first, and dropped if it's no longer right. None when they aren't shown (showing).
static func examples(backend: Node, narration: String, here: bool, still_right := Callable()) -> Array:
	if not showing:
		return []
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
	var rechecked := []
	var dropped := []
	for each in scored:
		if used.size() >= TAKE:
			break
		var lesson: Dictionary = each[1]
		if still_right.is_valid() and str(lesson.get("checks", "")) != checks_now():
			rechecked.append(lesson["narration"])
			if not await still_right.call(lesson):
				dropped.append(lesson["narration"])
				kept.erase(lesson)
				continue
			lesson["checks"] = checks_now()
		out.append({"role": "user", "content": each[1]["told"]})
		out.append({"role": "assistant", "content": each[1]["reply"]})
		used.append({"narration": each[1]["narration"], "closeness": snappedf(each[0], 0.001)})
	if not used.is_empty():
		RunLog.write("lessons_used", {"narration": narration, "used": used})
	if not rechecked.is_empty():
		RunLog.write("lessons_rechecked", {"checked": rechecked.size(), "dropped": dropped, "kept": kept.size()})
		save()
	return out


## The chat with the examples after the system prompt, before the narration.
static func before(chat: Array, examples_now: Array) -> Array:
	return chat if examples_now.is_empty() else chat.slice(0, 1) + examples_now + chat.slice(1)


## Keeps a narration the retry got right: `told` the user message it came in, `spec` what passed,
## `problems` what the first try got wrong. One just like it already kept is replaced.
## `more`: {"first": the first reply, "place", "where"}, so it can be judged again.
static func learn(backend: Node, narration: String, told: String, spec: Dictionary, here: bool, problems: Array, more := {}) -> void:
	if not adding or backend == null:
		return
	var vectors: Array = await backend.embed([narration], "document")
	if vectors.size() != 1:
		return
	kept = kept.filter(func(l): return KitMeaning.cosine(vectors[0], l["vector"]) < SAME)
	kept.append({"narration": narration, "told": told, "reply": JSON.stringify(spec, "", false), "here": here,
		"problems": problems, "first": str(more.get("first", "")), "place": more.get("place", {}), "where": str(more.get("where", "")),
		"checks": checks_now(), "vector": vectors[0]})
	if kept.size() > MOST:
		kept = kept.slice(kept.size() - MOST)
	RunLog.write("lesson_kept", {"narration": narration, "problems": problems, "kept": kept.size()})
	save()
