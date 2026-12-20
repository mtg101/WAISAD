"""Expected, draft 4 (20 Dec): draft 2 with ways meeting the way along the journey, not only in villages: the
language's own side way (left, right or both for a crossing; by land or water), and the asking saying that roads
anywhere people live meet others now and then, and wild country has none. Draft 2's notes:

Expected, draft 2 (20 Dec): draft 1 asking for other kinds, not more of the same; side ways in farmland and villages; and "lone" or "nothing else" meaning nothing more. Draft 1's notes:

 what anyone would expect round a scene that wasn't said, in the language.

Asked after the scene's own reading, with the narration and what was drawn; kept apart from it, so
it only adds. Things in the language's own thing (draft 39's), scattered things on the ground, and
side ways: roads and tracks joining the traveller's way.
"""

ASK = """A player narrates a journey and a game builds what they say. A narration says only what's worth saying; the rest anyone would expect is left unsaid. Below is a narration and what the game drew for it. Say what else anyone would expect to see there that wasn't said, so the scene looks right and full:
- other kinds of thing, not more of what's drawn: a town with a castle has streets of houses, a market cross, a horse trough; a beech wood has holly, brambles and saplings of other kinds under the beeches, a fallen bough; a railway station has a signal, a water tower, benches.
- side ways: wherever people live or farm, other ways meet the road now and then: a lane off to a farm, a track into a field, a fork, a crossroads, a brook running under it; a village or town has its streets joining. Give one or two along the way; none in wild country, where nobody goes.
- what's scattered on the ground, if it's not there yet.
Never anything the narration rules out: "empty", "lone", "nothing else" or "nothing but" mean nothing more is there. Nothing already drawn, nothing far-fetched: only the ordinary and expected. Sizes in metres, colours as #rrggbb.

The answer's fields:
{guide}

Narration: "{narration}"
What's drawn: {drawn}
"""

def schema(lang) -> dict:
    thing = lang.thing()
    scatter = {"type": "object", "description": "something many of lie scattered on the ground",
               "properties": {"where": {"type": "string", "enum": ["everywhere", "left", "right", "around the place"]},
                              "what": {"type": "string"}, "per_100_m2": {"type": "number"},
                              "height_m": {"type": "number", "description": "how tall one of them is, in metres, at its real size"}},
               "required": ["where", "what", "per_100_m2", "height_m"]}
    return {"type": "object", "properties": {
        "things": {"type": "array", "items": thing, "description": "other things anyone would expect there, not said and not drawn"},
        "scatter": {"type": "array", "items": scatter},
        "side_ways": {"type": "array", "items": lang.SIDE_WAY}},
        "required": ["things", "scatter", "side_ways"]}
