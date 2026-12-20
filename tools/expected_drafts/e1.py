"""Expected, draft 1 (20 Dec): what anyone would expect round a scene that wasn't said, in the language.

Asked after the scene's own reading, with the narration and what was drawn; kept apart from it, so
it only adds. Things in the language's own thing (draft 39's), scattered things on the ground, and
side ways: roads and tracks joining the traveller's way.
"""

ASK = """A player narrates a journey and a game builds what they say. A narration says only what's worth saying: a town "with a castle" has streets of houses too; a beech wood has holly and brambles under the beeches; a long road has lanes and tracks joining it. Below is a narration and what the game drew for it. Say what else anyone would expect to see there that wasn't said, so the scene looks right and full: other things, what's scattered on the ground, and side ways joining the traveller's way. Never anything the narration rules out ("empty", "nothing else", "lone"), nothing already drawn, nothing far-fetched: only the ordinary and expected. Few or none if little more would be there. Sizes in metres, colours as #rrggbb.

The answer's fields:
{guide}

Narration: "{narration}"
What's drawn: {drawn}
"""

SIDE_WAY = {
    "type": "object",
    "description": "a road, lane or track joining the traveller's way",
    "properties": {
        "stretch": {"type": "integer", "description": "the traveller's stretch it joins (0 first)"},
        "along_m": {"type": "number", "description": "how many metres along that stretch"},
        "side": {"type": "string", "enum": ["left", "right"]},
        "angle_deg": {"type": "number", "description": "the angle it leaves at, from the way ahead: 90 straight off to the side"},
        "length_m": {"type": "number"},
        "width_m": {"type": "number"},
        "what": {"type": "string", "description": "what it is, in a few words (a farm track, a cobbled lane)"},
        "colour": {"type": "string", "description": "#rrggbb"},
    },
    "required": ["stretch", "along_m", "side", "angle_deg", "length_m", "width_m", "what", "colour"],
}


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
        "side_ways": {"type": "array", "items": SIDE_WAY}},
        "required": ["things", "scatter", "side_ways"]}
