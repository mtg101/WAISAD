"""Draft 2 of the language (11 Dec): draft 1 shortened and its words defined.

- "ends" defined: at a place only when the traveller has arrived or stopped somewhere, or is
  staying where they are; passing something, or anything still going on, is on the way.
- Surfaces by name: what it is in plain words and a colour; how it's painted is the builder's
  (an image model's, later). Roughness, patterns and scales gone.
- Fewer numbers a thing: size, where, how it moves; extent and the path's parts only where needed.
- The reading kept (it helped), kept short.
- Height defined from what holds a thing up, so something flying or floating isn't stood on the
  ground; only-mentioned things said to be left out of what's there.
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
    "description": ("How it moves. still; circle (round and round where it is); line (crossing the scene, heading_deg from the way ahead); "
                    "follow (keeps pace with the traveller for a while, for_m metres, then goes its own way); spin (turns in place: "
                    "what_spins names the part that turns, or '' if the whole thing does)."),
    "properties": {
        "kind": {"type": "string", "enum": ["still", "circle", "line", "follow", "spin"]},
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
        "arrangement": {"type": "string", "enum": ["single", "ring", "line", "cluster", "scattered"],
                        "description": "how the count are laid out (a ring goes all the way round, as a wall round a town or a yard)"},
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
        "turn_deg": {"type": "number", "description": "how far the way turns over it: - left, + right; 180 doubles back"},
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
    props["ends"] = {"type": "string", "enum": ["at a place", "on the way"],
                     "description": ("at a place: by the end the traveller has arrived or stopped somewhere, or is staying where they are. "
                                     "on the way: they're still travelling, passing things by.")}
    props["place"] = {"type": "string", "description": "the place, in plain words, if the traveller ends at one, else ''"}
    props["stretches"] = {"type": "array", "items": STRETCH, "description": "the traveller's way during the narration, in order (none if they don't move)"}
    props["ground"] = {"type": "array", "items": GROUND}
    props["things"] = {"type": "array", "items": THING, "description": "only what's there now"}
    props["particles"] = {"type": "array", "items": PARTICLES}
    props["light"] = LIGHT
    props["only_mentioned"] = {"type": "array", "items": WORDS,
                               "description": "things named that aren't there now (remembered, left behind, passed up, hoped for): these go here, not in things"}
    return {"type": "object", "properties": props, "required": list(props)}


INSTRUCTIONS = """You turn a player's narration into a world a game will build. The player narrates a journey, and whatever they narrate happens. Write what the narration makes happen, in the answer's building blocks: the traveller's way (stretches that turn and climb), the ground beside it, the things there (where each is, how it moves), particles, and the light. Nothing is chosen from a list of kinds: say in plain words what each thing or surface is, and give its numbers. Be brief: leave out anything the narration and the scene don't need. Sizes in metres, colours as #rrggbb.

Where the traveller is before the narration: {where}. It is {time}, and the weather is {weather}.

Narration: "{narration}"
"""
