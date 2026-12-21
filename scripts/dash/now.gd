extends RefCounted
# gdlint: disable=max-line-length
## What everything in the game is doing right now, for the dashboard's "Now" panel: whisper (off,
## starting, ready, listening for so long and how loud, hearing), the storyteller (idle, or which
## stage and for how long, and how many are waiting), the embedder, the shape-maker (idle, shaping
## what, resting, out of order, how long until the quiet's long enough), the journey (riding,
## building a place, how far to it), the graphics card, and the speed. Read from the game's state
## four times a second (game.gd), so it's live, not from the log.
##
##   var rows := Now.rows(game, session)   # [{"what", "state", "level"}], level: "good", "busy", "warning", "off"

const DashStyle = preload("res://scripts/dash/dash_style.gd")


static func rows(game: Node, session: RefCounted) -> Array:
	if game.has_method("now_rows"):
		return game.now_rows(session)  # the new game says its own
	return [_voice(game, session), _storyteller(game), _suggestions(game), _embedder(game, session), _shapes(game), _journey(game), _card(session), _speed()]


static func _suggestions(game: Node) -> Dictionary:
	var bar: Node = game.get("suggest_bar")
	if bar == null:
		return {"what": "Suggestions", "state": "-", "level": "off"}
	match str(bar.doing):
		"thinking":
			return {"what": "Suggestions", "state": "the storyteller's thinking of what could happen next…", "level": "busy"}
		"ready":
			return {"what": "Suggestions", "state": "%d ready (took %s): 1-4 or the d-pad" % [bar.options.size(), DashStyle.ms(bar.took_ms)], "level": "good"}
		"":
			return {"what": "Suggestions", "state": "none yet: after the storyteller's ready", "level": "off"}
	return {"what": "Suggestions", "state": str(bar.doing), "level": "warning"}


static func _voice(game: Node, session: RefCounted) -> Dictionary:
	var mode := str(game.voice()) if game.settings != null else "off"
	var backend: String = game.speech.describe() if game.speech != null else "?"
	var last := ""
	if not session.last_heard.is_empty():
		last = "  · last heard \"%s\" in %s" % [_short(session.last_heard["text"], 40), DashStyle.ms(session.last_heard["ms"])]
	var state := "not working: %s" % game.speech_state
	var level := "warning"
	if mode == "off":
		state = "off (Esc to turn it on)"
		level = "off"
	elif game.recorder != null and game.recorder.is_listening():
		state = "LISTENING %.1f s, loudest %.2f%s" % [game.recorder.seconds(), game.recorder.peak(), "  (very quiet: is the microphone on?)" if game.recorder.peak() < 0.02 and game.recorder.seconds() > 1.0 else ""]
		level = "busy"
	elif game._hearing:
		state = "hearing what was said…"
		level = "busy"
	else:
		match str(game.speech_state):
			"ready":
				state = "ready, %s: hold Alt (or Y) to speak%s" % [backend, last]
				level = "good"
			"starting":
				state = "starting %s…" % backend
				level = "busy"
			"resting":
				state = "let go to make room for a shape: back after it (Alt brings it back now)"
				level = "off"
			"":
				state = "not started"
				level = "off"
	return {"what": "Voice (whisper)", "state": state, "level": level}


## The new game's ears (voice_input.gd): off, listening, ready, or what's wrong.
static func _ear(voice: Node) -> Dictionary:
	var state := "off"
	var level := "off"
	if voice.recorder != null and voice.recorder.is_listening():
		state = "LISTENING %.1f s" % voice.recorder.seconds()
		level = "busy"
	elif voice.state == "ready":
		state = "ready (%s): hold Alt or Y" % voice.speech.describe()
		level = "good"
	elif voice.state != "off":
		state = voice.state
		level = "warning" if voice.state not in ["starting", ""] else "busy"
	return {"what": "Voice (whisper)", "state": state, "level": level}


## Things made from pictures (scene_maker.gd), and made again whole from every side (scene_whole.gd).
static func _made(maker: Node, whole: Node, to_make: int) -> Array:
	if maker == null or maker.broken != "":
		return [{"what": "Made from pictures", "state": "off: %s" % maker.broken if maker != null else "off", "level": "off"}]
	var shaping: bool = maker.busy and (whole == null or whole.making == "")
	var made_rows := [{"what": "Made from pictures", "state": "making %s (%d more)" % [maker.making, to_make] if shaping else "%d to make" % to_make, "level": "busy" if shaping else "good"}]
	if whole != null:
		var state := "off: %s" % whole.broken if whole.broken != "" else ("making %s whole (%d more)" % [whole.making, whole.wanted.size()] if whole.making != "" else "%d made whole, %d waiting" % [whole.whole.size(), whole.wanted.size()])
		made_rows.append({"what": "Whole from every side", "state": state, "level": "off" if whole.broken != "" else ("busy" if whole.making != "" else "good")})
	return made_rows


static func _storyteller(game: Node) -> Dictionary:
	var waiting := "  · %d waiting their turn" % game._queue.size() if not game._queue.is_empty() else ""
	var held := "  · %d held for after this place" % game._held.size() if not game._held.is_empty() else ""
	var model: String = game.backend.describe() if game.backend != null else "?"
	if game.busy and str(game._stage) != "":
		var doing: String = game.STAGES.get(game._stage, game._stage)
		return {"what": "Storyteller", "state": "%s%s… %s%s%s" % [doing, " (%s)" % game._stage_detail if str(game._stage_detail) != "" else "", DashStyle.ms((game._clock - game._stage_since) * 1000.0), waiting, held], "level": "busy"}
	if game.busy:
		return {"what": "Storyteller", "state": "getting ready (room on the card first)…%s" % waiting, "level": "busy"}
	return {"what": "Storyteller", "state": "idle, %s%s%s" % [model, waiting, held], "level": "good"}


