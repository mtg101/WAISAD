extends RefCounted
# gdlint: disable=max-line-length
## The world, shown (Russell, 23 Dec): what the game holds about the world now, read-only, so a
## playtest can check each fact against what's drawn. First what the storyteller will be told with
## the next narration, word for word (Language.situation, the same words the prompt uses, with what's
## round the traveller as the next reading gets it), so where the game and the storyteller disagree
## shows; then the facts as the game has them: the sky and the clock, the weather, where, the ride,
## the way and the ground, the things here (with how far each has got), what's heard and what's far
## off. From the newest said scene, as the storyteller's told. Read-only: nothing here changes the
## story (golden rule 6). On the dashboard's first tab (F1); beside the full map it was too big to
## play with (Russell, 23 Dec).
##
##   var parts := SceneWorldPanel.sections(game)   # [{"heading", "lines": [{"text", "thing"}]}]
##   label.text = SceneWorldPanel.bbcode(parts)     # for a RichTextLabel
##
## Each line keeps the thing's words it's about ("thing", "" for none), for doing a thing over.

const Language = preload("res://scripts/narration/language.gd")
const SceneSound = preload("res://scripts/scene/scene_sound.gd")

const HEADING := "#f0d890"
const QUIET := "#a8a8a0"
const LINK := "#8fc8ff"


static func sections(game: Node) -> Array:
	var out := []
	if game == null or not game.get("state") is Dictionary:
		return out
	var state: Dictionary = game.state
	var ride: Node = game.get("ride")
	var answer := newest_answer(ride)
	out.append({"heading": "Told to the storyteller next", "lines": [_line(Language.situation(told(game, answer)))]})
	out.append({"heading": "The sky", "lines": _sky(state, answer)})
	out.append({"heading": "The weather", "lines": _weather(ride, answer)})
	out.append({"heading": "Where", "lines": _where(state, ride)})
	out.append({"heading": "Riding", "lines": _riding(ride, game.get("designs"))})
	out.append({"heading": "The way and the ground", "lines": _ground(answer, game.get("designs"))})
	out.append({"heading": "Things here", "lines": _things(answer, game.get("designs"))})
	out.append({"heading": "Heard", "lines": _heard(game)})
	out.append({"heading": "Far off", "lines": _far(answer)})
	return out


## The state as the next reading will have it: what's round the traveller from the newest said
## scene, and the places been to (as scene_game.gd's narrate sets them).
static func told(game: Node, answer: Dictionary) -> Dictionary:
	var st: Dictionary = (game.state as Dictionary).duplicate(true)
	st["around"] = Language.around_of(answer) if not answer.is_empty() else []
	var world = game.get("world")
	if world != null and world.has_method("been") and not world.been().is_empty():
		st["been"] = world.been_told()
	return st


## The newest said scene's answer ({} before any): what the storyteller last said is round them.
static func newest_answer(ride: Node) -> Dictionary:
	if ride == null or not ride.has_method("newest_said"):
		return {}
	var k: int = ride.newest_said()
	return ride.scenes[k]["answer"] if k >= 0 and ride.scenes[k]["answer"] is Dictionary else {}


## As bbcode; with links, each line about a thing ends in a "do over" link whose meta is the thing's
## words (the dashboard's world tab: a click does it over).
static func bbcode(parts: Array, links := false) -> String:
	var out := []
	for part in parts:
		out.append("[b][color=%s]%s[/color][/b]" % [HEADING, part["heading"]])
		if part["lines"].is_empty():
			out.append("[color=%s]  nothing[/color]" % QUIET)
		for line in part["lines"]:
			var thing := str(line["thing"])
			out.append("  " + str(line["text"]).replace("[", "[lb]") + ("  [url=%s][color=%s]do over[/color][/url]" % [thing.replace("]", ""), LINK] if links and thing != "" else ""))
	return "\n".join(PackedStringArray(out))


static func _line(text: String, thing := "") -> Dictionary:
	return {"text": text, "thing": thing}


static func _sky(state: Dictionary, answer: Dictionary) -> Array:
	var lines := []
	if str(state.get("clock", "")) != "":
		lines.append(_line("The clock: %s" % state["clock"]))
	var light: Dictionary = answer.get("light", {}) if answer.get("light", {}) is Dictionary else {}
	if not light.is_empty():
		var going := str(light.get("sun_going", ""))
		lines.append(_line("The sun %d° up%s, as last said" % [int(float(light.get("sun_height_deg", 0))), ", %s" % going if going != "" else ""]))
		lines.append(_line("The sky %s; cloud %d%%, haze %d%%" % [str(light.get("sky_colour", "")), int(float(light.get("cloud", 0)) * 100), int(float(light.get("haze", 0)) * 100)]))
	return lines


static func _weather(ride: Node, answer: Dictionary) -> Array:
	var lines := []
	var weather: Node = ride.get("weather") if ride != null else null
	var words := str(weather.get("words")) if weather != null else str(answer.get("weather", ""))
	if words != "":
		lines.append(_line(words))
	if weather != null:
		for p in weather.get("falling"):
			if p is Dictionary:
				lines.append(_line("Falling: %s" % str(p.get("what", ""))))
	return lines


