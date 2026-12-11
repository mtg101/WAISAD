extends RefCounted
## Does the world match the words? Checks a spec against the narration it came from, using each
## catalogue asset's "words" (what players call it):
## - missing: a thing the player named ("the carriage pulled in") that isn't built or substituted
##   (on a journey or a visit, not the traveller's own ride: "our carriage", own());
## - mismatched: a feature named for one thing but built from another ("stables" from the inn);
## - detected substitutions: a feature named for something not in the catalogue ("station" built
##   from the stable), which the model didn't own up to: logged like the ones it did.
## - named things the kit hasn't got: "a hovercraft", "a ruined tower", anything named with "a" or
##   "an" none of whose words the catalogue knows (or are scenery, a place, the time, the
##   weather, a person or part of a building): built as nothing, logged as detected substitutions.
##   On a journey that's the only way to catch them (there are no feature names).
## Declared substitutions that aren't (asking for an inn and getting the inn) are dropped.
## Words the catalogue's lists don't know can be matched by meaning first (KitMeaning, M9): those
## it's sure of count as the entry's words ("hovel" as the hut's); the rest are logged with their
## nearest entry.

const SpecSchema = preload("res://scripts/spec/spec_schema.gd")
## Little words that are never things (pronouns, "this", "with", "saw", "here"...).
const LITTLE_WORDS := ["it", "its", "they", "them", "their", "he", "him", "his", "she", "her", "we", "us", "our", "you", "your", "i", "me", "my",
	"this", "that", "these", "those", "which", "who", "whom", "what", "whoever", "whatever", "with", "without", "saw", "see", "seen", "here",
	"there", "then", "than", "one", "ones", "some", "any", "all", "each", "both", "something", "someone", "anything", "anyone", "nothing"]

## Feature-id words that say where or which, not what.
const GENERIC_WORDS := ["main", "front", "back", "rear", "side", "left", "right", "north", "south", "east",
	"west", "old", "new", "small", "big", "large", "little", "near", "far", "upper", "lower", "inner",
	"outer", "first", "second", "third", "the", "of", "and", "by", "at", "a"]
## Kinds of asset a journey passes rather than leaves from: a travel narration naming an inn is
## usually setting off from it, so buildings and ground aren't expected to be built on the way.
const PASSABLE_KINDS := ["structure", "prop", "foliage"]
## What a journey travels in: on the move it's the mode, not something passed.
const VEHICLES := ["carriage", "rowing_boat"]
## Before a thing, words that say it isn't here now (not_here): left, not gone to, wished or asked about.
const NOT_HERE_BEFORE := ("\\b(?:left|leaving|since|don't|do not|didn't|did not|never|won't|without|hoping for|hope for|hopes for"
	+ "|asking about|ask about|asks about|asked about|talk of|talking about|told us about|tells us about|wondering about"
	+ "|in search of|looking for|dreaming of|thinking of)(?: (?!and |but |then )[\\w']+){0,5} $")
## After it, in its clause: before now ("the inn where we stopped earlier", "a fire the night before").
const NOT_HERE_AFTER := "\\b(?:yesterday|earlier|ago|last night|this morning|the (?:night|day|evening|morning) before|we passed|we left|we'd|we had)\\b"
## Words for people: a feature named for one is a person built as a thing (no "innkeeper" inns).
const PEOPLE_WORDS := ["person", "people", "man", "woman", "men", "women", "child", "children", "boy", "girl",
	"wife", "husband", "driver", "traveller", "traveler", "guest", "stranger", "contact", "guard", "soldier",
	"merchant", "seller", "farmer", "priest", "monk", "landlord", "landlady", "host", "maid", "servant", "crowd",
	"patron", "villager", "innkeeper", "onlooker", "passerby", "pilgrim", "folk", "rider", "coachman", "boatman",
	"ferryman", "fisherman", "shepherd", "peasant", "customer", "drinker", "townsfolk", "local"]
## Parts and rooms of a building: the kit's buildings come whole, so a feature named for one is
## sent back rather than logged as an asset the kit lacks.
const PART_WORDS := ["porch", "door", "doorway", "entrance", "exit", "window", "roof", "chimney", "wall", "room",
	"kitchen", "hall", "bar", "stair", "staircase", "attic", "cellar", "fireplace", "hearth", "floor", "table", "sign"]
