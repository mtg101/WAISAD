"""Draft 6 of the language (12 Dec): draft 5, read literally, and the journey going on.

Draft 5 passed 66 of 92 on Qwen, 79 on Gemma. Both read a floating island as sitting in the
water (the narration's magic explained away), took a traveller who isn't said to move as stopped,
and riding in through a town's gate as still travelling. So: take the narration literally;
unless it says the traveller stops, arrives or stays, the journey goes on; reaching or entering
somewhere is arriving. "Following" named as such.
"""

NUM = {"type": "number"}
WORDS = {"type": "string"}

SURFACE = {
    "type": "object",
    "description": "What a ground, a way or a thing's skin is: in plain words, and its main colour.",
    "properties": {"what": WORDS, "colour": {"type": "string", "description": "#rrggbb"}},
    "required": ["what", "colour"],
}

AT = {
    "type": "object",
    "description": ("Where it is. stretch: the number of the traveller's stretch it's beside (0 first), or -1 at the place where the traveller "
                    "stops or stays. along: 0 to 1 along that stretch. bearing_deg from the way ahead: -90 left, 90 right, 0 ahead, 180 behind. "
                    "distance_m from the traveller's way. height_m: how far its bottom is above the ground or water under it: 0 for anything "
                    "standing or floating on the surface, above 0 for anything in the air."),
    "properties": {"stretch": {"type": "integer"}, "along": NUM, "bearing_deg": NUM, "distance_m": NUM, "height_m": NUM},
    "required": ["stretch", "along", "bearing_deg", "distance_m", "height_m"],
}

PATH = {
    "type": "object",
    "description": ("How it moves. still; flying or going round in circles (the whole thing travels round and round one spot); "
                    "passing across and away (it travels across the scene, heading_deg from the way ahead); following the traveller (it "
                    "goes along with the traveller, behind or beside, keeping up with them, for for_m metres, then its own way); spinning in place (it stays put "
                    "and it, or a part of it such as sails, a wheel or a lamp, rotates: what_spins names that part)."),
    "properties": {
        "kind": {"type": "string", "enum": ["still", "flying or going round in circles", "passing across and away", "following the traveller", "spinning in place"]},
        "speed_m_s": NUM, "heading_deg": NUM, "for_m": NUM, "what_spins": WORDS,
    },
    "required": ["kind", "speed_m_s"],
}

THING = {
    "type": "object",
    "description": "Anything there now: a building, a creature, a boat, a wall, a tree, a flock. Made from its words.",
    "properties": {
        "id": WORDS,
        "what": {"type": "string", "description": "What it is, in a few plain words (it's designed from these)."},
        "count": {"type": "integer"},
        "size_m": {"type": "array", "items": NUM, "description": "width, depth, height of one"},
        "arrangement": {"type": "string", "enum": ["just one", "ring round", "in a line", "cluster", "scattered"],
                        "description": "how it's laid out: a wall or fence enclosing something, or stones in a circle, is one thing laid out as a ring round, not separate pieces"},
        "extent_m": {"type": "number", "description": "how far the arrangement spreads: a ring's radius, a line's length"},
        "hangs_on": {"type": "string", "description": "the id of the thing it's part of or hangs from, or ''"},
        "at": AT,
        "path": PATH,
        "colour": {"type": "string", "description": "#rrggbb"},
    },
    "required": ["id", "what", "count", "size_m", "arrangement", "hangs_on", "at", "path", "colour"],
}

GROUND = {
    "type": "object",
    "description": "A stretch of ground: where, what it is, and what grows or lies scattered on it.",
    "properties": {
        "where": {"type": "string", "enum": ["everywhere", "left", "right", "ahead", "around the place"]},
        "stretch": {"type": "integer", "description": "the traveller's stretch it's beside, or -1 for the place"},
        "surface": SURFACE,
        "scatter": {"type": "array", "items": {"type": "object", "properties": {"what": WORDS, "per_100_m2": NUM},
                                               "required": ["what", "per_100_m2"]}},
    },
    "required": ["where", "stretch", "surface", "scatter"],
}