static func _where(state: Dictionary, ride: Node) -> Array:
	var lines := [_line(str(state.get("where", "on the way")) if str(state.get("where", "")) != "" else "on the way")]
	if str(state.get("heading", "")) != "":
		lines.append(_line("Heading %s" % state["heading"]))
	if ride != null:
		lines.append(_line("%.0f m ridden this play%s" % [float(ride.get("along")), ", stopping" if float(ride.get("stop_at")) < INF else ""]))
	return lines


static func _riding(ride: Node, designs) -> Array:
	var vehicle: Node = ride.get("vehicle") if ride != null else null
	if vehicle == null or str(vehicle.get("words")) == "":
		return []
	var words := str(vehicle.get("words"))
	var span: Vector3 = vehicle.get("span")
	return [_line("%s: %.1f by %.1f by %.1f m, %s" % [words, span.x, span.y, span.z, stage(words, designs)], words)]


static func _ground(answer: Dictionary, designs) -> Array:
	var lines := []
	var stretches: Array = answer.get("stretches", []) if answer.get("stretches", []) is Array else []
	if not stretches.is_empty() and stretches[-1] is Dictionary:
		var way: Dictionary = stretches[-1].get("way", {}) if stretches[-1].get("way", {}) is Dictionary else {}
		if str(way.get("what", "")) != "":
			lines.append(_line("The way: %s, %.0f m wide%s" % [way["what"], float(stretches[-1].get("way_width_m", 0)), ", water" if way.get("water", false) else ""]))
	for g in answer.get("ground", []) if answer.get("ground", []) is Array else []:
		if not g is Dictionary:
			continue
		var surface: Dictionary = g.get("surface", {}) if g.get("surface", {}) is Dictionary else {}
		var scatter := []
		for s in g.get("scatter", []) if g.get("scatter", []) is Array else []:
			if s is Dictionary:
				scatter.append(str(s.get("what", "")))
		lines.append(_line("%s: %s%s" % [str(g.get("where", "")), str(surface.get("what", "")), ", %s" % g["lie"] if str(g.get("lie", "level")) not in ["", "level"] else ""]))
		for s in scatter:
			lines.append(_line("  %s, scattered: %s" % [s, stage(s, designs)], s))
	return lines


static func _things(answer: Dictionary, designs) -> Array:
	var lines := []
	for t in answer.get("things", []) if answer.get("things", []) is Array else []:
		if not t is Dictionary or str(t.get("what", "")) == "":
			continue
		var words := str(t["what"])
		var at: Dictionary = t.get("at", {}) if t.get("at", {}) is Dictionary else {}
		var count := int(float(t.get("count", 1)))
		var size: Array = t.get("size_m", []) if t.get("size_m", []) is Array else []
		var tall := " %.1f m tall," % float(size[2]) if size.size() >= 3 else ""
		var already := " (already there)" if str(t.get("already_there", "")) != "" else ""
		lines.append(_line("%s%s:%s %.0f m %s, %s%s" % [words, " ×%d" % count if count > 1 else "", tall, float(at.get("distance_m", 0)), Language.told_as(t).trim_prefix(str(t.get("what", "")).strip_edges()).strip_edges(), stage(words, designs), already], words))
	return lines


static func _heard(game: Node) -> Array:
	var lines := []
	var sound: Node = null
	for child in game.get_children():
		if child.get("made_sound") != null and child.get("playing") != null:
			sound = child
	if sound == null:
		return lines
	var playing: Dictionary = sound.get("playing")
	var picked: Dictionary = sound.get("picked")
	for layer in playing:
		var tune := str(picked.get(layer, "")) if str(picked.get(layer, "")) != "" else "nothing"
		if str(playing[layer]).begins_with(SceneSound.BACKING):  # music always playing: a backing tune for the moment
			lines.append(_line("%s: a backing tune for the moment, %s" % [layer, tune]))
		elif str(playing[layer]) != "":
			lines.append(_line("%s: \"%s\" as %s" % [layer, playing[layer], tune]))
	var placed: Dictionary = sound.get("placed")
	var made: Dictionary = sound.get("made_sound")
	for thing in placed:
		lines.append(_line("%s, from where it stands: %s" % [thing, str(made.get(thing, ""))], str(thing)))
	return lines


static func _far(answer: Dictionary) -> Array:
	var lines := []
	for f in answer.get("far_off", []) if answer.get("far_off", []) is Array else []:
		if f is Dictionary:
			lines.append(_line("%s: %.0f m high, %.1f km off, bearing %d°, %s" % [str(f.get("what", "")), float(f.get("height_m", 0)), float(f.get("distance_m", 0)) / 1000.0, int(float(f.get("bearing_deg", 0))), str(f.get("colour", ""))]))
	return lines


## How far a thing has got, in plain words: made whole, made from a picture, standing in, designed,
## or a block.
static func stage(words: String, designs) -> String:
	var design: Dictionary = designs.get(words, {}) if designs is Dictionary and designs.get(words, {}) is Dictionary else {}
	var made := str(design.get("made", ""))
	if made != "":
		return "made whole" if made.ends_with("_whole.glb") else "made from a picture"
	if str(design.get("stand_in", "")) != "":
		return "a like thing standing in"
	if design.get("parts", []) is Array and not design.get("parts", []).is_empty():
		return "designed"
	return "a block"