## Words that end a named thing's phrase ("a hovercraft and ...", "a fire still smoking").
const PHRASE_ENDS := ["and", "or", "but", "at", "on", "in", "into", "by", "with", "through", "over", "past", "to",
	"toward", "towards", "from", "as", "of", "while", "then", "where", "under", "along", "across", "beside", "near",
	"before", "after", "until", "that", "which", "who", "whose", "still", "just", "for", "up", "down", "off", "out",
	"above", "below", "behind", "beyond", "around", "among", "between", "against", "opposite", "inside", "outside"]
## Words that name the scene, the time, the weather or a stretch of the way, not a thing to build.
const NOT_THINGS := ["wood", "forest", "meadow", "field", "hill", "moor", "bank", "village", "edge", "water", "valley",
	"hamlet", "clearing", "crossing", "green", "town", "city", "country", "countryside", "land", "glade", "lane", "track",
	"bend", "crest", "crossroad", "fork", "turn", "turning", "junction", "corner", "slope", "climb",
	"descent", "incline", "gorge", "ravine", "summit", "top", "tunnel", "straight", "fog", "mist", "stream", "brook", "creek", "rivulet",
	"rain", "storm", "drizzle", "shower", "wind",
	"breeze", "sun", "moon", "star", "sky", "rainbow", "aurora", "lights", "meteor", "comet", "sunset", "sunrise",
	"cloud", "night", "day", "noon", "dusk", "dawn", "evening", "morning",
	"afternoon", "midnight", "while", "way", "bit", "mile", "hour", "time", "moment", "journey", "trip", "ride",
	"pace", "distance", "few", "lot", "little", "further", "long", "short", "halt", "stop", "rest", "spot",
	"reflection", "shadow", "silhouette", "ripple", "glow", "glimmer", "echo", "silence", "darkness", "gloom", "view", "sight",
	"name", "inscription", "writing", "letter", "word", "motto", "legend", "etching", "engraving", "image", "picture", "carving", "symbol",
	"branch", "bough", "twig", "leaf", "leave", "canopy", "undergrowth", "underbrush", "brush", "scrub", "bracken", "foliage", "root", "thorn",
	"stand", "clump", "cluster", "bunch", "handful", "couple", "pair", "group", "number", "line", "row",
	"face", "eye", "hand", "arm", "hair", "voice", "smile", "gaze", "glance", "nod", "expression", "breath", "cloak", "hood",
	"rustling", "rustle", "creak", "creaking", "hoot", "hooting", "whisper", "murmur", "crackle", "clatter", "scent", "aroma", "stench",
	"mixture", "mix", "blend", "sense", "hint", "feeling", "curiosity", "caution", "fear", "chill", "warmth", "stillness"]
## What the traveller rides in, and its parts: "our carriage", "the carriage's wheels", "our horses"
## are the traveller's own, not things passed (own()).
const RIDE_WORDS := ["carriage", "coach", "cart", "wagon", "trap", "gig", "horse", "pony", "mule", "boat", "barge", "raft",
	"oar", "train", "engine", "locomotive", "ship", "wheel", "rein", "seat", "sail", "deck", "hoof", "hooves", "bridle", "harness"]
## Words before a thing that make it one of many, not the one already there ("a carriage passes").
const INDEFINITE := ["a", "an", "another", "some", "two", "three", "four", "five", "several", "many", "other", "few", "more"]
## A journey's bridge segment is a bridge built on the way.
const BRIDGE_ASSETS := ["bridge_stone", "bridge_wooden"]
## What each scenery plants along the way (scripts/journey/scenery.gd's KINDS, and its cottages
## and field hedges), so "under the trees" through woods is built: the trees are the woods.
const SCENERY_ASSETS := {
	"woods": ["tree_oak", "tree_pine", "bush"], "meadow": ["tree_oak", "bush", "flowers"],
	"fields": ["tree_oak", "bush", "flowers"], "hills": ["tree_oak", "tree_pine", "rock"], "moor": ["rock", "bush"],
	"river_bank": ["tree_oak", "bush", "flowers"], "village_edge": ["tree_oak", "bush", "flowers", "building_cottage"],
}
## What each kind of place grows round itself (Layout.SCATTER; a test keeps them alike), so "into
## the trees" at a clearing of thirty-six isn't missing. The second night: 32 retries for trees.
const PLACE_GROWS := {
	"inn": ["tree_oak", "bush", "flowers"], "hamlet": ["tree_oak", "bush", "flowers", "rock"],
	"river_crossing": ["tree_oak", "tree_pine", "bush", "flowers", "rock"], "forest_clearing": ["tree_oak", "tree_pine", "bush", "flowers", "rock"],
}


