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

Reply with JSON only, following the schema. Rules:
1. Never give coordinates, distances or sizes. Say what is there and how things relate.
2. kind is "arrive" when the narration reaches or stops at a place (pulled into an inn, came to a village, arrived at the river), even if it mentions the journey there: then give the place, and the people in it. kind is "travel" only when the narration ends still on the move: then give travel, its mode and the segments passed.
3. time_of_day and weather: "from" is the current state you are given; "to" is where the narration leaves it.
4. Use only asset IDs from the catalogue. Only if the player names a thing (a building, vehicle or object) that has no asset of its own, use the nearest asset and add {"asked": what they said, "used": the asset} to substitutions. Things that are in the catalogue, and people, are never substitutions: substitutions is usually [].
5. Everything the player wrote must be in the world. List each detail as a short phrase in narration_echo.
6. Add exactly one feature with "implied": true: something the narration implies but did not say (a ferry crossing means a jetty for the boat). Every other feature has "implied": false.
7. twist: one sentence about something the world chose that the player did not say. Make it intriguing, small and specific (a traveller keeps watching the door), not a disaster.
8. People go in people_hints (role, count, traits). Do not place them.
9. A relation's target, and a prop's "near", is another feature's id or one of: %s.
10. Feature ids are short lower_case names (inn, stables, yard)."""

const EXAMPLE_NARRATION := "By late afternoon the road came out of the woods at a hamlet with a well in the middle, and a woman was selling apples from a tent."

const EXAMPLE_SPEC := {
	"kind": "arrive",
	"time_of_day": {"from": "day", "to": "day"},
	"weather": {"from": "clear", "to": "clear"},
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
	"substitutions": [{"asked": "tent", "used": "market_stall"}],
	"narration_echo": ["late afternoon", "road out of the woods", "hamlet", "well in the middle", "woman selling apples", "tent"],
}


## The system prompt: rules, catalogue and the example.
static func system_prompt(catalogue: Dictionary) -> String:
	var lines := [RULES % ", ".join(PackedStringArray(SpecSchema.LANDMARKS)), "", "Place types: " + ", ".join(PackedStringArray(catalogue.get("place_types", []))), "", "Catalogue (id: description):"]
	for asset in catalogue.get("assets", []):
		lines.append("- %s: %s" % [asset.get("id", ""), asset.get("description", "")])
	lines.append("")
	lines.append("Example. Current time of day: day. Current weather: clear.")
	lines.append(NARRATION_MARK + EXAMPLE_NARRATION)
	lines.append("Reply:")
	lines.append(JSON.stringify(EXAMPLE_SPEC))
	return "\n".join(PackedStringArray(lines))


## What the world is like now, and the narration.
## state: {"time_of_day", "weather", "travel_mode" (optional)}.
static func user_message(narration: String, state: Dictionary) -> String:
	var lines := [
		"Current time of day: %s. Current weather: %s." % [state.get("time_of_day", "day"), state.get("weather", "clear")],
	]
	if str(state.get("travel_mode", "")) != "":
		lines.append("Travelling by: %s." % state["travel_mode"])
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
