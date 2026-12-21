extends RefCounted
# gdlint: disable=max-line-length
## What the new game is doing, what's next and when, for playtesting (scene_game.gd's "being made"
## list on screen, and the dashboard's first view): each thing said with where it's got to (a block
## waiting to be shaped, being shaped, shaped, being made from a picture, made, being made whole, made
## whole: the ride listed while it's waiting to be, though said long ago) and a countdown,
## from how long each step has taken so far this play (a guess till one's been done).
##
##   progress.took("design", 11.2)          # each step's time, as it finishes
##   progress.rows(game)                    # [{"what", "stage", "when"}]: being made, waiting soonest first, finished lately

## How long each step's guessed to take before it's been done once this play (seconds).
const GUESS := {"read": 12.0, "design": 12.0, "make": 90.0, "tile": 10.0}  # list-check: not content (the game's steps)
## How long a finished thing stays listed after it's done (the game's clock, seconds): then it goes,
## so what's waiting is never hidden behind what's made.
const DONE_SHOWN := 60.0

## {step: [seconds, ...]}: each step's times this play.
var times := {}
## {what: the game's clock when it was first seen finished}, for DONE_SHOWN.
var _done_at := {}


func took(step: String, seconds: float) -> void:
	if not times.has(step):
		times[step] = []
	times[step].append(seconds)
	times[step] = times[step].slice(-10)


## How long a step usually takes (the last ten this play, else the guess).
func usual(step: String) -> float:
	var seen: Array = times.get(step, [])
	if seen.is_empty():
		return GUESS.get(step, 10.0)
	return seen.reduce(func(a, b): return a + b, 0.0) / seen.size()


## What it's doing now, a line each with its countdown (shaping and making from a picture can run
## side by side).
func doing(game: Node) -> Array:
	var clock: float = game._clock
	var out := []
	if game.reading:
		out.append("Reading what you said: %s" % _countdown(clock - game._reading_since, usual("read")))
	if game.shaping != "":
		out.append("Shaping %s: %s" % [game.shaping, _countdown(clock - game.shaping_since, usual("design"))])
	if game.making != "":
		out.append("Making %s from a picture: %s" % [game.making, _countdown(clock - game.making_since, usual("make"))])
	var whole: Node = game.get("whole")
	if whole != null and whole.making != "":
		out.append("Making %s whole from every side: %s" % [whole.making, _countdown(Time.get_ticks_msec() / 1000.0 - whole.since, whole.usual())])
	var tiles: Node = game.get_node_or_null("Tiles")
	if tiles != null and tiles.painting != "":
		out.append("Painting the ground, %s: %s" % [tiles.painting, _countdown(clock - tiles.painting_since, usual("tile"))])
	if out.is_empty():
		out.append("Riding on: nothing being made. Say what happens next.")
	return out


## Each thing said and each ground, {"what", "stage", "when"}: what's being made, then everything
## waiting, soonest first (the ride first of all), then what's finished in the last DONE_SHOWN.
func rows(game: Node) -> Array:
	var clock: float = game._clock
	var left := {"design": 0.0, "make": 0.0}
	if game.shaping != "":
		left["design"] = maxf(0.0, usual("design") - (clock - game.shaping_since))
	if game.making != "":
		left["make"] = maxf(0.0, usual("make") - (clock - game.making_since))
	var said: Array = game.wanted_order.duplicate()
	said.reverse()
	var whole: Node = game.get("whole")
	if whole != null and whole.making != "" and not said.has(whole.making):
		said.append(whole.making)
	var all := []
	for words in said:
		var row := _row(game, str(words), left)
		if whole != null and str(words) == game.ride.vehicle.words and whole.wanted.has(str(words)):
			row["in_s"] = -1.0  # the ride's made whole first
		all.append(row)
	var tiles: Node = game.get_node_or_null("Tiles")
	if tiles != null:
		var grounds: Array = tiles.order.duplicate()
		grounds.reverse()
		for words in grounds:
			all.append(_ground_row(game, tiles, str(words)))
	return _in_order(all, clock)


## Being made, then waiting (soonest first), then finished lately; finished long ago left out.
func _in_order(all: Array, clock: float) -> Array:
	var being_made := []
	var waiting := []
	var done := []
	for row in all:
		var key := str(row["what"])
		if str(row["stage"]).begins_with("being"):
			being_made.append(row)
		elif row["when"] == "" and not str(row["stage"]).contains("waiting"):
			if not _done_at.has(key):
				_done_at[key] = clock
			if clock - float(_done_at[key]) <= DONE_SHOWN:
				done.append(row)
			continue
		else:
			waiting.append(row)
		_done_at.erase(key)  # not finished (or finished again later): its minute starts when it is
	waiting.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.get("in_s", INF)) < float(y.get("in_s", INF)))
	return being_made + waiting + done