## Kit words that are also describing words (_only_describes): "a market town" isn't a market (the
## third night's long stretches, "passed through a bustling market town": 5 retries).
const DESCRIBING := ["green", "square", "market"]
## Words that are the same one or many: "gallows" isn't a "gallow".
const SAME_PLURAL := ["gallows", "bellows", "barracks", "stocks", "scissors", "ferris", "canvas", "atlas", "lens", "chaos"]


## A word as the checks compare it: lower case and singular ("stables" -> "stable", "ponies" -> "pony").
static func stem(word: String) -> String:
	var w := word.to_lower()
	if SAME_PLURAL.has(w):
		return w
	if w.length() > 4 and w.ends_with("ies"):
		return w.left(-3) + "y"
	for ending in ["ches", "shes", "xes", "sses"]:
		if w.ends_with(ending):
			return w.left(-2)
	if w.length() > 3 and w.ends_with("s") and not w.ends_with("ss") and not w.ends_with("us"):
		return w.left(-1)
	return w


## The text's words, stemmed, in order ("as well" isn't a well).
static func words(text: String) -> Array:
	var out := []
	var regex := RegEx.create_from_string("[a-z]+")
	for found in regex.search_all(text.to_lower().replace("as well", " ")):
		out.append(stem(found.get_string()))
	return out


## {stemmed word: [asset ids it can mean]}, from the catalogue's words, and the words matched by
## meaning that it's sure of (meanings: KitMeaning.meanings()'s {word: {"asset", "closeness", "sure"}}).
static func word_index(catalogue: Dictionary, meanings: Dictionary = {}) -> Dictionary:
	var index := {}
	for word in meanings:
		if meanings[word].get("sure", false):
			index[word] = [str(meanings[word]["asset"])]
	for asset in catalogue.get("assets", []):
		for word in asset.get("words", []):
			var key := stem(str(word))
			if not index.has(key):
				index[key] = []
			if not index[key].has(asset["id"]):
				index[key].append(asset["id"])
	return index


## The catalogue things the narration names: [{"word", "assets": [ids it can mean]}], each word once.
static func mentioned(narration: String, catalogue: Dictionary, meanings: Dictionary = {}) -> Array:
	var index := word_index(catalogue, meanings)
	var out := []
	var seen := {}
	for word in words(narration):
		if index.has(word) and not seen.has(word) and not (DESCRIBING.has(word) and _only_describes(narration, word)):
			seen[word] = true
			out.append({"word": word, "assets": index[word]})
	return out


## Whether a kit word that's also a describing word ("green eyes", "a square tower") is only
## ever used to describe: followed by another word that doesn't end its phrase. Autoplay: "a
## woman with piercing green eyes" asked for the village green.
static func _only_describes(narration: String, word: String) -> bool:
	var found := RegEx.create_from_string("\\b%s\\b(\\s+([a-z]+))?" % word).search_all(narration.to_lower())
	return not found.is_empty() and found.all(func(m): return m.get_string(2) != "" and not PHRASE_ENDS.has(m.get_string(2)))


## Whether a narration says it passes the thing: "after we pass the old mill", "past a chapel".
## A building passed is on the way, not set off from.
static func said_passed(narration: String, word: String) -> bool:
	return RegEx.create_from_string("\\b(pass|passes|passed|passing|past) (the |a |an )?([a-z]+ ){0,2}%s(s|es)?\\b" % word).search(narration.to_lower()) != null


## Whether a kit word is only ever said as part of something else: "the bridge's worn planks",
## "its planks", "the cart's wheels". The second night: 31 retries asked for planks on a bridge
## being crossed.
static func _part_of_another(narration: String, word: String) -> bool:
	var said := narration.to_lower().replace("’", "'")
	var every := RegEx.create_from_string("\\b%s(s|es)?\\b" % word).search_all(said)
	var owned := RegEx.create_from_string("\\b(its|their|[a-z]+'s) ([a-z]+ ){0,2}%s(s|es)?\\b" % word).search_all(said)
	return not every.is_empty() and owned.size() == every.size()


