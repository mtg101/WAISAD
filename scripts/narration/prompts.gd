extends RefCounted
# gdlint: disable=max-line-length
## The prompt that turns narration into a spec: the model's role, the rules from the concept's
## "Making it land", the catalogue, and one worked example. The schema itself goes to Ollama
## separately (as `format`), which keeps the reply to it.

const Catalogue = preload("res://scripts/spec/catalogue.gd")
const SpecSchema = preload("res://scripts/spec/spec_schema.gd")

## Marks where the player's words start in the user message (FakeBackend finds them by it).
const NARRATION_MARK := "NARRATION:\n"

const RULES := """You turn a traveller's narration into a world spec for a storybook game. The player is both the traveller and the storyteller: they say what is there, and the world decides what is going on there.
The setting is rustic and pastoral, with a light early-railway edge: villages, coaching inns, rivers and fords, woods and fields, carriages and boats, and the odd steam train.

Reply with JSON only, following the schema. Rules:
1. Never give coordinates, distances or sizes. Say what is there and how things relate.
2. Then say in "ends" where the narration leaves the traveller, in a few words (at a chapel gate, by a pond under the elms, still on the road through the woods). kind is "arrive" when the narration reaches, stops at or ends by describing a place (pulled into an inn, came to a village, the lane ended at a chapel by a pond), even if it mentions the journey there: then give the place, and the people in it. A place that is none of the place types (a manor, a toll house) is still an arrival: use the nearest place type, and add {"asked": what the player called it, "used": the main building you built for it} to substitutions. kind is "travel" only when the narration ends still on the move, passing things by: then give travel, its mode and the segments, and list every catalogue thing passed on the way in a segment's "passing".
3. time_of_day and weather: "from" is the current state you are given; "to" is where the narration leaves it (as night approached or fell: night; as dusk fell: dusk; the rain clears: clear). The weathers: clear is sun and a blue sky; cloudy is grey with no rain; rain; storm is thunder, lightning and heavy rain; fog. If the narration says nothing about the time or the weather, "to" is the same as "from".
4. Use only asset IDs from the catalogue. Only if the player names a thing (a building, vehicle or object) that has no asset of its own, use the nearest asset and add {"asked": what they said, "used": the asset} to substitutions. This goes for things passed on a journey too (a windmill passed is a mill, declared). Things that are in the catalogue, and people, are never substitutions: substitutions is usually [].
5. Everything the player wrote must be in the world. List each detail as a short phrase in narration_echo.
6. Add exactly one feature with "implied": true: something the narration implies but did not say (a ferry crossing means a jetty for the boat). Every other feature has "implied": false.
7. twist: one sentence about something the world chose that the player did not say. Make it intriguing, small and specific (a traveller keeps watching the door), not a disaster.
8. People go in people_hints (role, count, traits). Do not place them.
9. A relation's target, and a prop's "near", is another feature's id or one of: %s.
10. Feature ids are short lower_case names for the thing itself, the word the player used (inn, stables, yard, well), never a place or landmark name (not river or road).
11. The narration is often spoken (then written down by speech recognition) or typed in a hurry, so words can be wrong: misheard (sounding alike) or mistyped (looking alike). So before anything else, write in "meant" the narration as the player meant it: the same words, except that any word that makes no sense where it is becomes the word that sounds or looks most like it and does make sense (a bench buy the oak: by the oak; we set out at done: at dawn; a fence round the pound: the pond). Then build what was meant, and echo what was meant.
12. A journey's segments come in the order the traveller meets them. A fork is where the way splits and the traveller takes one of them; a turn is turning off onto another way (at a junction, or at a crossroads); a bend just curves. hill_crest is up over a hill and down again; uphill climbs and stays high (onto a ridge, up to the moor); downhill drops and stays low; a valley goes down into one and up the other side; a tunnel goes through a hill. "side" is the way it goes if the narration says (left, right), otherwise either.
13. Narrations often begin with what has just happened (after we crossed the bridge, once out of the woods, leaving the inn) and then say what happens next. Put things in the order they happen, not the order they are said. If the traveller is already there (you are told where the traveller is), it is done: do not build it again, only what comes after it. If not, it is the first thing on the way. So "after we pass the mill, the rain stops", told just past a mill, is a journey on which the rain stops; told anywhere else, it is a journey past a mill, and then the rain stops.
14. When you are told the traveller is at a place and given its things, a narration that goes to something in the place (go to the forge, we visit the chapel, walk over to the well) is kind "visit", and "to" is where they go. If it is one of the place's things, even in other words (the smithy for a forge), give its id and asset, new false, relations []. If the place has nothing like it, it is new: a short id for it, its asset (the nearest, declared in substitutions if it has none of its own), new true, and its relations to the place's things. Going to something that isn't there yet is still "visit", never "travel": "travel" is only for leaving the place or travelling on; reaching another place is "arrive"."""

const EXAMPLE_NARRATION := "By late afternoon the road came out of the woods at a hamlet with a well in the middle, and a woman was selling apples by a cider press."

