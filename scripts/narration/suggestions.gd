extends RefCounted
# gdlint: disable=max-line-length
## Suggestions for what happens next (for when typing's a pain and speaking can't be done): the
## storyteller writes short narrations that follow on from where the traveller is. On the way, one
## of each kind: carrying on the way, arriving somewhere, the time or weather changing, and something
## odd. Stopped at a place, eight that make sense said from there: going to three of its things,
## leaving, going to something it might have, a change while there, something odd turning up, and
## going straight on to somewhere new nearby. Never passing things on a way while stopped. The game
## shows them all the time while it's being tried out (suggest_bar.gd), and the checks here say
## what's wrong with a set (logged, and scored by the suggestions bench).
##
##   var here := Suggestions.at_place(context)
##   var reply := await backend.ask_json(Suggestions.messages(context), Suggestions.schema(here))
##   var options := Suggestions.parse(reply["text"], here)    # [{"kind", "text"}], in kinds_for(here) order
##   var wrong := Suggestions.problems(options, context)
##
## context: {"time_of_day", "weather", "travel_mode", "where" (where the last narration left the
## traveller), "here" (stopped at a place), "place" (where: "at the inn, looking round"), "things"
## (the place's things, if known), "been_to", "recent" (the last few narrations, oldest first)}.

## On the way.
const KINDS := ["journey", "arrive", "change", "odd"]
## Stopped at a place: 1 to 4 on the d-pad, 5 to 8 with the left shoulder held.
const PLACE_KINDS := ["visit_1", "visit_2", "visit_3", "leave", "visit_new", "change", "odd", "move_on"]  # list-check: not content (the schema's field names, as KINDS)

const INTRO := """You suggest what a player might say next in a storybook travel game. The player narrates a journey out loud and the world is built from their words: the way travelled (by road, river, rail or sea) and what is passed on it, and the places stopped at (an inn, a hamlet, a river crossing or a forest clearing), at a time of day and in some weather.

"""

const RULES := INTRO + """The traveller is on the move. Write four suggestions. Each is one or two sentences of under 25 words, as the player would say it: "we", past tense, plain words, naming things that can be seen. They must follow on from where the traveller is and what was said last, without repeating it.
- journey: carrying on the way being travelled, passing one or two things (a bend in the way, a bridge, a tunnel, a shrine, a cart).
- arrive: coming to a place, saying which kind it is and two or three things there.
- change: the time of day or the weather changing as they go on, and one thing seen.
- odd: something unusual seen on the way, the kind of thing an old village wouldn't have (an animal from far away, a strange machine, a giant statue).

Reply with JSON only."""

## Said only at a place (the fake AI looks for it).
const STOPPED := "The traveller is stopped at a place now"
const PLACE_RULES := INTRO + STOPPED + """, not travelling: every suggestion must make sense said from where they stand, so nothing is passed on a way until they leave. Write eight suggestions. Each is one or two sentences of under 25 words, as the player would say it: "we", plain words, naming things that can be seen. They must follow on from what was said last, without repeating it.
- visit_1, visit_2, visit_3: going over to three different things here: from the place's list if there is one, ones they haven't been to yet; if not, things a place like this has.
- leave: leaving this place and setting off again, saying which way.
- visit_new: going to something this place hasn't got but might well have (a bakery in a hamlet, a stable yard behind an inn).
- change: the time of day or the weather changing while they're here, and one thing seen.
- odd: something unusual turning up here, the kind of thing an old village wouldn't have (an animal from far away, a strange machine).
- move_on: going on to somewhere new close by, saying which kind of place it is and one or two things there.

Reply with JSON only."""

## How the place's things are listed (the fake AI reads them back).
const THINGS := "The place's things: "
## Words that name a place to arrive at, and words for a change of time or weather (the checks).
const PLACE_WORDS := ["inn", "tavern", "hamlet", "village", "farm", "crossing", "ford", "ferry", "clearing", "glade", "town", "station", "harbour", "quay", "jetty", "mill", "cottage", "camp", "market", "square", "green", "lodge", "port", "dock"]
const CHANGE_WORDS := ["dawn", "sunrise", "morning", "noon", "midday", "afternoon", "evening", "dusk", "sunset", "twilight", "night", "nightfall", "midnight", "dark", "darkness", "rain", "raining", "rained", "storm", "stormy", "thunder", "lightning", "snow", "snowing", "fog", "foggy", "mist", "misty", "cloud", "clouds", "cloudy", "overcast", "sun", "sunny", "sunshine", "wind", "windy", "drizzle", "cleared", "clearing", "shower", "hail", "lighter", "darker"]
const MOST_WORDS := 30
const FEWEST_WORDS := 5
## Two suggestions (or one and the last narration) sharing more of their words than this are the same.
const SAME := 0.6
const STOP_WORDS := ["a", "an", "the", "and", "or", "of", "to", "in", "on", "at", "as", "we", "our", "us", "by", "with", "was", "were", "is", "it", "its", "from", "into", "then", "there", "that", "this", "up", "down", "past"]