## Whether a kit word is only ever said of what isn't here now: left ("since we left the mill"),
## not gone to ("we don't approach the village inn"), only wished or asked about ("hoping for a
## warm fire", "asking about the last working watermill"), or before now ("the inn where we stopped
## earlier", "a warm fire the night before"). The fourth night: 12 first tries asked to build them.
static func not_here(narration: String, word: String) -> bool:
	var said := narration.to_lower().replace("’", "'")
	var every := RegEx.create_from_string("\\b%s(s|es)?\\b" % word).search_all(said)
	if every.is_empty():
		return false
	var away := RegEx.create_from_string(NOT_HERE_BEFORE)
	var when := RegEx.create_from_string(NOT_HERE_AFTER)
	for each in every:
		var before := said.left(each.get_start())
		before = before.substr(maxi(maxi(before.rfind(","), before.rfind(";")), before.rfind(".")) + 1).right(50)
		var after := said.substr(each.get_end()).get_slice(".", 0).get_slice(";", 0).get_slice(",", 0)
		if away.search(before) == null and when.search(after) == null:
			return false
	return true


## Every asset the spec builds: its features, props, what a journey passes, what its scenery
## plants, and what its place grows.
static func built(spec: Dictionary) -> Dictionary:
	var out := {}
	var place = spec.get("place", null)
	if place is Dictionary:
		for feature in place.get("features", []):
			out[str(feature.get("asset", ""))] = true
		for prop in place.get("props", []):
			out[str(prop.get("asset", ""))] = true
		for asset in PLACE_GROWS.get(str(place.get("type", "")), []):
			out[asset] = true
	var to = spec.get("to", null)
	if to is Dictionary:
		out[str(to.get("asset", ""))] = true
	for thing in spec.get("with", []):
		out[str(thing.get("asset", ""))] = true
	var travel = spec.get("travel", null)
	if travel is Dictionary:
		for segment in travel.get("segments", []):
			if str(segment.get("feature", "")) == "bridge":
				for asset in BRIDGE_ASSETS:
					out[asset] = true
			for asset in segment.get("passing", []):
				out[str(asset)] = true
			for scenery in segment.get("scenery", []):
				for asset in SCENERY_ASSETS.get(str(scenery), []):
					out[asset] = true
	return out


## Landmark words ("river", "road") name the setting, never a thing to build or substitute.
static func _landmark(word: String) -> bool:
	return SpecSchema.LANDMARKS.has(word)


## Words that all name the setting (the river, a stream, the road, the green), not a thing to build.
static func setting(words_said: String) -> bool:
	var said := words(words_said)
	return not said.is_empty() and said.all(func(w): return _landmark(w) or not_thing_word(w))


## A word for a person ("innkeeper", "ferryman" and the like included).
## What a feature's id names if it isn't a thing to build: "person", "part" (of a building), or "".
static func not_a_thing(id: String) -> String:
	var id_words := _thing_words(id.replace("_", " "))
	if id_words.any(func(w): return is_person(w)):
		return "person"
	if id_words.any(func(w): return PART_WORDS.has(w)):
		return "part"
	return ""


static func is_person(word: String) -> bool:
	return PEOPLE_WORDS.has(word) or word.ends_with("keeper") or word.ends_with("man") or word.ends_with("woman")


## A word that isn't a thing to build (NOT_THINGS).
static func not_thing_word(word: String) -> bool:
	return NOT_THINGS.has(word)


