extends RefCounted
# gdlint: disable=max-line-length
## Designs for a scene's things, asked of the storyteller one at a time: each thing's words, what
## the answer says of it (its size and colour, or what it's scattered on) and the narration. The
## asking is tools/scene_try.py's (design ask 3), word for word, as measured there (llm-tuning.md,
## "Scenes as pictures", s6 and s11): first how the thing looks, part by part in words, then a shape
## for each part, round parts upright unless turned to lie down.
##
##   var design: Dictionary = await SceneDesigns.ask(backend, "a stone well", "One is about ...", narration)
##
## {} if the reply isn't a design. Logged as "design".

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const SchemaCheck = preload("res://scripts/spec/schema_check.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

const ASK := """Design one thing for a 3D world out of simple shapes, so that anyone seeing it would know what it is.
Shapes: box, sphere, cylinder (upright), cone (point up), torus (a flat ring), capsule (upright).
Each part: its shape; size_m [x, y, z] in metres (x its length, front to back; y its height; z its width); at_m [x, y, z], where the bottom centre of the part is, with the thing standing on y = 0, its middle at x = 0, z = 0 and its front towards +x; turn_deg [x, y, z], how far the part is turned: a cylinder, cone or capsule stands upright unturned, [0, 0, 0], as a trunk, a leg, a post or a chimney does; turn one only to lay it down or tilt it (a wheel, an axle, a log, an oar): [90, 0, 0] lays it along z, [0, 0, 90] along x; colour as #rrggbb.
Parts touch or overlap: nothing floats loose unless it should. Every part must be seen from outside: a part wholly inside another can't be seen, so a part on top of another starts where the other ends (its at_m y is the other's at_m y plus its height). Use as few parts as make it clear (2 to 12), the biggest first.

The thing: %s
%s
It's in this scene: "%s"
"""
const LOOKS_FIRST := """First, in "looks": what someone would see of it from outside, part by part: each part that gives it its shape, how big it is beside the others, where it is on the thing (on top of, in front of, beside, under what), and its colour. Then "parts": one for each, named as in "looks", in that order.
"""


static func prompt(words: String, about: String, narration: String) -> String:
	return ASK % [words, about, narration] + LOOKS_FIRST


static func ask(backend: Node, words: String, about: String, narration: String) -> Dictionary:
	var schema := SceneDrawer.design_schema()
	var reply: Dictionary = await backend.ask_json([{"role": "user", "content": prompt(words, about, narration)}], schema)  # list-check: not content (the chat's keys)
	var design := {}
	var problems := []
	if reply.get("ok", false):
		var parsed = JSON.parse_string(str(reply.get("text", "")))
		problems = SchemaCheck.problems(parsed, schema) if parsed is Dictionary else ["the reply must be a single JSON object"]
		if problems.is_empty():
			design = parsed
	else:
		problems = [str(reply.get("error", "the backend failed"))]
	RunLog.write("design", {"what": words, "ms": int(reply.get("ms", 0)), "ok": not design.is_empty(), "problems": problems.slice(0, 3),
		"parts": design.get("parts", []).size(), "looks": str(design.get("looks", ""))})
	return design
