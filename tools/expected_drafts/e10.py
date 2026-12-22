"""Expected, draft 10 (22 Dec): draft 9 in one list: draft 9's three lists of things each carried the thing's
whole description, so the question grew from about 1,250 tokens to 2,800 and overran the 4,096-token context
(11 of 16 lived-in runs cut off). Now one list of things, each saying first which it is (left at work, life,
or another kind of thing), so a thing is described once; draft 9's order kept. Draft 9's notes:

Expected, draft 9 (22 Dec): draft 8 with the lived-in lists asked first, before the other things: draft 8
left its list of what's left at work empty in 13 of 16 lived-in runs (the trained 4B learnt draft 6's answers,
which had no such list), and gave moving things in 3; so what's left at work and the small life moving
(a list of its own now) come first in the answer and the asking. 8 of 28. Draft 8's notes:

Expected, draft 8 (22 Dec): draft 7 with the lived-in asks put plainly: draft 7's "signs" were read as
signboards (an inn sign, a farm sign, a milestone), so the list is what people have left at work, with no
"sign" in it; its animals stood still (cows grazing, chickens pecking with no moving), so each living thing
is asked how it moves; and its examples changed, as one was copied (a sack trolley half loaded at the
watermill). 10 of 28 (draft 6: 6). Draft 7's notes:

Expected, draft 7 (22 Dec): draft 6 with the scene lived in: signs of what's going on (people at their
business, shown by what they've left beside what it belongs to), in a list of their own so they can be
counted, none in wild country; and small life moving among the things, in the language's own kinds of
moving. Draft 6's notes:

Expected, draft 6 (20 Dec): draft 5 saying how the angle goes (draft 5's crossings came at 0 degrees, along the
road, and some angles were below 0). Draft 5's notes:

Expected, draft 5 (20 Dec): draft 4 asking for a mix of side ways (draft 4's were all lanes off to one
side: no crossroads, no water, no fork), and the angle always between 10 and 170. Draft 4's notes:

Expected, draft 4 (20 Dec): draft 2 with ways meeting the way along the journey, not only in villages: the
language's own side way (left, right or both for a crossing; by land or water), and the asking saying that roads
anywhere people live meet others now and then, and wild country has none. Draft 2's notes:

Expected, draft 2 (20 Dec): draft 1 asking for other kinds, not more of the same; side ways in farmland and villages; and "lone" or "nothing else" meaning nothing more. Draft 1's notes:

 what anyone would expect round a scene that wasn't said, in the language.

Asked after the scene's own reading, with the narration and what was drawn; kept apart from it, so
it only adds. Things in the language's own thing (draft 39's), scattered things on the ground, and
side ways: roads and tracks joining the traveller's way.
"""

ASK = """A player narrates a journey and a game builds what they say. A narration says only what's worth saying; the rest anyone would expect is left unsaid. Below is a narration and what the game drew for it. Say what else anyone would expect to see there that wasn't said, so the scene looks right and full, in one list of things, each saying first which of these it is:
- left at work: wherever people live or work, one or two things that show someone in the middle of a job, beside what the job is on: a woodpile half split with the axe in the block by a mountain hut, a ladder against an orchard tree with a full basket under it, a half-painted boat on trestles with a paint pot by it, a hide stretched on a frame outside a tent. Never a signboard or a notice: what's left mid-job. None in wild country.
- life: a few small living things going about, only what belongs there, each moving as it does (never still): pigeons going round over a square, a cat crossing a yard, goats wandering across a hillside, a heron flying off a pond.
- another kind of thing: other kinds of thing, not more of what's drawn: a town with a castle has streets of houses, a market cross, a horse trough; a beech wood has holly, brambles and saplings of other kinds under the beeches, a fallen bough; a railway station has a signal, a water tower, benches.
- side ways: wherever people live or farm, other ways meet the road now and then, each its own kind: one crosses it (side both: a crossroads, a stream under a bridge), one bears off at a slant (a fork), one joins from a side (a drove road, a sunken lane), and water is a way too (a ditch, a brook, a mill race). A village or town has its streets meeting the road. Give one or two along the way; none in wild country, where nobody goes. Its angle is how far it turns from the way ahead, always from 10 to 170, whichever side it goes: a crossroads 90, a fork 25, never 0 (that runs along the road) and never below 0.
- what's scattered on the ground, if it's not there yet.
Never anything the narration rules out: "empty", "lone", "nothing else" or "nothing but" mean nothing more is there. Nothing already drawn, nothing far-fetched: only the ordinary and expected. Sizes in metres, colours as #rrggbb.

The answer's fields:
{guide}

Narration: "{narration}"
What's drawn: {drawn}
"""

def schema(lang) -> dict:
    thing = lang.thing()
    left_out = ("lit_windows", "lit_at_dusk", "gives_light", "light_colour")  # draft 46's lamps and draft 47's lights: asked with them, 20 of 28 fell to 12 (longer answers, two ran out)
    thing = {**thing, "properties": {k: v for k, v in thing["properties"].items() if k not in left_out},
             "required": [k for k in thing.get("required", []) if k not in left_out]}
    which = {"type": "string", "enum": ["left at work", "life", "another kind of thing"],
             "description": "which it is: what people have left mid-job (never a signboard; none in wild country), small life going about (moving as it does, never still), or another kind of thing"}
    thing = {**thing, "properties": {"which": which, **thing["properties"]}, "required": ["which"] + list(thing.get("required", []))}
    scatter = {"type": "object", "description": "something many of lie scattered on the ground",
               "properties": {"where": {"type": "string", "enum": ["everywhere", "left", "right", "around the place"]},
                              "what": {"type": "string"}, "per_100_m2": {"type": "number"},
                              "height_m": {"type": "number", "description": "how tall one of them is, in metres, at its real size"}},
               "required": ["where", "what", "per_100_m2", "height_m"]}
    return {"type": "object", "properties": {
        "things": {"type": "array", "items": thing, "description": "what anyone would expect there, not said and not drawn: left at work and life first, then other kinds of thing"},
        "scatter": {"type": "array", "items": scatter},
        "side_ways": {"type": "array", "items": lang.SIDE_WAY}},
        "required": ["things", "scatter", "side_ways"]}
