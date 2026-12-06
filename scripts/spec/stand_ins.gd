extends RefCounted
## Things a place's narration named that the kit has nothing for ("a ruined tower", "a scarecrow",
## M9) get a stand-in in the spec, so they're laid out and built: a kit piece of about the right
## size, which the model's shape of the thing replaces once it's made (made_shapes.gd). Before
## this they weren't built at all. The size comes from what kind of thing the words say it is,
## never from the nearest kit piece in meaning (a lighthouse isn't a lantern's size).
##
## The storyteller also swaps quietly: it names a feature for what was said ("gallows",
## "tortoise") but builds it as any kit piece (a rock), so the checks are happy. swapped() finds
## those (the feature's words aren't its piece's words) and stands in for them too, so they're
## designed (M11): a rough thing of the right kind beats the nearest piece of something else.
##
##   StandIns.add(result["spec"], result["substitutions"])   # after a narration's judged
##   StandIns.swapped(result["spec"], catalogue, result["substitutions"])
##   StandIns.narrowed(narration, result["spec"], catalogue, result["substitutions"])

const Workshop = preload("res://scripts/mesh/workshop.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Coverage = preload("res://scripts/spec/coverage.gd")

## The kit piece standing in for each size of thing.
const STAND_IN := {"building": "building_hut", "structure": "well", "prop": "crate"}
## Words for things a building's size (and anything ending "house" or "hall").
const BUILDING_WORDS := ["tower", "castle", "manor", "keep", "fort", "fortress", "abbey", "priory", "cathedral", "monastery",
	"palace", "temple", "lighthouse", "windmill", "warehouse", "smithy", "forge", "bakery", "granary", "ruin", "ruins"]
## Words for things a structure's size: bigger than you'd carry, smaller than a house.
const STRUCTURE_WORDS := ["arch", "archway", "gate", "gateway", "gallows", "monument", "obelisk", "cross", "stone", "pillar",
	"column", "fountain", "tomb", "cairn", "dovecote", "pump", "trough", "maypole", "beacon", "stile", "pavilion",
	"gazebo", "bandstand", "scaffold", "crane", "menhir", "dolmen", "memorial", "tent", "windpump", "haystack", "hayrick", "statue"]
## Words before a thing that say what it's like, not what it is ("a stone statue", "the old mill"):
## they don't make it something the kit hasn't got (narrowed()). Words ending -ed, -ing, -en, -y
## and -ly are taken as these too ("thatched", "crooked", "rusty").
const LIKE_WORDS := ["stone", "wood", "wooden", "timber", "brick", "iron", "oak", "old", "new", "ancient", "little", "small", "big",
	"large", "great", "tall", "low", "tiny", "huge", "long", "short", "wide", "narrow", "grand", "humble", "fine", "poor", "lone",
	"single", "white", "black", "red", "green", "blue", "grey", "gray", "brown", "yellow", "golden", "dark", "pale", "bright",
	"farm", "village", "country", "town", "river", "road", "hill", "sea", "harbour", "garden", "church", "market", "wayside",
	"roadside", "mountain", "forest", "field", "summer", "winter", "local", "nearby", "distant", "other", "same", "first", "last"]
## "(was) shaped like a giant teapot" after a thing: what it's shaped like (_shaped_like()).
const SHAPED_LIKE := ("^(?:(?:is|was|that|which|all) )*(?:shaped like|built like|made like|in the shape of|like) "
	+ "(?:an? |the )?(?:(?:giant|huge|great|big|little|small|enormous|old) )?([a-z]+)")
## "(was) made entirely of glass", "of bones" after a thing: what it's made of (_made_of()); and
## "on stilts".
const MADE_OF := ("^(?:(?:is|was|that|which|all|entirely|wholly|completely) )*(?:made|built|carved|cut|fashioned|woven|formed) "
	+ "(?:(?:entirely|wholly|completely|all) )?(?:of|from|out of) (?:solid |pure |old )?([a-z]+)")
## Stuff a thing can be "of" without "made" ("a tower of glass", "a hut of bones").
const STUFF := ["glass", "ice", "bone", "gold", "silver", "crystal", "gingerbread", "candy", "sugar", "cheese", "straw", "mud", "clay",
	"sand", "snow", "paper", "bronze", "brass", "marble", "obsidian", "jade", "ivory", "coral", "shell", "feather", "skull", "copper", "steel", "chocolate"]
const ON_STILTS := "^(?:(?:raised|set|built|standing|perched) )?(?:up )?(?:on|upon) stilts"
## The most stand-ins one narration adds, each designed (a few seconds each, while the road goes
## on): a market's stalls of fruit and of cloth, its nets and its fountain (M11).
const MOST := 5


## How big a thing its words say it is: "building", "structure" or "prop".
static func size_of(words: String) -> String:
	var last := words.get_slice(" ", words.get_slice_count(" ") - 1)
	if BUILDING_WORDS.has(last) or last.ends_with("house") or last.ends_with("hall"):
		return "building"
	if STRUCTURE_WORDS.has(last):
		return "structure"
	return "prop"


## Adds a feature for each thing a place spec's substitutions built as nothing (if it's worth a
## shape), and marks the substitution as stood in for. Journeys are left alone. Returns the
## features added.
static func add(spec: Dictionary, substitutions: Array) -> Array:
	var place = spec.get("place", null)
	if not (place is Dictionary):
		return []
	var features: Array = place.get("features", [])
	var ids := features.map(func(f): return str(f.get("id", "")))
	var added := []
	for sub in substitutions:
		if added.size() >= MOST or str(sub.get("used", "")) != "nothing":
			continue
		var words := Workshop.worth(str(sub.get("asked", "")))
		var id := words.replace(" ", "_")
		if words == "" or ids.has(id):
			continue
		var feature := {"id": id, "asset": STAND_IN[size_of(words)], "implied": false, "relations": []}
		features.append(feature)
		ids.append(id)
		sub["used"] = feature["asset"]
		sub["stand_in"] = true
		added.append(feature)
		RunLog.write("stand_in", {"id": id, "asset": feature["asset"]})
	return added


## Turns each feature of a place whose words aren't its piece's (a "gallows" built as a rock, a
## "dragon" as a campfire) into a stand-in of its size, adding a substitution for it ("how":
## "swapped", with what it "was"), so it's designed. Ground, plants and things already stood in
## for are left; at most MOST stand-ins in all; words matched by meaning (`meanings`: a wharf, the
## jetty) count as the kit's. Returns the features changed.
static func swapped(spec: Dictionary, catalogue: Dictionary, substitutions: Array, narration := "", meanings: Dictionary = {}) -> Array:
	var place = spec.get("place", null)
	if not (place is Dictionary):
		return []
	var index := Coverage.word_index(catalogue, meanings)
	var kinds := {}
	for asset in catalogue.get("assets", []):
		kinds[asset["id"]] = str(asset.get("kind", ""))
	var stood := substitutions.filter(func(sub): return sub.get("stand_in", false)).size()
	# Things already stood in for, by their words (a fountain the storyteller built as the well, the
	# structures' stand-in, isn't one: M11's market square).
	var standing := substitutions.filter(func(sub): return sub.get("stand_in", false)).map(func(sub): return Workshop.worth(str(sub.get("asked", ""))))
	var changed := []
	for feature in place.get("features", []):
		var was := str(feature.get("asset", ""))
		if stood >= MOST or kinds.get(was, "") == "ground" or _plant(was):
			continue
		var words := Workshop.worth(str(feature.get("id", "")).replace("_", " ").rstrip("0123456789 "))
		var kit_word := Coverage.words(words).any(func(w): return index.has(w))
		var its_own := Coverage.words(words).any(func(w): return index.get(w, []).has(was))
		var left := words == "" or standing.has(words) or (STAND_IN.values().has(was) and kit_word) or its_own
		if left or Coverage.setting(words) or part_of_something(narration, words):
			continue
		feature["asset"] = STAND_IN[size_of(words)]
		# What was spotted as stood in for by the kit's piece is now designed instead.
		for sub in substitutions.duplicate():
			if str(sub.get("used", "")) == was and Coverage.words(str(sub.get("asked", ""))) == Coverage.words(words):
				substitutions.erase(sub)
		substitutions.append({"asked": words, "used": feature["asset"], "how": "swapped", "was": was, "stand_in": true})
		stood += 1
		changed.append(feature)
		RunLog.write("stand_in", {"id": feature["id"], "asset": feature["asset"], "was": was})
	return changed


## A visit to something new built as a kit piece its words aren't (autoplay: "the woman" as the
## shrine, "the figure" as a hut, since the kit has no people) becomes a stand-in, so it's
## designed (a person as an upright creature), as a place's quietly swapped feature is. Words
## matched by meaning count as the piece's. Returns whether it changed.
static func visit_swapped(spec: Dictionary, catalogue: Dictionary, substitutions: Array, meanings: Dictionary = {}) -> bool:
	var to = spec.get("to", null)
	if str(spec.get("kind", "")) != "visit" or not to is Dictionary or not bool(to.get("new", false)):
		return false
	var was := str(to.get("asset", ""))
	var words := Workshop.design_words(str(to.get("id", "")).replace("_", " ").rstrip("0123456789 "))
	var index := Coverage.word_index(catalogue, meanings)
	if words == "" or _plant(was) or Coverage.setting(words) or Coverage.words(words).any(func(w): return index.get(w, []).has(was)):
		return false
	to["asset"] = STAND_IN[size_of(words)]
	substitutions.append({"asked": words, "used": to["asset"], "how": "swapped", "was": was, "stand_in": true})
	RunLog.write("stand_in", {"id": to.get("id", ""), "asset": to["asset"], "was": was})
	return true


## Turns each feature the storyteller named for only part of what was said into a stand-in, so
## it's designed as what was said: "a windmill" built as a feature "mill" (the kit's watermill),
## "a stone gryphon statue" as "statue" (the kit's shrine) (M11: seen in play). Part of what was
## said: a word in the narration ending with the feature's word ("windmill", unless the kit has
## that word for it: "watermill"), or a word just before it that says what it is, not what it's
## like (LIKE_WORDS, the kit's words, the scene's). At most MOST stand-ins in all. Returns the
## features changed.
static func narrowed(narration: String, spec: Dictionary, catalogue: Dictionary, substitutions: Array, meanings: Dictionary = {}) -> Array:
	var place = spec.get("place", null)
	if not (place is Dictionary):
		return []
	var index := Coverage.word_index(catalogue, meanings)
	var kinds := {}
	for asset in catalogue.get("assets", []):
		kinds[asset["id"]] = str(asset.get("kind", ""))
	var tokens := Array(RegEx.create_from_string("[a-z]+|[^a-z\\s]").search_all(narration.to_lower())).map(func(m): return str(m.get_string()))
	var stood := substitutions.filter(func(sub): return sub.get("stand_in", false)).size()
	var standing := substitutions.filter(func(sub): return sub.get("stand_in", false)).map(func(sub): return Workshop.worth(str(sub.get("asked", ""))))
	var changed := []
	for feature in place.get("features", []):
		var was := str(feature.get("asset", ""))
		var head := Workshop.worth(str(feature.get("id", "")).replace("_", " ").rstrip("0123456789 "))
		if stood >= MOST or head == "" or standing.has(head) or kinds.get(was, "") == "ground" or _plant(was):
			continue
		head = head.get_slice(" ", head.get_slice_count(" ") - 1)
		var said := _said_as(tokens, head, index.keys() + Coverage.name_only(narration))
		if said == "" or Coverage.words(said).all(func(w): return index.get(w, []).has(was)):
			continue
		feature["asset"] = STAND_IN[size_of(said)]
		_rename(place, str(feature["id"]), said.replace(" ", "_"))
		_merge(place, substitutions, said, str(feature["id"]))
		substitutions.append({"asked": said, "used": feature["asset"], "how": "narrowed", "was": was, "stand_in": true})
		stood += 1
		changed.append(feature)
		RunLog.write("stand_in", {"id": feature["id"], "asset": feature["asset"], "was": was, "said": said})
	return changed


## A feature renamed (to what was said, so its design is found by its name), and what points at it.
static func _rename(place: Dictionary, from: String, to: String) -> void:
	for feature in place.get("features", []):
		if str(feature.get("id", "")) == from:
			feature["id"] = to
		for relation in feature.get("relations", []):
			if str(relation.get("target", "")) == from:
				relation["target"] = to
	for prop in place.get("props", []):
		if str(prop.get("near", "")) == from:
			prop["near"] = to


## Another feature named for only the first words of what a feature was narrowed to (a "teapot"
## beside the "teapot cottage": the storyteller split one thing in two) is the same thing: it's
## taken out, with its stand-in, and what pointed at it points at the narrowed one.
static func _merge(place: Dictionary, substitutions: Array, said: String, into: String) -> void:
	var others := said.split(" ", false).slice(0, -1)
	for feature in place.get("features", []).duplicate():
		var id := str(feature.get("id", ""))
		var words := Workshop.worth(id.replace("_", " ").rstrip("0123456789 "))
		if id == into or words == "" or not others.has(words):
			continue
		place["features"].erase(feature)
		_rename(place, id, into)
		for sub in substitutions.duplicate():
			if str(sub.get("asked", "")) == words:
				substitutions.erase(sub)
		RunLog.write("stand_in_merged", {"id": id, "into": into})


## What the narration called a thing whose feature is `head`, if it said more than that: the word
## ending with it ("windmill"), or the words that say what it is before it ("gryphon statue");
## "" if it said only that, or only what it's like. known: the kit's words and those only in a name
## (the Black Swan Inn isn't a swan inn), which never make it something else.
static func _said_as(tokens: Array, head: String, known: Array) -> String:
	for i in tokens.size():
		var word := Coverage.stem(tokens[i])
		if word != head and word.ends_with(head) and word.length() > head.length() + 2 and not known.has(word):
			return word
		if word != head:
			continue
		# After it: "a cottage shaped like a giant teapot" is a teapot cottage.
		var like := _shaped_like(tokens.slice(i + 1, i + 9))
		if like != "" and not known.has(like):
			return like + " " + head
		# "huts on stilts", "a cottage made of gingerbread", "a tower of glass": stilt huts, a gingerbread cottage.
		var made := _made_of(tokens.slice(i + 1, i + 9))
		if made != "":
			return made + " " + head
		var before := []
		for k in range(i - 1, maxi(-1, i - 4), -1):
			var t: String = tokens[k]
			if t in ["a", "an", "the", "its", "our", "my", "their", "his", "her"] or Coverage.PHRASE_ENDS.has(t) or not RegEx.create_from_string("^[a-z]+$").search(t):
				break
			before.push_front(Coverage.stem(t))
		var what := before.filter(func(w): return not _like(w, known))
		if not what.is_empty():
			return " ".join(PackedStringArray(what + [head]))
	return ""


## What a thing's said to be shaped like, from the words after it ("was shaped like a giant
## teapot": "teapot"; "in the shape of a swan"); "" if nothing.
static func _shaped_like(after: Array) -> String:
	var text := " ".join(PackedStringArray(after))
	var found := RegEx.create_from_string(SHAPED_LIKE).search(text)
	return Coverage.stem(found.get_string(1)) if found != null and not LIKE_WORDS.has(found.get_string(1)) else ""


## What a thing's said to be made of, or stand on, from the words after it ("made entirely of
## glass": "glass"; "of bones": "bone"; "on stilts": "stilt"), unless it's what the kit's are
## (LIKE_WORDS: stone, wood); "" if nothing.
static func _made_of(after: Array) -> String:
	var text := " ".join(PackedStringArray(after))
	if RegEx.create_from_string(ON_STILTS).search(text) != null:
		return "stilt"
	var found := RegEx.create_from_string(MADE_OF).search(text)
	if found == null:
		found = RegEx.create_from_string("^(?:(?:all|entirely) )?of (?:solid |pure )?([a-z]+)").search(text)
		if found == null or not STUFF.has(Coverage.stem(found.get_string(1))):
			return ""
	var stuff := Coverage.stem(found.get_string(1))
	if Coverage.PHRASE_ENDS.has(stuff) or ["the", "his", "her", "its", "their", "our", "my", "this", "that", "some", "good", "many"].has(stuff):
		return ""
	return "" if LIKE_WORDS.has(found.get_string(1)) or LIKE_WORDS.has(stuff) or Coverage.not_thing_word(stuff) or stuff.length() < 3 else stuff


## Whether a word before a thing says what it's like rather than what it is.
static func _like(word: String, known: Array) -> bool:
	if LIKE_WORDS.has(word) or known.has(word) or Coverage.not_thing_word(word) or Coverage.GENERIC_WORDS.has(word) or word.length() < 3:
		return true
	return ["ed", "ing", "en", "ly"].any(func(e): return word.ends_with(e)) or (word.ends_with("y") and not word.ends_with("ey"))


## Whether the narration names a thing only as part of something else ("steam curling from its
## spout": the teapot cottage's spout, not a thing of its own to design).
static func part_of_something(narration: String, words: String) -> bool:
	var last := words.get_slice(" ", words.get_slice_count(" ") - 1)
	var lower := " " + narration.to_lower() + " "
	var as_part := RegEx.create_from_string("\\b(?:its|their|his|her)\\s+(?:[a-z]+\\s+)?" + last + "s?\\b").search(lower) != null
	var on_its_own := RegEx.create_from_string("\\b(?:a|an|the|some|two|three)\\s+(?:[a-z]+\\s+)?" + last + "s?\\b").search(lower) != null
	return as_part and not on_its_own


## A kit plant (trees, bushes, flowers): a yew built as an oak is near enough.
static func _plant(asset: String) -> bool:
	return asset.begins_with("tree_") or asset in ["bush", "flowers"]
