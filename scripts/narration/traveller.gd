extends RefCounted
# gdlint: disable=max-line-length
## The storyteller playing the traveller (autoplay.gd): it makes up a quest, then, turn by turn,
## says what happens next from where the traveller is (SuggestBar.context_of) and what was said
## before, as a player would: journeys, arrivals, going to things at a place, the weather and the
## time changing, and strange things seen. For long runs that test the game with nobody at it.
##
##   var reply := await backend.ask_json(Traveller.messages(quest, context, turn, turns), Traveller.schema())
##   var next := Traveller.parse(reply["text"])   # {"quest", "narration"}, or {} if unusable

## Longer than this, and only its first sentence is said.
const MOST_WORDS := 40
## After this many turns at one place, the traveller's told to move on (it stayed watching a
## music box for nine).
const LINGER := 3
const RULES := """You are playing a traveller in a game that builds whatever is said: a rustic countryside of roads, rivers, villages and inns, with the odd early railway, where strange and wonderful things can turn up. You narrate the journey, turn by turn, to test how the game copes.
- quest: the traveller's quest, in one sentence. If one is given, keep it word for word; if not, make one up.
- narration: what happens next, as a player would type it: one short sentence, at most 30 words, in the past tense, as "we". No one speaks: no dialogue, no quotes. Go on from where the traveller is and what happened last.
Over the turns, mix: travelling on (roads, rivers, hills, woods, bridges, by carriage, boat or train), arriving at places (an inn, a hamlet, a mill, a port, a castle, a monastery...), going to something at the place you've arrived at, the weather or the time of day changing, and strange or wonderful things seen on the way or at a place (creatures, machines, ruins, sights in the sky). Name things plainly, so they can be built. Each turn moves the story on to something new: never the same moment, stretch or thing again in smaller steps. Never repeat what was said before. Follow the quest towards its end."""


static func schema() -> Dictionary:
	return {"type": "object", "title": "traveller", "properties": {"quest": {"type": "string"}, "narration": {"type": "string"}}, "required": ["quest", "narration"]}


## The chat for the next turn (turn counts from 1).
static func messages(quest: String, context: Dictionary, turn: int, turns: int) -> Array:
	var lines := ["Quest: %s" % (quest if quest != "" else "(none yet: make one up)"), "Turn %d of %d." % [turn, turns],
		"Now: %s, %s, travelling by %s." % [context.get("time_of_day", "day"), context.get("weather", "clear"), context.get("travel_mode", "road")]]
	if str(context.get("where", "")) != "":
		lines.append("Where: %s." % context["where"])
	if str(context.get("place", "")) != "":
		lines.append("Place: %s." % context["place"])
	if not context.get("things", []).is_empty():
		lines.append("Things here: %s." % ", ".join(PackedStringArray(context["things"])))
	if int(context.get("lingering", 0)) >= LINGER:
		lines.append("You've been at this place for %d turns: now set off somewhere new." % int(context["lingering"]))
	if not context.get("recent", []).is_empty():
		lines.append("Said before: " + " | ".join(PackedStringArray(context["recent"])))
	return [{"role": "system", "content": RULES}, {"role": "user", "content": "\n".join(PackedStringArray(lines))}]


## The reply read: {"quest", "narration"}, or {} if there's no narration in it. One that runs on is
## cut to its first sentence, as a player would say it.
static func parse(text: String) -> Dictionary:
	var got = JSON.parse_string(text)
	if not got is Dictionary or str(got.get("narration", "")).strip_edges() == "":
		return {}
	var said := str(got["narration"]).strip_edges()
	if said.split(" ", false).size() > MOST_WORDS:
		var end := said.find(". ")
		said = said.left(end + 1) if end > 0 else said
	return {"quest": str(got.get("quest", "")).strip_edges(), "narration": said}
