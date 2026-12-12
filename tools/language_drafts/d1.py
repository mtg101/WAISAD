"""Draft 1 of the language (11 Dec): the first try. Every surface in full (colour, roughness,
pattern), no definition of "ends". Qwen 20 of 32 leaving "ends" aside; 3,000 characters, 20 s an answer."""

NUM = {"type": "number"}
WORDS = {"type": "string"}

SURFACE = {
    "type": "object",
    "description": "What a ground, a road or a thing's skin looks like.",
    "properties": {
        "what": {"type": "string", "description": "In plain words, what it is."},
        "colour": {"type": "string", "description": "#rrggbb"},
        "roughness": {"type": "number", "description": "0 glassy to 1 matt"},
        "pattern": {"type": "string", "enum": ["none", "noise", "tiles", "planks", "stripes", "cracks", "ripples"]},
        "pattern_scale_m": NUM,
        "liquid": {"type": "boolean"},
    },
    "required": ["what", "colour", "roughness", "pattern", "pattern_scale_m", "liquid"],
}

AT = {
    "type": "object",
    "description": "Where it is. stretch: the number of the traveller's stretch it's beside (0 first), or -1 for the place the traveller ends at. along: 0 to 1 along that stretch (at a place, 0). bearing_deg: from the way ahead, -90 left, 90 right, 0 ahead, 180 behind. distance_m from the way (or from where the traveller stops). height_m above the ground.",
    "properties": {"stretch": {"type": "integer"}, "along": NUM, "bearing_deg": NUM, "distance_m": NUM, "height_m": NUM},
    "required": ["stretch", "along", "bearing_deg", "distance_m", "height_m"],
}

PATH = {
    "type": "object",
    "description": "How it moves. still; circle (round where it is, radius_m); line (across, heading_deg from the way ahead); follow (keeps pace with the traveller for for_m metres, then goes its own way); spin (turns in place, or its moving parts do: what_spins). speed_m_s.",
    "properties": {
        "kind": {"type": "string", "enum": ["still", "circle", "line", "follow", "spin"]},
        "speed_m_s": NUM, "radius_m": NUM, "heading_deg": NUM, "for_m": NUM,
        "what_spins": {"type": "string", "description": "the part that turns, or '' for the whole"},
    },
    "required": ["kind", "speed_m_s", "radius_m", "heading_deg", "for_m", "what_spins"],
}

THING = {
    "type": "object",
    "description": "Anything there: a building, a creature, a boat, a wall, a tree, a flock. Made from its words.",
    "properties": {
        "id": WORDS,
        "what": {"type": "string", "description": "What it is, in a few plain words (it's designed from these)."},
        "count": {"type": "integer"},
        "size_m": {"type": "array", "items": NUM, "description": "width, depth, height of one"},
        "arrangement": {"type": "string", "enum": ["single", "ring", "line", "cluster", "scattered"], "description": "how the count are laid out; a ring goes round (a wall round a town)"},
        "extent_m": {"type": "number", "description": "how far the arrangement spreads (a ring's radius, a line's length)"},
        "hangs_on": {"type": "string", "description": "the id of the thing it's part of or hangs from, or ''"},
        "at": AT,
        "path": PATH,
        "surface": SURFACE,
    },
    "required": ["id", "what", "count", "size_m", "arrangement", "extent_m", "hangs_on", "at", "path", "surface"],
}

GROUND = {
    "type": "object",
    "description": "A stretch of ground: where, what it's made of, and what grows or lies scattered on it.",
    "properties": {
        "where": {"type": "string", "enum": ["everywhere", "left", "right", "ahead", "around the place"]},
        "stretch": {"type": "integer", "description": "the traveller's stretch it's beside, or -1 for the place"},
        "surface": SURFACE,
        "scatter": {"type": "array", "items": {"type": "object", "properties": {
            "what": WORDS, "per_100_m2": NUM, "size_m": NUM}, "required": ["what", "per_100_m2", "size_m"]}},
    },
    "required": ["where", "stretch", "surface", "scatter"],
}

STRETCH = {
    "type": "object",
    "description": "A stretch of the traveller's way.",
    "properties": {
        "length_m": NUM,
        "turn_deg": {"type": "number", "description": "how far the way turns over it: - left, + right; 180 doubles back"},
        "turn_radius_m": NUM,
        "climb_m": {"type": "number", "description": "how far it rises (- falls)"},
        "way": SURFACE,
        "way_width_m": NUM,
        "hides_what_follows": {"type": "boolean", "description": "does it end out of sight of what's next (a crest, a bend, a tunnel, fog)?"},
    },
    "required": ["length_m", "turn_deg", "turn_radius_m", "climb_m", "way", "way_width_m", "hides_what_follows"],
}

PARTICLES = {
    "type": "object",
    "properties": {
        "what": WORDS, "colour": WORDS, "size_m": NUM, "per_m3": NUM,
        "fall_m_s": {"type": "number", "description": "- rises"},
        "where": {"type": "string", "description": "'everywhere' or the id of what it comes from"},
    },
    "required": ["what", "colour", "size_m", "per_m3", "fall_m_s", "where"],
}

LIGHT = {
    "type": "object",
    "properties": {
        "sun_height_deg": NUM, "sun_colour": WORDS, "sky_colour": WORDS,
        "cloud": {"type": "number", "description": "0 to 1"}, "haze": {"type": "number", "description": "0 to 1"},
    },
    "required": ["sun_height_deg", "sun_colour", "sky_colour", "cloud", "haze"],
}


def schema(reading: bool) -> dict:
    props = {}
    if reading:
        props["reading"] = {"type": "string", "description": "First, in your own words: what the narration says about movement, what's there and where."}
    props["ends"] = {"type": "string", "enum": ["at a place", "on the way"]}
    props["place"] = {"type": "string", "description": "what the place is, in plain words, if the traveller ends at one, else ''"}
    props["stretches"] = {"type": "array", "items": STRETCH, "description": "the traveller's way during the narration, in order (none if they don't move)"}
    props["ground"] = {"type": "array", "items": GROUND}
    props["things"] = {"type": "array", "items": THING}
    props["particles"] = {"type": "array", "items": PARTICLES}
    props["light"] = LIGHT
    props["only_mentioned"] = {"type": "array", "items": WORDS, "description": "things named that aren't there now: remembered, behind, refused, hoped for"}
    return {"type": "object", "properties": props, "required": list(props)}


INSTRUCTIONS = """You turn a player's narration into a world a game will build. The player narrates a journey, and whatever they narrate happens. You write what the narration makes happen, in the building blocks described by the answer's schema: the traveller's way (stretches that turn and climb), the ground beside it (its surface and what's scattered on it), the things there (each with where it is, how it moves and its surface), particles (rain, snow, smoke, sparks...), and the light. Nothing is chosen from a list of kinds: say in plain words what each thing or surface is, and give the numbers for it. Be concrete and physical. Sizes in metres, colours as #rrggbb.

Where the traveller is before the narration: {where}. It is {time}, and the weather is {weather}.

Narration: "{narration}"
"""