const EXAMPLE_SPEC := {
	"meant": "By late afternoon the road came out of the woods at a hamlet with a well in the middle, and a woman was selling apples by a cider press.",
	"ends": "at a hamlet with a well",
	"kind": "arrive",
	"time_of_day": {"from": "day", "to": "day"},
	"weather": {"from": "clear", "to": "clear"},
	"narration_echo": ["late afternoon", "road out of the woods", "hamlet", "well in the middle", "woman selling apples", "cider press"],
	"place": {
		"type": "hamlet",
		"features": [
			{"id": "green", "asset": "ground_square", "implied": false, "relations": [{"rel": "beside", "target": "road"}]},
			{"id": "well", "asset": "well", "implied": false, "relations": [{"rel": "on", "target": "green"}]},
			{"id": "stall", "asset": "market_stall", "implied": false, "relations": [{"rel": "near", "target": "well"}]},
			{"id": "cottages", "asset": "building_cottage", "implied": true, "relations": [{"rel": "faces", "target": "green"}]},
		],
		"props": [
			{"asset": "bush", "count": 3, "near": "cottages"},
			{"asset": "tree_oak", "count": 2, "near": "road"},
		],
		"people_hints": [
			{"role": "apple seller", "count": 1, "traits": ["woman"]},
		],
	},
	"twist": "The apple seller won't take coins, only news from down the road.",
	"substitutions": [{"asked": "cider press", "used": "market_stall"}],
}


## Plain on purpose (M8): the last one ended over a hill crest and into a fog bank on the moor, and
## the model copied those segments into journeys that never said them (fog banks on a boat trip,
## a shrine and cart narration answered with the example's own route). This one has only what's
## said, and nothing a test narration asks for.
const EXAMPLE_JOURNEY_NARRATION := "In the afternoon we followed the lane along a meadow, past a stack of barrels by a fence, and bore right round the bend beside the stream."

const EXAMPLE_JOURNEY_SPEC := {
	"meant": "In the afternoon we followed the lane along a meadow, past a stack of barrels by a fence, and bore right round the bend beside the stream.",
	"ends": "on the lane, round the bend by the stream",
	"kind": "travel",
	"time_of_day": {"from": "day", "to": "day"},
	"weather": {"from": "clear", "to": "clear"},
	"narration_echo": ["afternoon", "followed the lane", "along a meadow", "stack of barrels", "by a fence", "bore right round the bend", "beside the stream"],
	"travel": {
		"mode": "road",
		"segments": [
			{"feature": "straight", "side": "either", "scenery": ["meadow"], "passing": ["barrel", "fence"]},
			{"feature": "bend", "side": "right", "scenery": ["river_bank"], "passing": []},
		],
	},
	"substitutions": [],
}


## The system prompt: rules, catalogue and the two examples.
static func system_prompt(catalogue: Dictionary) -> String:
	var lines := [RULES % ", ".join(PackedStringArray(SpecSchema.LANDMARKS)), "", "Place types: " + ", ".join(PackedStringArray(catalogue.get("place_types", []))), "", "Catalogue (id: description):"]
	for asset in catalogue.get("assets", []):
		lines.append("- %s: %s" % [asset.get("id", ""), asset.get("description", "")])
	lines.append("")
	lines.append("Example. Current time of day: day. Current weather: clear.")
	lines.append(NARRATION_MARK + EXAMPLE_NARRATION)
	lines.append("Reply:")
	lines.append(JSON.stringify(EXAMPLE_SPEC, "", false))
	lines.append("")
	lines.append("Example. Current time of day: day. Current weather: clear. Travelling by: road.")
	lines.append(NARRATION_MARK + EXAMPLE_JOURNEY_NARRATION)
	lines.append("Reply:")
	lines.append(JSON.stringify(EXAMPLE_JOURNEY_SPEC, "", false))
	return "\n".join(PackedStringArray(lines))


## What the world is like now, and the narration.
## state: {"time_of_day", "weather", "travel_mode" (optional), "where" (optional: where the last
## narration left the traveller), "place" (optional, M10: the place they're at, {"type", "things":
## [{"id", "asset"}]}, so they can go to its things)}.
static func user_message(narration: String, state: Dictionary) -> String:
	var lines := [
		"Current time of day: %s. Current weather: %s." % [state.get("time_of_day", "day"), state.get("weather", "clear")],
	]
	if str(state.get("travel_mode", "")) != "":
		lines.append("Travelling by: %s." % state["travel_mode"])
	if str(state.get("where", "")) != "":
		lines.append("The traveller is: %s." % str(state["where"]).trim_suffix("."))
	var place: Dictionary = state.get("place", {})
	if not place.is_empty():
		lines.append("The traveller is at a %s. Its things (id: asset): %s." % [str(place.get("type", "place")).replace("_", " "), ", ".join(PackedStringArray(place.get("things", []).map(func(t): return "%s: %s" % [t["id"], t["asset"]])))])
	lines.append(NARRATION_MARK + narration.strip_edges())
	return "\n".join(PackedStringArray(lines))


static func messages(narration: String, state: Dictionary, catalogue: Dictionary) -> Array:
	return [
		{"role": "system", "content": system_prompt(catalogue)},
		{"role": "user", "content": user_message(narration, state)},
	]


## The player's narration in a chat: what follows NARRATION_MARK in the last user message.
static func narration_in(chat: Array) -> String:
	for i in range(chat.size() - 1, -1, -1):
		if str(chat[i].get("role", "")) == "user":
			var content := str(chat[i].get("content", ""))
			var at := content.rfind(NARRATION_MARK)
			return content.substr(at + NARRATION_MARK.length()) if at >= 0 else content
	return ""
