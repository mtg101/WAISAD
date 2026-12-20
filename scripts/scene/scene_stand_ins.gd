extends Node
# gdlint: disable=max-line-length
## A like thing stands in: a thing said but not yet made is drawn as the nearest thing already made
## ("a church with tall windows" as the stone church, "a birch" as the tree) instead of blocks, till
## its own shape is made (plan-details.md, "A like thing stands in"). Golden rules 2 and 5:
## something rough and right at once.
##
## How the like thing is found: the embedder (embeddinggemma, on the processor so the card's left
## to making) shortlists the made things nearest by meaning, then the storyteller picks the one
## that would pass for it, or none. Measured 20 Dec on 30 new things against the 61 made
## (tools/stand_in_try.py): the embedder alone can't tell (a wooden fence nearest a wooden bench at
## 0.73, a tavern nearest the stone inn at 0.59); the storyteller picking from its shortlist was
## right for 23 of 30. Asked only while the storyteller's free; about 0.3 s an ask.
##
## A child of the game. The game calls want(words) for each thing said and not made; the stand-in
## goes in game.designs[words].stand_in (a .glb), and the scenes that have it are drawn again.
## Logged: `stand_in` (the words, the shortlist, what was picked, ms).

const RunLog = preload("res://scripts/util/run_log.gd")

const TITLE := "stand in"
## The made things shortlisted for the storyteller, nearest first; none further than NEAR (cosine:
## below it, nothing was ever a fit, "a haystack" nearest "a tree" at 0.50).
const SHORTLIST := 6
const NEAR := 0.5
const ASK := "A thing has just been named in a scene, and its 3D shape isn't made yet. Below are shapes already made. Which one would look most like it, seen from the road, to stand in until its own is made? It must be the same kind of thing (a cottage for a house, a stone well for a broken well), not just share a word. Answer \"none\" if none of them is the same kind of thing: an animal never stands in for a building, nor a building for a plant."

## The game: designs, maker (its kept shapes), reading, ride. Set before it's added.
var game: Node
## Asks the storyteller and embeds (its embed_options put the embedder on the processor).
var backend: Node
var busy := false
var _waiting: Array[String] = []
## {words: vector} for each made thing embedded so far.
var _vectors := {}


## A thing said and not made: a stand-in looked for, unless it has one.
func want(words: String) -> void:
	if not _waiting.has(words) and not game.designs.get(words, {}).has("stand_in"):
		_waiting.append(words)


func _process(_delta: float) -> void:
	if not busy and not _waiting.is_empty() and backend != null and not game.reading:
		_next()


func _next() -> void:
	busy = true
	var words: String = _waiting.pop_front()
	var started := Time.get_ticks_msec()
	var shortlist := await _nearest(words)
	var picked := "none"
	if not shortlist.is_empty() and not game.maker.kept.has(words):
		picked = await ask(backend, words, shortlist)
	RunLog.write("stand_in", {"words": words, "shortlist": shortlist, "picked": picked, "ms": Time.get_ticks_msec() - started})
	if picked != "none" and not game.maker.kept.has(words):
		game.designs[words] = game.designs.get(words, {}).merged({"stand_in": game.maker.kept[picked]}, true)
		for node in game.ride.wanting(words):
			game.ride.redraw(node, words)
	busy = false


## The made things nearest the words by meaning, nearest first, no further than NEAR.
func _nearest(words: String) -> Array:
	var made: Array = game.maker.kept.keys().filter(func(w): return w != words)
	var fresh: Array = made.filter(func(w): return not _vectors.has(w))
	var vectors: Array = await backend.embed(fresh + [words], "document")
	if vectors.size() != fresh.size() + 1:
		return []
	for i in fresh.size():
		_vectors[fresh[i]] = vectors[i]
	var near := []
	for w in made:
		var close := cosine(vectors[-1], _vectors[w])
		if close >= NEAR:
			near.append([close, w])
	near.sort_custom(func(a, b): return a[0] > b[0])
	return near.slice(0, SHORTLIST).map(func(pair): return pair[1])


## The storyteller's pick from the shortlist ("none" if none would do, or the ask failed).
static func ask(asked: Node, words: String, shortlist: Array) -> String:
	var schema := {"title": TITLE, "type": "object", "properties": {"stand_in": {"type": "string", "enum": shortlist + ["none"]}}, "required": ["stand_in"]}
	var messages := [{"role": "system", "content": ASK}, {"role": "user", "content": "Named: %s\nMade: %s" % [words, "; ".join(shortlist)]}]  # list-check: not content (a chat message's keys)
	var reply: Dictionary = await asked.ask_json(messages, schema)
	var parsed = JSON.parse_string(str(reply.get("text", ""))) if reply.get("ok", false) else null
	var picked := str(parsed.get("stand_in", "none")) if parsed is Dictionary else "none"
	return picked if shortlist.has(picked) else "none"


static func cosine(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var dot := 0.0
	var aa := 0.0
	var bb := 0.0
	for i in mini(a.size(), b.size()):
		dot += a[i] * b[i]
		aa += a[i] * a[i]
		bb += b[i] * b[i]
	return dot / sqrt(aa * bb) if aa > 0.0 and bb > 0.0 else 0.0


## The shapes a design keeps when it's designed again: its made shape and its stand-in.
static func shapes_of(design: Dictionary) -> Dictionary:
	var kept := {}
	for key in ["made", "stand_in"]:  # list-check: not content (a design's own keys)
		if design.has(key):
			kept[key] = design[key]
	return kept
