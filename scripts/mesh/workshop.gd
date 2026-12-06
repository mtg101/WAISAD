extends Node
## Shapes for things the kit hasn't got (M9), made while the game's idle: what a narration named
## that was built as nothing or from the nearest piece ("a ruined tower", the "tents" built as
## market stalls) is queued; one at a time, the storyteller and the embedder are let go (the
## game's own), LLaMA-Mesh is loaded through the models' manager, and it gets a few tries, the
## first that passes the shape checks (mesh_check.gd) kept. Kept shapes are canon: saved in the
## world (WorldStore's "shapes", by the words for the thing), so each thing is made once. A
## narration comes first: stop() abandons the shape, and it's tried again later.
##
##   workshop.want_from(result["substitutions"])   # after each narration
##   workshop.work()                               # whenever the game's idle

## For the status line: "The story's developing: shaping a ruined tower..." ("" when it stops).
signal shaping(text: String)
## A shape was made and kept.
signal shaped(word: String)

const ObjMesh = preload("res://scripts/mesh/obj_mesh.gd")
const MeshCheck = preload("res://scripts/mesh/mesh_check.gd")
const Coverage = preload("res://scripts/spec/coverage.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## How long to leave it when the card's too full for the shape-maker, before trying again.
const REST_SECONDS := 120.0
## Tries for each thing: most shapes aren't right first time (the try-outs: a third at best).
const TRIES := 3
## The most things queued from one narration (a market's worth of things isn't all shaped).
const MOST_A_NARRATION := 3
## Kinds of stand-in a shape can replace: not ground or plants, which the kit's are better at.
const SHAPED_KINDS := ["building", "structure", "prop"]
## Words that never name a thing worth shaping (the end of "a dull grey", "the main building", "a row of").
const NOT_SHAPES := ["building", "place", "thing", "structure", "stuff", "object", "spot", "area", "grey", "gray",
	"white", "black", "red", "blue", "green", "brown", "yellow", "dull", "bright", "dark", "light", "colour", "color", "sound", "noise", "smell",
	"row", "ring", "circle", "line", "pair", "group", "cluster", "pile", "heap", "stack", "couple", "handful",
	"set", "number", "few", "lot", "dozen", "bunch", "crowd"]

## Makes the shapes (shape_maker.gd, or the fake).
var maker: Node
## The models' manager (models.gd): room on the card first.
var models: Node
## The world: kept shapes go in its "shapes".
var store: RefCounted
## The catalogue: what each stand-in is.
var catalogue: Dictionary
## Words for things waiting to be shaped, oldest first.
var queue := []
## Whether a shape's being made now.
var working := false
## Why shapes can't be made this session ("" if they can): the shape-maker wouldn't load.
var out_of_order := ""
## Called (and awaited) after the game's models are let go and before the shape-maker loads:
## the game lets go of whisper, if it started it. after_shaping puts it back.
var before_shaping: Callable
var after_shaping: Callable
var _stop := false
## When it may try again after the card was too full (ticks, ms).
var _rest_until := 0
## Words that came to nothing this session (not tried again until the next).
var _failed := {}


## Queues what a narration's substitutions name, if it's worth a shape and not made already.
func want_from(substitutions: Array) -> void:
	var kinds := {}
	for asset in catalogue.get("assets", []):
		kinds[asset["id"]] = asset.get("kind", "")
	var added := 0
	for sub in substitutions:
		if added >= MOST_A_NARRATION:
			break
		var used := str(sub.get("used", ""))
		if used != "nothing" and not SHAPED_KINDS.has(kinds.get(used, "")):
			continue
		var word := worth(str(sub.get("asked", "")))
		if word == "" or has_shape(word) or queue.has(word) or _failed.has(word) or store.data.get("designs", {}).has(word):
			continue
		queue.append(word)
		added += 1
		RunLog.write("shape_wanted", {"word": word, "instead_of": used})


## The words for a thing worth shaping ("ruined tower"), or "" if it isn't one: 1 to 3 words,
## none of them the scene, a person, a part of a building, a colour or a sound.
static func worth(asked: String) -> String:
	var words := Coverage.words(asked).filter(func(w): return w.length() > 1 and not Coverage.GENERIC_WORDS.has(w))
	if words.is_empty() or words.size() > 3 or Coverage.not_a_thing(asked) != "":
		return ""
	for w in words:
		if NOT_SHAPES.has(w) or Coverage.NOT_THINGS.has(w) or Coverage.PART_WORDS.has(w) or Coverage.PEOPLE_WORDS.has(w):
			return ""
	return " ".join(PackedStringArray(words))


## The words a thing is designed and found by: worth()'s, or a person's ("old woman", "hooded
## figure"), who can be designed (an upright creature) but isn't shaped.
static func design_words(asked: String) -> String:
	var worth_it := worth(asked)
	if worth_it != "":
		return worth_it
	var words := Coverage.words(asked).filter(func(w): return w.length() > 1 and not Coverage.GENERIC_WORDS.has(w))
	if words.is_empty() or words.size() > 3 or not words.any(func(w): return Coverage.PEOPLE_WORDS.has(w)):
		return ""
	return "" if words.any(func(w): return NOT_SHAPES.has(w) or Coverage.NOT_THINGS.has(w) or Coverage.PART_WORDS.has(w)) else " ".join(PackedStringArray(words))


func has_shape(word: String) -> bool:
	return store.data.get("shapes", {}).has(word)


## A kept shape: {"obj" (its corners and faces), "tries", "faces", "made"}; {} if there's none.
func shape(word: String) -> Dictionary:
	return store.data.get("shapes", {}).get(word, {})


func has_work() -> bool:
	return not queue.is_empty() and not working and out_of_order == "" and Time.get_ticks_msec() >= _rest_until


## Makes the next queued shape. Call when the game's idle; stop() when it isn't.
func work() -> void:
	if not has_work():
		return
	working = true
	_stop = false
	var word: String = queue[0]
	shaping.emit("The story's developing: shaping a %s..." % word)
	RunLog.write("shaping", {"word": word, "asked": maker.wording(_a(word)), "maker": maker.describe()})
	# Room on the card: the game's storyteller and embedder go (they come back with the next
	# narration), and whisper if the game started it (before_shaping), and the shape-maker comes in.
	await models.release("storyteller")
	await models.release("embedder")
	if before_shaping.is_valid():
		await before_shaping.call()
	var made := await _make(word)
	working = false
	shaping.emit("")
	if after_shaping.is_valid():
		after_shaping.call()
	if made:
		shaped.emit(word)


## The shape-maker loaded and given its tries; the first that passes is kept. Whether one was.
func _make(word: String) -> bool:
	var loaded: Dictionary = await models.ready_for("shape_maker", maker.warm_up, false)
	if loaded.get("busy", false):
		# Not now: something else has the card. It stays queued, and it's tried again later.
		_rest_until = Time.get_ticks_msec() + int(REST_SECONDS * 1000)
		RunLog.write("shape_waits", {"word": word, "seconds": REST_SECONDS})
		return false
	if not loaded["ok"]:
		# Not this word's fault: it stays queued, and nothing's shaped until the next session.
		out_of_order = str(loaded["error"])
		RunLog.write("shape_failed", {"word": word, "why": "the shape-maker didn't load: %s" % out_of_order})
		return false
	var kept := {}
	for attempt in TRIES:
		if _stop:
			break
		var made: Dictionary = await maker.make(_a(word))
		if _stop:
			break
		if not made["ok"]:
			RunLog.write("shape_try", {"word": word, "try": attempt + 1, "ms": made["ms"], "error": made["error"], "reply": str(made["text"]).left(300)})
			continue
		var lines := Array(str(made["text"]).split("\n")).map(func(l): return str(l).strip_edges()).filter(func(l): return l.begins_with("v ") or l.begins_with("f "))
		var found := MeshCheck.measure(ObjMesh.parse("\n".join(PackedStringArray(lines))))
		var problems := MeshCheck.problems(found)
		RunLog.write("shape_try", {"word": word, "try": attempt + 1, "ms": made["ms"], "faces": found["faces"], "problems": problems,
			"reply": str(made["text"]).left(300), "reply_chars": str(made["text"]).length(), "measured": found})
		if problems.is_empty():
			kept = {"obj": "\n".join(PackedStringArray(lines)), "tries": attempt + 1, "faces": found["faces"], "made": Time.get_datetime_string_from_system(false, true)}
			break
	await models.release("shape_maker")
	if _stop:
		RunLog.write("shape_stopped", {"word": word})
		return false
	if kept.is_empty():
		_give_up(word, "no try passed the checks")
		return false
	queue.pop_front()
	if not store.data.has("shapes"):
		store.data["shapes"] = {}
	store.data["shapes"][word] = kept
	store.save()
	RunLog.write("shape_made", {"word": word, "tries": kept["tries"], "faces": kept["faces"]})
	return true


## Makes the next queued shape now, even if it was resting after a full card (the dashboard).
func work_now() -> void:
	_rest_until = 0
	await work()


## Abandons the shape being made (it stays queued, for later).
func stop() -> void:
	if working and not _stop:
		_stop = true
		maker.stop()


func _give_up(word: String, why: String) -> void:
	queue.erase(word)
	_failed[word] = true
	RunLog.write("shape_failed", {"word": word, "why": why})


## "a tower", "an elephant": as the shape-maker's asked for it.
static func _a(word: String) -> String:
	return ("an " if word.left(1) in ["a", "e", "i", "o", "u"] else "a ") + word