static func _embedder(game: Node, session: RefCounted) -> Dictionary:
	var model: String = str(game.backend.get("embed_model")) if game.backend != null and game.backend.get("embed_model") != null else "the fake one"
	var looked := 0
	for n in session.narrations:
		looked += n["meanings"].size()
	return {"what": "Embedder", "state": "%s: %d words looked up by meaning this session" % [model, looked], "level": "good"}


static func _shapes(game: Node) -> Dictionary:
	var shop: Node = game.workshop
	if shop == null:
		return {"what": "Shape-maker", "state": "not started", "level": "off"}
	var queued := ", ".join(PackedStringArray(shop.queue.slice(0, 4)))
	if shop.out_of_order != "":
		return {"what": "Shape-maker", "state": "out of order this session: %s" % shop.out_of_order, "level": "warning"}
	if shop.working:
		return {"what": "Shape-maker", "state": "SHAPING %s%s" % [shop.queue[0] if not shop.queue.is_empty() else "?", "  · then " + ", ".join(PackedStringArray(shop.queue.slice(1, 4))) if shop.queue.size() > 1 else ""], "level": "busy"}
	if shop.queue.is_empty():
		return {"what": "Shape-maker", "state": "idle, nothing queued", "level": "good"}
	var resting := int(shop.get("_rest_until")) - Time.get_ticks_msec()
	if resting > 0:
		return {"what": "Shape-maker", "state": "no room on the card: trying again in %s · queued: %s" % [DashStyle.ms(resting), queued], "level": "warning"}
	var quiet: float = game.QUIET_SECONDS - (game._clock - game._quiet_since)
	return {"what": "Shape-maker", "state": "queued: %s · starts after %s more quiet (or Shape now)" % [queued, DashStyle.ms(maxf(0.0, quiet) * 1000.0)], "level": "good"}


static func _journey(game: Node) -> Dictionary:
	var journey: Node = game.journey
	if journey == null:
		return {"what": "Journey", "state": "-", "level": "off"}
	var place := journey.arrival_progress() as Dictionary
	var where := "%.0f m travelled" % journey.travelled
	var kind := str(place.get("type", "place"))
	var state := "riding on · %s" % where
	var level := "busy"
	match str(place.get("state", "")):
		"laying_out":
			state = "laying out the %s · %s" % [kind, where]
		"building":
			state = "building the %s out of sight: %d of %d things · %s" % [kind, int(place.get("built", 0)), int(place.get("things", 0)), where]
		"ready":
			state = "the %s is ready, hurrying on to it · %s" % [kind, where]
		"attached":
			state = "the %s is hidden ahead: in view in %d m" % [kind, int(place.get("metres", 0))]
		"revealing":
			state = "the %s is rising into view" % kind
		_:
			level = "good"
			if journey.place_state == "arrived":
				state = _on_foot(journey, where)
				level = "busy" if str(journey.on_foot.stroll.state) in ["out", "back"] else "good"
	return {"what": "Journey", "state": state, "level": level}


## Where the traveller's got to once arrived: walking about on foot, or looking round from the carriage.
static func _on_foot(journey: Node, where: String) -> String:
	var stroll = journey.on_foot.stroll
	var state := "arrived; looking round from the carriage · %s" % where
	match str(stroll.state):
		"out":
			state = "on foot: walking to the %s, %d m to go" % [str(stroll.target).replace("_", " "), int(stroll.left())]
		"there":
			state = "on foot: at the %s (been to %s)" % [str(stroll.target).replace("_", " "), ", ".join(PackedStringArray(journey.on_foot.been_to))]
		"back":
			state = "on foot: walking back to the carriage, %d m to go" % int(stroll.left())
	return state


static func _card(session: RefCounted) -> Dictionary:
	if session.card.is_empty():
		return {"what": "Graphics card", "state": "not read (the fake AI, or not yet)", "level": "off"}
	var last: Dictionary = session.card[-1]
	var over := int(last["used_mb"]) > 11264  # the dashboard's 11 GB mark, near spilling
	var parts: Dictionary = last.get("parts", {})
	var split := " (models %.1f, whisper %.1f, drawing %.1f)" % [parts.get("models", 0) / 1024.0, parts.get("whisper", 0) / 1024.0, parts.get("drawing", 0) / 1024.0] if not parts.is_empty() else ""
	return {"what": "Graphics card", "state": "%.1f of %.0f GB used · the game's %.1f GB%s · everything else %.1f GB%s" % [last["used_mb"] / 1024.0, last["total_mb"] / 1024.0, last["ours_mb"] / 1024.0, split,
			(int(last["used_mb"]) - int(last["ours_mb"])) / 1024.0, "  · over 11 GB, near spilling" if over else ""], "level": "warning" if over else "good",
		"fill": float(last["used_mb"]) / float(last["total_mb"]), "ours": float(last["ours_mb"]) / float(last["total_mb"])}


static func _speed() -> Dictionary:
	return {"what": "Speed", "state": "%d×%s" % [int(Engine.time_scale), "" if Engine.time_scale == 1.0 else " (the buttons below set it)"], "level": "good" if Engine.time_scale == 1.0 else "busy"}


static func _short(text: String, most: int) -> String:
	return text if text.length() <= most else text.left(most - 1) + "…"