## here: stopped at a place.
static func schema(here := false) -> Dictionary:
	var properties := {}
	var kinds := kinds_for(here)
	for kind in kinds:
		properties[kind] = {"type": "string"}
	return {"title": "suggestions", "type": "object", "properties": properties, "required": kinds}


static func kinds_for(here: bool) -> Array:
	return PLACE_KINDS if here else KINDS


## Whether a context is stopped at a place (said so, or it lists the place's things).
static func at_place(context: Dictionary) -> bool:
	return bool(context.get("here", false)) or not (context.get("things", []) as Array).is_empty()


static func messages(context: Dictionary) -> Array:
	return [{"role": "system", "content": PLACE_RULES if at_place(context) else RULES}, {"role": "user", "content": user_message(context)}]  # list-check: not content (a chat message's keys)


static func user_message(context: Dictionary) -> String:
	var lines := ["Current time of day: %s. Current weather: %s." % [context.get("time_of_day", "day"), context.get("weather", "clear")]]
	if str(context.get("travel_mode", "")) != "":
		lines.append("Travelling by: %s." % context["travel_mode"])
	if str(context.get("place", "")) != "":
		lines.append("The traveller is %s." % str(context["place"]).trim_suffix("."))
	elif str(context.get("where", "")) != "":
		lines.append("The traveller is: %s." % str(context["where"]).trim_suffix("."))
	if not (context.get("things", []) as Array).is_empty():
		lines.append(THINGS + ", ".join(PackedStringArray(context["things"])) + ".")
		if not (context.get("been_to", []) as Array).is_empty():
			lines.append("They have been to: " + ", ".join(PackedStringArray(context["been_to"])) + ".")
	var recent: Array = context.get("recent", [])
	if recent.is_empty():
		lines.append("Nothing has been said yet: the journey is just starting.")
	else:
		lines.append("What the player said last, oldest first:")
		for said in recent:
			lines.append("- " + str(said).strip_edges())
	lines.append("Suggest what could happen next.")
	return "\n".join(PackedStringArray(lines))


## The reply as [{"kind", "text"}], in kinds_for(here) order; an empty or missing one is left out.
static func parse(text: String, here := false) -> Array:
	var data = JSON.parse_string(text)
	if not data is Dictionary:
		return []
	var out := []
	for kind in kinds_for(here):
		var said := str(data.get(kind, "")).strip_edges().replace("\n", " ")
		if said != "" and said != "<null>":
			out.append({"kind": kind, "text": said})
	return out


## What's wrong with a set of suggestions, in words ([] if nothing).
static func problems(options: Array, context: Dictionary) -> Array:
	var out := []
	var wanted := kinds_for(at_place(context)).size()
	if options.size() < wanted:
		out.append("only %d of %d" % [options.size(), wanted])
	var things: Array = context.get("things", [])
	var recent: Array = context.get("recent", [])
	var last := str(recent[-1]) if not recent.is_empty() else ""
	for i in options.size():
		var kind := str(options[i]["kind"])
		var said := str(options[i]["text"])
		var words := _words(said)
		if words.size() > MOST_WORDS:
			out.append("%s: too long (%d words)" % [kind, words.size()])
		elif words.size() < FEWEST_WORDS:
			out.append("%s: too short (%d words)" % [kind, words.size()])
		if last != "" and same(said, last):
			out.append("%s: repeats what was just said" % kind)
		for j in i:
			if same(said, str(options[j]["text"])):
				out.append("%s: the same as %s" % [kind, options[j]["kind"]])
		if kind == "arrive" and not _has_any(words, PLACE_WORDS):
			out.append("arrive: names no place to arrive at")
		if kind == "change" and not _has_any(words, CHANGE_WORDS):
			out.append("change: no change of time or weather")
		var names := things.filter(func(t): return _names(words, str(t)))
		if kind.begins_with("visit_") and kind != "visit_new" and names.is_empty() and not things.is_empty():
			out.append("%s: names none of the place's things" % kind)
		if kind == "visit_new" and not names.is_empty():
			out.append("visit_new: the place already has the %s" % names[0])
	return out


## Whether two narrations share most of their words (those that aren't small).
static func same(a: String, b: String) -> bool:
	var x := _words(a).filter(func(w): return not w in STOP_WORDS)
	var y := _words(b).filter(func(w): return not w in STOP_WORDS)
	if x.is_empty() or y.is_empty():
		return false
	var shared := x.filter(func(w): return w in y).size()
	return float(shared) / float(mini(x.size(), y.size())) > SAME


static func _words(text: String) -> Array:
	var cleaned := ""
	for c in text.to_lower():
		cleaned += c if (c >= "a" and c <= "z") or c == "'" else " "
	return Array(cleaned.split(" ", false))


static func _has_any(words: Array, wanted: Array) -> bool:
	for word in words:
		if word in wanted or str(word).trim_suffix("s") in wanted:
			return true
	return false


## Whether words name a thing by a word of its name (market_stall or "a market stall": market or stall).
static func _names(words: Array, thing: String) -> bool:
	return _words(thing.replace("_", " ")).any(func(w): return w.length() > 2 and not w in STOP_WORDS and (words.has(w) or words.has(w + "s")))
