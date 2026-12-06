extends RefCounted
# gdlint: disable=max-line-length
## Things seen in the sky (M11): a rainbow, the northern lights, shooting stars, a full moon, a red
## sky. Found in the narration's own words , not asked of the storyteller: they're
## few and plainly named, so code does it with no change to the prompt. They stay while the time and
## weather do, and a narration that changes either without naming one clears them. The atmosphere
## (atmosphere.gd) shows each only when it can be seen: a rainbow by day or at dusk, out of the
## fog and the storm; the rest at night, under a sky that isn't all cloud (a red sky at dusk or by day).
##
## Moods ride along the same way (M11): "a creepy graveyard", "a cheerful little inn", "a bleak
## moor" colour the light (eerie: grey-green and misty; cheerful: warm and bright; bleak: drained
## and grey). One mood at a time: a narration naming another replaces it.
##
##   state["sky"] = SkySights.after(old_state, new_state, text)

const SIGHTS := {
	"rainbow": ["rainbow", "rainbows"],
	"aurora": ["northern lights", "southern lights", "aurora", "auroras"],
	"shooting_stars": ["shooting star", "falling star", "meteor", "comet"],
	"full_moon": ["full moon", "harvest moon", "huge moon", "great moon", "big moon", "bright moon", "moon was full"],
	"red_sky": ["red sky", "sky turned red", "sky went red", "blood red", "blood-red", "crimson", "fiery sunset", "red sunset", "sky on fire", "sky ablaze"],
}
## Moods, by the words that say them (a word's start: "ominous" finds "ominously").
const MOODS := {
	"eerie": ["eerie", "creepy", "spooky", "sinister", "haunted", "haunting", "ominous", "menacing", "ghostly", "uncanny", "foreboding", "unsettling", "macabre"],
	"cheerful": ["cheerful", "cheery", "merry", "jolly", "festive", "joyful", "joyous", "lively", "bustling", "welcoming", "bright and"],
	"bleak": ["bleak", "desolate", "forlorn", "dreary", "melancholy", "mournful", "sombre", "somber", "godforsaken", "lifeless"],
}


## The sights a narration names, in SIGHTS' order.
static func named(text: String) -> Array:
	var said := " " + text.to_lower() + " "
	var out := []
	for sight in SIGHTS:
		for words in SIGHTS[sight]:
			if said.contains(" " + str(words)):
				out.append(sight)
				break
	var mood := mood_in(text)
	if mood != "":
		out.append(mood)
	return out


## The mood the world's in now (a state's "sky"), or "".
static func mood_now(state: Dictionary) -> String:
	var moods: Array = state.get("sky", []).filter(func(s): return MOODS.has(s))
	return "" if moods.is_empty() else str(moods[0])


## The mood a narration names ("" if none): the first said, if it names more than one.
static func mood_in(text: String) -> String:
	var said := " " + text.to_lower() + " "
	var first := ""
	var at := said.length()
	for mood in MOODS:
		for words in MOODS[mood]:
			var found := said.find(" " + str(words))
			if found >= 0 and found < at:
				first = mood
				at = found
	return first


## The sights in the sky after a narration: those it names, and those already there unless it
## changed the time or the weather.
static func after(before: Dictionary, now: Dictionary, text: String) -> Array:
	var said := named(text)
	var changed := str(before.get("time_of_day", "")) != str(now.get("time_of_day", "")) or str(before.get("weather", "")) != str(now.get("weather", ""))
	var out: Array = [] if changed else (before.get("sky", []) as Array).duplicate()
	if mood_in(text) != "":
		out = out.filter(func(seen): return not MOODS.has(seen))
	for sight in said:
		if not out.has(sight):
			out.append(sight)
	return out
