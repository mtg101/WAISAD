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
	if mode == "off":
		return {"what": "Voice (whisper)", "state": "off (Esc to turn it on)", "level": "off"}
	if game.recorder != null and game.recorder.is_listening():
		return {"what": "Voice (whisper)", "state": "LISTENING %.1f s, loudest %.2f%s" % [game.recorder.seconds(), game.recorder.peak(), "  (very quiet: is the microphone on?)" if game.recorder.peak() < 0.02 and game.recorder.seconds() > 1.0 else ""], "level": "busy"}
	if game._hearing:
		return {"what": "Voice (whisper)", "state": "hearing what was said…", "level": "busy"}
	match str(game.speech_state):
		"ready":
			return {"what": "Voice (whisper)", "state": "ready, %s: hold Alt (or Y) to speak%s" % [backend, last], "level": "good"}
		"starting":
			return {"what": "Voice (whisper)", "state": "starting %s…" % backend, "level": "busy"}
		"resting":
			return {"what": "Voice (whisper)", "state": "let go to make room for a shape: back after it (Alt brings it back now)", "level": "off"}
		"":
			return {"what": "Voice (whisper)", "state": "not started", "level": "off"}
	return {"what": "Voice (whisper)", "state": "not working: %s" % game.speech_state, "level": "warning"}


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
	var state := str(place.get("state", ""))
	var where := "%.0f m travelled" % journey.travelled
	match state:
		"laying_out":
			return {"what": "Journey", "state": "laying out the %s · %s" % [place.get("type", "place"), where], "level": "busy"}
		"building":
			return {"what": "Journey", "state": "building the %s out of sight: %d of %d things · %s" % [place.get("type", "place"), int(place.get("built", 0)), int(place.get("things", 0)), where], "level": "busy"}
		"ready":
			return {"what": "Journey", "state": "the %s is ready, hurrying on to it · %s" % [place.get("type", "place"), where], "level": "busy"}
		"attached":
			return {"what": "Journey", "state": "the %s is hidden ahead: in view in %d m" % [place.get("type", "place"), int(place.get("metres", 0))], "level": "busy"}
		"revealing":
			return {"what": "Journey", "state": "the %s is rising into view" % place.get("type", "place"), "level": "busy"}
	if journey.place_state == "arrived":
		var stroll = journey.on_foot.stroll
		match str(stroll.state):
			"out":
				return {"what": "Journey", "state": "on foot: walking to the %s, %d m to go" % [str(stroll.target).replace("_", " "), int(stroll.left())], "level": "busy"}
			"there":
				return {"what": "Journey", "state": "on foot: at the %s (been to %s)" % [str(stroll.target).replace("_", " "), ", ".join(PackedStringArray(journey.on_foot.been_to))], "level": "good"}
			"back":
				return {"what": "Journey", "state": "on foot: walking back to the carriage, %d m to go" % int(stroll.left()), "level": "busy"}
		return {"what": "Journey", "state": "arrived; looking round from the carriage · %s" % where, "level": "good"}
	return {"what": "Journey", "state": "riding on · %s" % where, "level": "good"}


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
