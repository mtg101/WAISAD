extends RefCounted
# gdlint: disable=max-line-length
## The word book: what the game has learned words are, from the storyteller, so the checks don't
## need a hand-made list for every word (the golden rules: the AI does it, not more code). A word
## the checks' lists don't know (Coverage.unknown) is asked about once, with the narration it came
## in: does it name anything at all (a word that only describes or does is "not a noun", kept as
## not a thing)? If so, is it a thing to build, not a thing (a sound, a feeling, part of a body...),
## a person, part of the way, or a place? Every word asked must be answered. The answer is kept, and the checks read it as they read their lists
## (Coverage.not_thing_word, Coverage.is_person, SpecRules). The designer's "not a thing" is kept
## too, for a word the book doesn't know yet. The hand lists still come first: the book only adds.
##
## The game keeps it between sessions (open(path), user://word_book.json); with no path (tests, the
## bench) it's learned afresh each run and not saved. A book learned with another question (RULES)
## starts again, the old one kept beside it (word_book.before.json), as lessons are judged again.
##
##   await WordBook.learn(backend, narration, ["rustling", "gallows"])
##   WordBook.is_a("rustling", "not_thing")   # true, if that's what was said

const RunLog = preload("res://scripts/util/run_log.gd")

## What a word can be.
const KINDS := ["thing", "not_thing", "person", "way", "place"]
## The answer for a word that names nothing: kept as not_thing.
const NOT_A_NOUN := "not_a_noun"
## Words that stand for something said, or say where or which: never asked about (learn() answers them itself) (the third night's
## word book called "it", "with" and "saw" people, "that" and "those" things, "here" and "there"
## places).
const LITTLE_WORDS := ["it", "its", "they", "them", "their", "he", "him", "his", "she", "her", "we", "us", "our", "you", "your", "i", "me", "my",
	"this", "that", "these", "those", "which", "who", "whom", "what", "whoever", "whatever", "with", "without", "saw", "see", "seen", "here",
	"there", "then", "than", "one", "ones", "some", "any", "all", "each", "both", "something", "someone", "anything", "anyone", "nothing"]
## The most words asked about at once.
const MOST := 8
const RULES := """You sort words from a traveller's story for a game that builds, from simple shapes, the things the story names. For each word, as it is used in the narration, say what it is.
First: does the word, there, name something (a noun)? If it only describes something (mossy, crooked, painted, tiled, bearded, cloaked, tall, broken), says what something does or did (leaning, sits, ride, trotting, waving, hung, burnt), or is a little word (we, onward, behind, beyond, here, along), it is:
- not_a_noun: it names nothing. A describing word before a noun is not_a_noun even when the noun is a thing (in "a painted wagon", painted is not_a_noun and wagon is a thing).
If it does name something, it is one of:
- person: anyone other than the traveller, one or many, however described, whatever they do or wear: never a thing (a ferryman, a traveller met on the road, a figure, a crowd, a band of pilgrims, a column of soldiers on the march).
- thing: something solid you could see standing there, that could be built: an object, a building, a structure, an animal, a vehicle, a plant or crop by any name (a gallows, a fountain, a torch, a tortoise, a statue, a cart, a beehive, a fern, Moonpetal).
- not_thing: nothing solid and separate to build: a sound, a smell, a light, a shadow, a feeling, a mood, a quality, the weather, a time, an amount or an arrangement, a part of a body or of clothing, writing, or a part of a plant (a rustling, a scent, a mixture, a glint, a sleeve, a twig).
- way: a part of the road, track or river the traveller is on (a ford, a fork, a verge, a bend, a lay-by, a junction).
- place: a kind of place the traveller could arrive at, or the name of one (a priory, a hermitage, a quay, a hamlet, Ashby).
Every word given, once each."""

## {word: kind}: what's been learned.
static var words: Dictionary = {}
## Where it's kept ("" for nowhere).
static var path := ""


## Uses the book kept at `at` ("" for none: it's learned afresh and not saved).
static func open(at: String) -> void:
	path = at
	words = {}
	if at == "" or not FileAccess.file_exists(at):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(at))
	if data is Dictionary and str(data.get("question", "")) != question():
		DirAccess.copy_absolute(at, at.get_basename() + ".before.json")
		RunLog.write("word_book_again", {"had": (data.get("words", {}) as Dictionary).size()})
		return
	if data is Dictionary:
		for word in data.get("words", {}):
			if KINDS.has(str(data["words"][word])):
				words[str(word)] = str(data["words"][word])


static func save() -> void:
	if path == "":
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"question": question(), "words": words}, "\t", true))


## Which question the book was learned with: a new one starts the book again.
static func question() -> String:
	return RULES.md5_text()


## Whether the book says `word` is a `kind`.
static func is_a(word: String, kind: String) -> bool:
	return str(words.get(word, "")) == kind


## The words the book doesn't know yet.
static func unknown_to(asked: Array) -> Array:
	var out := []
	for word in asked:
		if not words.has(str(word)) and not out.has(str(word)):
			out.append(str(word))
	return out


## Keeps what `word` is, unless the book knows already. Returns whether it was kept.
static func teach(word: String, kind: String, from := "asked") -> bool:
	if word == "" or words.has(word) or not KINDS.has(kind):
		return false
	words[word] = kind
	RunLog.write("word_learned", {"word": word, "is": kind, "from": from})
	return true


## Asks the storyteller what the words it doesn't know are (at most MOST), and keeps the answers
## for words that were asked and are in the narration. Little words (LITTLE_WORDS) aren't asked:
## they're not things, and aren't kept. Returns {word: kind} learned now.
static func learn(backend: Node, narration: String, asked: Array) -> Dictionary:
	var out := {}
	for word in unknown_to(asked).filter(func(w): return LITTLE_WORDS.has(w)):
		out[word] = "not_thing"
	var ask := unknown_to(asked).filter(func(w): return not LITTLE_WORDS.has(w)).slice(0, MOST)
	if ask.is_empty() or backend == null:
		return out
	var messages := [{"role": "system", "content": RULES},
		{"role": "user", "content": "Narration: %s\nWords: %s" % [narration, ", ".join(PackedStringArray(ask))]}]
	var reply: Dictionary = await backend.ask_json(messages, schema(ask))
	var parsed = JSON.parse_string(str(reply.get("text", ""))) if reply.get("ok", false) else null
	var lower := narration.to_lower()
	var said = parsed.get("words", {}) if parsed is Dictionary else {}
	if said is Dictionary:
		for each in said:
			var word := str(each).to_lower().strip_edges()
			var kind := str(said[each])
			kind = "not_thing" if kind == NOT_A_NOUN else kind
			if ask.has(word) and lower.contains(word) and teach(word, kind):
				out[word] = words[word]
	RunLog.write("word_book", {"asked": ask, "learned": out, "ms": int(reply.get("ms", 0)), "ok": parsed is Dictionary})
	if not out.is_empty():
		save()
	return out


## The answer: every word asked, each with what it is (so none can be left out).
static func schema(ask: Array) -> Dictionary:
	var each := {}
	for word in ask:
		each[word] = {"type": "string", "enum": [NOT_A_NOUN] + KINDS}
	return {"title": "word_book", "type": "object", "required": ["words"], "properties": {
		"words": {"type": "object", "required": ask, "properties": each}}}
