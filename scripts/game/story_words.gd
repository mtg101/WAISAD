extends RefCounted
# gdlint: disable=max-line-length
## The story list's words (game.gd): what the storyteller made of a narration ("a journey by
## train: a bend, a tunnel; rain"), and where an arrival's got to ("being built out of sight").

const NarrationService = preload("res://scripts/narration/narration_service.gd")

const WAYS := {"road": "by road", "river": "by river", "rail": "by train", "sea": "by sea"}


## What the storyteller made of a narration, in a few words: "a journey by train: a bend, a
## tunnel; rain", "arriving at a hamlet, by boat"; and what it read it as, if it put a misheard or
## mistyped word right.
static func made_of(text: String, result: Dictionary, spec: Dictionary, now: Dictionary) -> String:
	var bits := []
	var heard := NarrationService.meant(text, spec)
	if _plain(heard) != _plain(text):
		bits.append("read as \"%s\"" % heard)
	var changes := []
	if str(spec.get("time_of_day", {}).get("to", "")) != str(spec.get("time_of_day", {}).get("from", "")):
		changes.append(str(now["time_of_day"]))
	if str(spec.get("weather", {}).get("to", "")) != str(spec.get("weather", {}).get("from", "")):
		changes.append(str(now["weather"]))
	if str(spec.get("kind", "")) == "arrive":
		bits.append("arriving at %s" % _a(str(spec["place"].get("type", "a place")).replace("_", " ")))
	elif spec.get("travel", null) is Dictionary:
		var travel: Dictionary = spec["travel"]
		var stretches: Array = travel.get("segments", []).map(func(s): return _stretch(s))
		bits.append("%s: %s" % [WAYS.get(str(travel.get("mode", "road")), "on"), ", ".join(PackedStringArray(stretches))])
	if not changes.is_empty():
		bits.append(" and ".join(PackedStringArray(changes)))
	var out := "; ".join(PackedStringArray(bits))
	if str(result.get("source", "")) == "fallback":
		out += " (from keywords: the storyteller failed)"
	return out


## A stretch of the way, in words: "a bend", "a bridge, past a shrine".
static func _stretch(segment: Dictionary) -> String:
	var out := _a(str(segment.get("feature", "straight")).replace("_", " ").replace("straight", "straight stretch"))
	var passing: Array = segment.get("passing", [])
	if not passing.is_empty():
		out += " past " + " and ".join(PackedStringArray(passing.map(func(p): return str(p).trim_prefix("building_").replace("_", " "))))
	return out


## Words only, lower case: to tell a correction from the same words punctuated differently.
static func _plain(text: String) -> String:
	return " ".join(PackedStringArray(RegEx.create_from_string("[a-z']+").search_all(text.to_lower()).map(func(m): return m.get_string())))


static func _a(noun: String) -> String:
	return ("an " if noun.left(1) in ["a", "e", "i", "o", "u"] else "a ") + noun


static func where_the_place_is(place_now: Dictionary) -> String:
	match str(place_now["state"]):
		"laying_out":
			return "being laid out, out of sight"
		"building":
			return "being built out of sight: %d of %d things" % [int(place_now["built"]), int(place_now["things"])]
		"ready":
			if place_now.get("after_road", false):
				return "built; it comes after the road you narrated before it"
			return "built; hurrying on to it"
		"attached":
			return "hidden ahead: in view in %d m" % int(place_now["metres"])
		"revealing":
			return "rising into view"
	return "arrived"


## Where a narrated journey's got to: "next, after the 40 m already built", "riding it now".
static func where_on_the_way(way: Dictionary) -> String:
	match str(way["state"]):
		"queued":
			return "next, after the %d m already built" % int(way["metres"])
		"ahead":
			return "starts in %d m" % int(way["metres"])
		"here":
			return "riding it now"
	return "done"


## What the storyteller made of things the kit hasn't got, after a narration's line: "" if nothing,
## else "  ·  made: gallows, crow ×12 overhead".
static func designed(made: Array) -> String:
	return "" if made.is_empty() else "  ·  made: " + ", ".join(PackedStringArray(made))


## What's being done with a narration, in a few words: a step and what it's on ("The storyteller
## is designing (gallows)"), starting lower case to follow on in the story list.
static func doing(step: String, detail: String) -> String:
	var said := step if detail == "" else "%s (%s)" % [step, detail]
	return said.left(1).to_lower() + said.substr(1)