STRETCH = {
    "type": "object",
    "description": "A stretch of the traveller's way.",
    "properties": {
        "length_m": NUM,
        "turn_deg": {"type": "number", "description": "the whole change of direction over the stretch, - left, + right: a right-angle bend is 90, a bend that doubles back on itself 180"},
        "climb_m": {"type": "number", "description": "how far it rises (- falls)"},
        "way": SURFACE,
        "way_width_m": NUM,
        "hides_what_follows": {"type": "boolean", "description": "does it end out of sight of what's next (a crest, a bend, a tunnel, fog)?"},
    },
    "required": ["length_m", "turn_deg", "climb_m", "way", "way_width_m", "hides_what_follows"],
}

PARTICLES = {
    "type": "object",
    "description": "Rain, snow, smoke, sparks, dust, falling leaves...",
    "properties": {
        "what": WORDS, "colour": WORDS, "per_m3": NUM,
        "fall_m_s": {"type": "number", "description": "- rises"},
        "where": {"type": "string", "description": "'everywhere' or the id of what it comes from"},
    },
    "required": ["what", "colour", "per_m3", "fall_m_s", "where"],
}

LIGHT = {
    "type": "object",
    "properties": {
        "sun_height_deg": NUM, "sky_colour": WORDS,
        "cloud": {"type": "number", "description": "0 to 1"}, "haze": {"type": "number", "description": "0 to 1: mist, fog, dust in the air"},
    },
    "required": ["sun_height_deg", "sky_colour", "cloud", "haze"],
}


def schema(reading: bool) -> dict:
    props = {}
    if reading:
        props["reading"] = {"type": "string", "description": "First, in two or three short sentences of your own: how the traveller moves, what's there and where."}
    props["ends"] = {"type": "string", "enum": ["still travelling", "stopped or staying"],
                     "description": ("Where the traveller is when the narration ends. The journey goes on unless the narration says the traveller "
                                     "stops, arrives or stays: still travelling, passing things by, whatever else happens around them. stopped or "
                                     "staying: they've reached or entered somewhere and are there now, stopped, or were already somewhere and "
                                     "haven't left.")}
    props["place"] = {"type": "string", "description": "the place, in plain words, if the traveller ends at one, else ''"}
    props["stretches"] = {"type": "array", "items": STRETCH, "description": "the traveller's way during the narration, in order (none if they don't move)"}
    props["ground"] = {"type": "array", "items": GROUND}
    props["things"] = {"type": "array", "items": THING, "description": "only what's there now"}
    props["particles"] = {"type": "array", "items": PARTICLES}
    props["light"] = LIGHT
    props["only_mentioned"] = {"type": "array", "items": WORDS,
                               "description": "things named that aren't there now (remembered, left behind, passed up, hoped for): these go here, not in things"}
    return {"type": "object", "properties": props, "required": list(props)}




def guide(node: dict, name: str = "", depth: int = 0) -> list:
    """Lines describing every field of the answer, from the schema's own descriptions."""
    lines = []
    for key, sub in node.get("properties", {}).items():
        item = sub.get("items", sub) if sub.get("type") == "array" else sub
        bits = [sub.get("description") or item.get("description") or ""]
        if item.get("enum"):
            bits.append("one of: " + ", ".join(item["enum"]))
        if sub.get("type") == "array":
            bits.append("a list")
        text = "; ".join(b for b in bits if b)
        lines.append("%s- %s%s" % ("  " * depth, key, (": " + text) if text else ""))
        if item.get("properties"):
            lines += guide(item, key, depth + 1)
    return lines


INSTRUCTIONS = ("""You turn a player's narration into a world a game will build. The player narrates a journey, and whatever they narrate happens. Write what the narration makes happen, in the answer's building blocks: the traveller's way (stretches that turn and climb), the ground beside it, the things there (where each is, how it moves), particles, and the light. Take the narration literally, however strange: whatever it says is so, exactly as it says. Nothing is chosen from a list of kinds: say in plain words what each thing or surface is, and give its numbers. Be brief: leave out anything the narration and the scene don't need. Sizes in metres, colours as #rrggbb.

The answer's fields:
""" + "\n".join(guide(schema(True))).replace("{", "{{").replace("}", "}}") + """

Where the traveller is before the narration: {where}. It is {time}, and the weather is {weather}.

Narration: "{narration}"
""")
