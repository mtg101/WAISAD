extends RefCounted
# gdlint: disable=max-line-length
## Suggestions for what happens next (for when typing's a pain and speaking can't be done): the
## storyteller writes four short narrations that follow on from where the traveller is, one of
## each kind: carrying on the way, arriving somewhere, the time or weather changing, and something
## odd (a thing the kit probably hasn't got, for the stand-ins and the shape-maker). The game shows
## them all the time while it's being tried out (suggest_bar.gd), and the checks here say what's
## wrong with a set (logged, and scored by the suggestions bench).
##
##   var reply := await backend.ask_json(Suggestions.messages(context), Suggestions.schema())
##   var options := Suggestions.parse(reply["text"])     # [{"kind", "text"}], in KINDS order
##   var wrong := Suggestions.problems(options, context)
##
## context: {"time_of_day", "weather", "travel_mode", "where" (where the last narration left the
## traveller), "place" (where a place is: "arrived at the inn", "on the way to a hamlet"),
## "recent" (the last few narrations, oldest first)}.

const KINDS := ["journey", "arrive", "change", "odd"]

const RULES := """You suggest what a player might say next in a storybook travel game. The player narrates a journey out loud and the world is built from their words: the way travelled (by road, river, rail or sea) and what is passed on it, and the places arrived at (an inn, a hamlet, a river crossing or a forest clearing), at a time of day and in some weather.

Write four suggestions. Each is one or two sentences of under 25 words, as the player would say it: "we", past tense, plain words, naming things that can be seen. They must follow on from where the traveller is and what was said last, without repeating it.
- journey: carrying on the way being travelled, passing one or two things (a bend in the way, a bridge, a tunnel, a shrine, a cart).
- arrive: coming to a place, saying which kind it is and two or three things there. If the traveller is at a place now, leave it first, then arrive somewhere new.
- change: the time of day or the weather changing as they go on, and one thing seen.
- odd: something unusual seen on the way, the kind of thing an old village wouldn't have (an animal from far away, a strange machine, a giant statue).

Reply with JSON only."""

## Words that name a place to arrive at, and words for a change of time or weather (the checks).
const PLACE_WORDS := ["inn", "tavern", "hamlet", "village", "farm", "crossing", "ford", "ferry", "clearing", "glade", "town", "station", "harbour", "quay", "jetty", "mill", "cottage", "camp", "market", "square", "green", "lodge", "port", "dock"]
const CHANGE_WORDS := ["dawn", "sunrise", "morning", "noon", "midday", "afternoon", "evening", "dusk", "sunset", "twilight", "night", "nightfall", "midnight", "dark", "darkness", "rain", "raining", "rained", "storm", "stormy", "thunder", "lightning", "snow", "snowing", "fog", "foggy", "mist", "misty", "cloud", "clouds", "cloudy", "overcast", "sun", "sunny", "sunshine", "wind", "windy", "drizzle", "cleared", "clearing", "shower", "hail", "lighter", "darker"]
const MOST_WORDS := 30
const FEWEST_WORDS := 5
## Two suggestions (or one and the last narration) sharing more of their words than this are the same.
const SAME := 0.6
const STOP_WORDS := ["a", "an", "the", "and", "or", "of", "to", "in", "on", "at", "as", "we", "our", "us", "by", "with", "was", "were", "is", "it", "its", "from", "into", "then", "there", "that", "this", "up", "down", "past"]


static func schema() -> Dictionary:
	var properties := {}
	for kind in KINDS:
		properties[kind] = {"type": "string"}
	return {"title": "suggestions", "type": "object", "properties": properties, "required": KINDS}


static func messages(context: Dictionary) -> Array:
	return [{"role": "system", "content": RULES}, {"role": "user", "content": user_message(context)}]


static func user_message(context: Dictionary) -> String:
	var lines := ["Current time of day: %s. Current weather: %s." % [context.get("time_of_day", "day"), context.get("weather", "clear")]]
	if str(context.get("travel_mode", "")) != "":
		lines.append("Travelling by: %s." % context["travel_mode"])
	if str(context.get("place", "")) != "":
		lines.append("The traveller is %s." % str(context["place"]).trim_suffix("."))
	elif str(context.get("where", "")) != "":
		lines.append("The traveller is: %s." % str(context["where"]).trim_suffix("."))
	var recent: Array = context.get("recent", [])
	if recent.is_empty():
		lines.append("Nothing has been said yet: the journey is just starting.")
	else:
		lines.append("What the player said last, oldest first:")
		for said in recent:
			lines.append("- " + str(said).strip_edges())
	lines.append("Suggest what could happen next.")
	return "\n".join(PackedStringArray(lines))


## The reply as [{"kind", "text"}], in KINDS order; an empty or missing one is left out.
static func parse(text: String) -> Array:
	var data = JSON.parse_string(text)
	if not data is Dictionary:
		return []
	var out := []
	for kind in KINDS:
		var said := str(data.get(kind, "")).strip_edges().replace("\n", " ")
		if said != "" and said != "<null>":
			out.append({"kind": kind, "text": said})
	return out


## What's wrong with a set of suggestions, in words ([] if nothing).
static func problems(options: Array, context: Dictionary) -> Array:
	var out := []
	if options.size() < KINDS.size():
		out.append("only %d of %d" % [options.size(), KINDS.size()])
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