## Everything the checks find: {"missing": [words], "mismatched": [problem lines],
## "substitutions": [{"asked", "used", "how": "declared"|"detected"}], "dropped": [declared
## substitutions that weren't]}.
static func check(narration: String, spec: Dictionary, catalogue: Dictionary, meanings: Dictionary = {}) -> Dictionary:
	var index := word_index(catalogue, meanings)
	var built_assets := built(spec)
	var result := {"missing": [], "mismatched": [], "substitutions": [], "dropped": [], "by_meaning": {}}
	var asked := {}

	for sub in spec.get("substitutions", []):
		var asked_words := _thing_words(str(sub.get("asked", "")))
		var used := str(sub.get("used", ""))
		var known := asked_words.any(func(w): return index.has(w) and (index[w] as Array).has(used))
		if known:
			result["dropped"].append({"asked": sub.get("asked", ""), "used": used})
			continue
		result["substitutions"].append({"asked": str(sub.get("asked", "")), "used": used, "how": "declared"})
		for w in asked_words:
			asked[w] = true

	var place = spec.get("place", null)
	if place is Dictionary:
		for feature in place.get("features", []):
			var id := str(feature.get("id", ""))
			var asset := str(feature.get("asset", ""))
			var all_words := _thing_words(id.replace("_", " "))
			var id_words := all_words.filter(func(w): return not _landmark(w))
			# A setting word can still be the piece: a market square built as the square.
			if id_words.is_empty() or all_words.any(func(w): return index.has(w) and (index[w] as Array).has(asset)):
				continue
			if id_words.any(func(w): return is_person(w)):
				result["mismatched"].append("feature '%s' is a person: people go in people_hints, not features" % id)
				continue
			if id_words.any(func(w): return PART_WORDS.has(w)):
				result["mismatched"].append("feature '%s' is part of a building: buildings come whole, so leave it out" % id)
				continue
			var others := id_words.filter(func(w): return index.has(w))
			if not others.is_empty():
				result["mismatched"].append("feature '%s' is built from %s, but a %s is %s" % [id, asset, others[0], " or ".join(PackedStringArray(index[others[0]]))])
			elif not id_words.any(func(w): return asked.has(w)):
				result["substitutions"].append({"asked": " ".join(PackedStringArray(id_words)), "used": asset, "how": "detected"})
				for w in id_words:
					asked[w] = true

	# Things named with "a"/"an" that nothing in the catalogue is.
	var place_words := {}
	if place is Dictionary:
		for feature in place.get("features", []):
			for w in _thing_words(str(feature.get("id", "")).replace("_", " ")):
				place_words[w] = true
	for type in catalogue.get("place_types", []):
		for w in words(str(type).replace("_", " ")):
			place_words[w] = true
	for phrase in named(narration):
		var head: String = phrase[-1]
		var known := func(w: String) -> bool:
			return asked.has(w) or place_words.has(w) or index.has(w) or not_thing_word(w) or PART_WORDS.has(w) or _landmark(w) or is_person(w)
		if phrase.any(known):
			continue
		var sub := {"asked": " ".join(PackedStringArray(phrase)), "used": "nothing", "how": "detected"}
		if meanings.has(head):
			sub["nearest"] = meanings[head]["asset"]
			sub["closeness"] = meanings[head]["closeness"]
		result["substitutions"].append(sub)
		asked[head] = true

	var travelling := str(spec.get("kind", "")) == "travel"
	var kinds := {}
	for asset in catalogue.get("assets", []):
		kinds[asset["id"]] = asset.get("kind", "")
	# Riding or visiting, the traveller's own ride isn't missing; arriving, it stands at the place.
	var owned := own(narration) if str(spec.get("kind", "")) != "arrive" else []
	for mention in mentioned(narration, catalogue, meanings):
		if asked.has(mention["word"]) or owned.has(mention["word"]) or _part_of_another(narration, mention["word"]) or not_here(narration, mention["word"]):
			continue
		var options: Array = mention["assets"]
		var passable := options.any(func(a): return PASSABLE_KINDS.has(kinds.get(a, "")) and not VEHICLES.has(a))
		if travelling and not passable and not said_passed(narration, mention["word"]):
			continue
		if not options.any(func(a): return built_assets.has(a)):
			result["missing"].append(mention["word"])
			if meanings.has(mention["word"]):
				result["by_meaning"][mention["word"]] = options[0]
	return result


## The words a narration and its spec use for things that the catalogue's lists don't know and
## that aren't the scene, a person or a part: what's worth matching by meaning. From the things
## named with "a" or "an" (the last word of each), the features' names, and what the model says
## it substituted.
static func unknown(narration: String, spec: Dictionary, catalogue: Dictionary) -> Array:
	var index := word_index(catalogue)
	var candidates := []
	for phrase in named(narration):
		candidates.append(phrase[-1])
	var place = spec.get("place", null)
	if place is Dictionary:
		for feature in place.get("features", []):
			candidates.append_array(_thing_words(str(feature.get("id", "")).replace("_", " ")))
	for sub in spec.get("substitutions", []):
		candidates.append_array(_thing_words(str(sub.get("asked", ""))))
	var place_words := {}
	for type in catalogue.get("place_types", []):
		for w in words(str(type).replace("_", " ")):
			place_words[w] = true
	var out := []
	for w in candidates:
		if out.has(w) or index.has(w) or place_words.has(w) or not_thing_word(w) or PART_WORDS.has(w) or _landmark(w) or is_person(w) or LITTLE_WORDS.has(w):
			continue
		out.append(w)
	return out


## The check's findings as problems to send back to the model ([] if none).
static func problems(found: Dictionary) -> Array:
	var out := []
	var by_meaning: Dictionary = found.get("by_meaning", {})
	for word in found["missing"]:
		var which := " (the kit's %s)" % by_meaning[word] if by_meaning.has(word) else ""
		out.append("the player named a %s%s, but nothing in the spec builds it: add it (as a feature, a prop, or something passed on the way)" % [word, which])
	out.append_array(found["mismatched"])
	return out