## A ground's tile: painted ("made"), being painted, or waiting its turn (each before the next thing).
func _ground_row(game: Node, tiles: Node, words: String) -> Dictionary:
	var what := "the ground: %s" % words
	if game.maker.tiles.has(words):
		return {"what": what, "stage": "made", "when": ""}
	if tiles.painting == words:
		return {"what": what, "stage": "being painted", "when": "about %d s" % ceili(maxf(0.0, usual("tile") - (game._clock - tiles.painting_since)))}
	var waiting: int = tiles.to_paint.find(words)
	if waiting >= 0 and game.can_make():
		return {"what": what, "stage": "%s to be painted" % _nth(waiting), "when": "in about %d s" % ceili((waiting + 1) * usual("tile")), "in_s": waiting * usual("tile")}
	return {"what": what, "stage": "a colour", "when": ""}


func _row(game: Node, words: String, left: Dictionary) -> Dictionary:
	var design: Dictionary = game.designs.get(words, {})
	var to_design: Array = game._to_design
	var to_make: Array = game._to_make
	if design.has("made"):
		return _whole_row(game.get("whole"), words)
	if game.making == words:
		return {"what": words, "stage": "being made from a picture", "when": "about %d s" % ceili(left["make"])}
	if game.shaping == words:
		return {"what": words, "stage": "being shaped", "when": "about %d s" % ceili(left["design"])}
	var designing := to_design.find(words)
	if designing >= 0:
		var wait: float = left["design"] + designing * usual("design")
		return {"what": words, "stage": "a block: %s to be shaped" % _nth(designing), "when": "in about %d s" % ceili(wait + usual("design")), "in_s": wait}
	var making := to_make.find(words)
	var shaped := design.has("parts")
	if making >= 0 and game.can_make():
		var wait: float = left["make"] + making * usual("make")
		return {"what": words, "stage": ("shaped; " if shaped else "a block; ") + "%s to be made from a picture" % _nth(making), "when": "in about %d s" % ceili(wait + usual("make")), "in_s": wait}
	return {"what": words, "stage": "shaped" if shaped else "a block", "when": ""}


## A made thing: made whole from every side, being made whole, waiting to be, or made (TripoSR's only).
func _whole_row(whole: Node, words: String) -> Dictionary:
	if whole == null or whole.whole.has(words):
		return {"what": words, "stage": "made" if whole == null else "made whole", "when": ""}
	var now := Time.get_ticks_msec() / 1000.0
	if whole.making == words:
		return {"what": words, "stage": "being made whole", "when": "about %d s" % ceili(maxf(0.0, whole.usual() - (now - whole.since)))}
	var waiting: int = whole.wanted.find(words)
	if waiting < 0:
		return {"what": words, "stage": "made", "when": ""}
	return {"what": words, "stage": "made; waiting to be made whole", "when": "", "in_s": (waiting + 1) * whole.usual()}


static func _nth(i: int) -> String:
	return "next" if i == 0 else "%d in line" % (i + 1)


## "8 s (usually 12)", or "20 s (longer than the usual 12)".
## Compared as shown, in whole seconds: never "0 s (longer than the usual 0 s)" when steps take no time.
static func _countdown(spent: float, usually: float) -> String:
	if int(spent) <= roundi(usually):
		return "%d s, about %d s left" % [int(spent), maxi(0, ceili(usually - spent))]
	return "%d s (longer than the usual %d s)" % [int(spent), roundi(usually)]


## The whole list as BBCode, for the screen and the dashboard: what it's doing, what the storyteller
## made of the last narration, and each thing.
func text(game: Node) -> String:
	var lines := doing(game).map(func(line): return "[b]%s[/b]" % line)
	var reading: String = game.last_reading
	if reading != "":
		lines.append("[i]Read as: %s[/i]" % reading)
	var waiting: int = game._waiting.size()
	if waiting > 0:
		lines.append("%d more said, waiting to be read" % waiting)
	for row in rows(game):
		var mark := "✔" if row["stage"] in ["made", "made whole"] else ("◆" if row["stage"].begins_with("being") else "○")
		lines.append("%s  %s: %s%s" % [mark, row["what"], row["stage"], ("  —  " + row["when"]) if row["when"] != "" else ""])
	var dash: Node = game.get("dash")
	if dash != null and dash.get("frames") != null:
		lines.append("[i]Drawing: %s[/i]" % dash.frames.text())
	return "\n".join(PackedStringArray(lines))