## The words of a name that say what the thing is (no "main", no numbers), stemmed.
static func _thing_words(name: String) -> Array:
	return words(name).filter(func(w): return w.length() > 1 and not GENERIC_WORDS.has(w))


## The things the narration names with "a" or "an": each phrase's words up to the next joining
## word or punctuation ("a ruined tower, as dusk fell" -> ["ruined", "tower"]), stemmed.
static func named(narration: String) -> Array:
	var out := []
	var regex := RegEx.create_from_string("[a-z']+|[.,;:!?]")
	var tokens := regex.search_all(narration.to_lower().replace("as well", " "))
	var i := 0
	while i < tokens.size():
		var token := tokens[i].get_string()
		i += 1
		if token != "a" and token != "an":
			continue
		var phrase := []
		while i < tokens.size():
			var next := tokens[i].get_string().replace("'s", "")
			if next.length() == 1 and ".,;:!?".contains(next) or PHRASE_ENDS.has(next) or next == "a" or next == "an":
				break
			phrase.append(stem(next))
			i += 1
		phrase = phrase.filter(func(w): return w.length() > 1 and not GENERIC_WORDS.has(w))
		if not phrase.is_empty():
			out.append(phrase)
	return out


## The words a narration uses for the traveller's own ride (stemmed): whatever follows "our" or
## "my" (up to three words: "our horse-drawn carriage"), and ride words (RIDE_WORDS) never said
## with "a", "an" or a number ("the carriage's wheels creak", but not "a carriage passes").
## The autoplay found "we ride our carriage" put the kit's carriage on the way.
static func own(narration: String) -> Array:
	var tokens := Array(RegEx.create_from_string("[a-z]+").search_all(narration.to_lower())).map(func(m): return str(m.get_string()))
	var out := {}
	var passed := {}
	for i in tokens.size():
		if tokens[i] in ["our", "my"]:
			for k in range(i + 1, mini(i + 4, tokens.size())):
				if PHRASE_ENDS.has(tokens[k]) or tokens[k] in ["a", "an", "the"]:
					break
				out[stem(tokens[k])] = true
		var word := stem(tokens[i])
		if RIDE_WORDS.has(word) or RIDE_WORDS.has(tokens[i]):
			var before := tokens.slice(maxi(0, i - 3), i)
			var nearest := before.filter(func(t): return t in INDEFINITE or t in ["the", "our", "my", "its", "their"])
			if not nearest.is_empty() and INDEFINITE.has(nearest[-1]):
				passed[word] = true
			else:
				out[word] = true
	for word in passed:
		out.erase(word)
	return out.keys()


## Words (stemmed) the narration uses only inside a name: a run of capitalised words not just
## opening a sentence ("the Black Swan Inn", "the River Elmsley"). The Black Swan got a swan.
static func name_only(narration: String) -> Array:
	var inside := {}
	var outside := {}
	var tokens := RegEx.create_from_string("[A-Za-z]+|[.!?]").search_all(narration)
	var i := 0
	while i < tokens.size():
		var run := []
		var starts := i == 0 or ".!?".contains(tokens[i - 1].get_string())
		while i < tokens.size() and _capitalised(tokens[i].get_string()):
			run.append(tokens[i].get_string())
			i += 1
		var a_name := run.size() >= 2 or (run.size() == 1 and not starts)
		for word in run:
			(inside if a_name else outside)[stem(word)] = true
		if run.is_empty():
			outside[stem(tokens[i].get_string())] = true
			i += 1
	return inside.keys().filter(func(w): return not outside.has(w))


## A word of two letters or more starting with a capital ("Swan", not "I" or "swan").
static func _capitalised(token: String) -> bool:
	return token.length() > 1 and token[0] != token[0].to_lower()


## Words (stemmed) the narration only names as one already known: with "the", "this", "that" or
## "its" nearest before them, never "a" or "another" ("the bridge creaks again as we continue
## over it").
static func definite(narration: String) -> Array:
	var tokens := Array(RegEx.create_from_string("[a-z]+").search_all(narration.to_lower())).map(func(m): return str(m.get_string()))
	var known := {}
	var other := {}
	for i in tokens.size():
		var before := tokens.slice(maxi(0, i - 3), i).filter(func(t): return t in INDEFINITE or t in ["the", "this", "that", "its", "our", "my", "their"])
		if before.is_empty():
			continue
		(other if INDEFINITE.has(before[-1]) else known)[stem(tokens[i])] = true
	return known.keys().filter(func(w): return not other.has(w))
