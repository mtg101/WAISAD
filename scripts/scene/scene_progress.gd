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
## The steps a thing goes through, by how its stage begins: how many it's reached, and a word or two
## for it. And their colours: a block, shaped, made from a picture, made whole.
const STEPS := [["being made whole", 3, "making whole…"], ["made whole", 4, "whole"], ["being made from a picture", 2, "making from a picture…"],  # list-check: not content (the game's own steps)
	["being shaped", 1, "shaping…"], ["being painted", 1, "painting…"], ["made", 3, "made"], ["shaped", 2, "shaped"], ["a block", 1, "block"], ["a colour", 1, "a colour"]]  # list-check: not content (the game's own steps)
const STEP_COLOURS := [Color("9a9a9a"), Color("6fa8dc"), Color("93c47d"), Color("f1c232")]
const HEADING := Color("e8dcc0")
const WORDS := Color("dddddd")
const DIM := Color("a0a0a0")
const FAINT := Color("777777")

## {step: [seconds, ...]}: each step's times this play.
var times := {}
## {what: the game's clock when it was first seen finished}, for DONE_SHOWN.
var _done_at := {}
## What's waiting to be made whole, in the order it will be (SceneWhole.in_order), as last listed.
var _whole_queue: Array = []
## When each queue can start, from now (s), as last listed: making from pictures waits for the shaping
## (and a thing being made whole), the pile passed on the road for that, and making whole for all of it
## (the ride apart): as scene_game's _process starts them.
var _from := {"make": 0.0, "later": 0.0, "whole": 0.0, "whole_left": 0.0}  # list-check: not content (the queues the game starts in turn)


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
	_whole_queue = whole.in_order() if whole != null else []
	var from_whole: Array = ([whole.making] if whole != null and whole.making != "" else []) + _whole_queue
	for words in from_whole:  # all of it (made in an earlier play, perhaps: a hundred or more), by where each is in making whole
		if not said.has(words):
			said.append(words)
	_starts(game, whole, left)
	var all := []
	for words in said:
		var now_made: bool = str(words) in [str(game.shaping), str(game.making)] or game._to_design.has(words)  # being or to be shaped or made comes first
		all.append(_whole_row(whole, str(words)) if from_whole.has(words) and not now_made else _row(game, str(words), left))
	var tiles: Node = game.get_node_or_null("Tiles")
	if tiles != null:
		var grounds: Array = tiles.order.duplicate()
		grounds.reverse()
		for words in grounds:
			all.append(_ground_row(game, tiles, str(words)))
	var expected := _expected(game)
	for row in all:  # where it came from: said this play, added by the expected question, or kept from an earlier play
		var words := str(row["what"])
		row["from"] = "" if words.begins_with("the ground: ") or (game.wanted_order.has(words) and not expected.has(words)) else ("expected" if expected.has(words) else "earlier play")
	return _in_order(all, clock)


## The words of every thing the expected question added to the scenes kept.
static func _expected(game: Node) -> Dictionary:
	var out := {}
	var ride: Node = game.get("ride")
	for scene in ride.scenes if ride != null else []:
		var added: Variant = scene["answer"].get("expected", {})
		for words in added.get("things", []) if added is Dictionary else []:
			out[str(words)] = true
	return out


## Being made, then waiting (soonest first: every row in a queue has its in_s), then finished lately
## (in no queue: made, or as far as it goes); finished long ago left out.
func _in_order(all: Array, clock: float) -> Array:
	var being_made := []
	var waiting := []
	var done := []
	for row in all:
		var key := str(row["what"])
		if str(row["stage"]).begins_with("being"):
			row["group"] = "now"
			being_made.append(row)
		elif not row.has("in_s"):  # in no queue: made, or as far as it goes
			if not _done_at.has(key):
				_done_at[key] = clock
			if clock - float(_done_at[key]) <= DONE_SHOWN:
				row["group"] = "done"
				done.append(row)
			continue
		else:
			row["group"] = "waiting"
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
		return {"what": what, "stage": "%s to be painted" % _nth(waiting), "when": "", "in_s": waiting * usual("tile")}.merged(_queue("Ground to be painted", waiting, usual("tile"), not times.has("tile")))
	return {"what": what, "stage": "a colour", "when": ""}


func _row(game: Node, words: String, left: Dictionary) -> Dictionary:
	var design: Dictionary = game.designs.get(words, {})
	var to_design: Array = game._to_design
	if game.making == words:  # being made comes first: one made in an earlier play is shaped again too
		return {"what": words, "stage": "being made from a picture", "when": "about %d s" % ceili(left["make"])}
	if game.shaping == words:
		return {"what": words, "stage": "being shaped", "when": "about %d s" % ceili(left["design"])}
	var designing := to_design.find(words)
	if designing >= 0:  # a thing made in an earlier play is shaped again too: its parts aren't kept
		var wait: float = left["design"] + designing * usual("design")
		var so_far := "made; shaped again" if design.has("made") else "a block"
		return {"what": words, "stage": "%s: %s to be shaped" % [so_far, _nth(designing)], "when": "", "in_s": wait}.merged(_queue("To be shaped", designing, usual("design"), not times.has("design")))
	if design.has("made"):
		return _whole_row(game.get("whole"), words)
	return _to_make_row(game, words, design.has("parts"), left)


## When each queue starts, each waiting for the ones before it (_from).
func _starts(game: Node, whole: Node, left: Dictionary) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_from["whole_left"] = maxf(0.0, whole.usual() - (now - whole.since)) if whole != null and whole.making != "" else 0.0
	_from["make"] = maxf(left["design"] + game._to_design.size() * usual("design"), _from["whole_left"])
	_from["later"] = _from["make"] + left["make"] + game._to_make.size() * usual("make")
	_from["whole"] = _from["later"] + game._made_later.size() * usual("make")


## A thing shaped (or still a block) and waiting to be made from a picture: in the line, or kept to make
## when nothing's ahead (passed on the road); else as far as it goes.
func _to_make_row(game: Node, words: String, shaped: bool, left: Dictionary) -> Dictionary:
	var so_far := "shaped" if shaped else "a block"
	var making: int = game._to_make.find(words)
	if making >= 0 and game.can_make():
		var wait: float = _from["make"] + left["make"] + making * usual("make")
		return {"what": words, "stage": "%s; %s to be made from a picture" % [so_far, _nth(making)], "when": "", "in_s": wait}.merged(_queue("To be made from a picture", making, usual("make"), not times.has("make")))
	var later: int = game._made_later.size() - 1 - game._made_later.find(words)  # made newest first
	if game._made_later.has(words) and game.can_make():
		var wait: float = _from["later"] + later * usual("make")
		return {"what": words, "stage": "%s; %s to be made from a picture" % [so_far, _nth(later)], "when": "", "in_s": wait}.merged(_queue("Passed on the road: made from a picture when nothing's ahead", later, usual("make"), not times.has("make")))
	return {"what": words, "stage": so_far, "when": ""}


## A made thing: made whole from every side, being made whole, waiting to be, or made (TripoSR's only).
func _whole_row(whole: Node, words: String) -> Dictionary:
	if whole == null or whole.whole.has(words):
		return {"what": words, "stage": "made" if whole == null else "made whole", "when": ""}
	var now := Time.get_ticks_msec() / 1000.0
	if whole.making == words:
		return {"what": words, "stage": "being made whole", "when": "about %d s" % ceili(maxf(0.0, whole.usual() - (now - whole.since)))}
	var waiting: int = _whole_queue.find(words)
	if waiting < 0:
		return {"what": words, "stage": "made", "when": ""}
	var ride: Node = whole.get("ride")
	var first: bool = waiting == 0 and ride != null and words == ride.vehicle.words  # the ride goes in at once
	var wait: float = _from["whole_left"] if first else _from["whole"] + waiting * whole.usual()
	return {"what": words, "stage": "made; %s to be made whole" % _nth(waiting), "when": "", "in_s": wait}.merged(_queue("To be made whole", waiting, whole.usual(), whole.took.is_empty()))


## A waiting row's queue: its name, its place in it (0 next), how long each in it takes and whether
## that's still a guess (none done this play): the table's heading says the time once, not on every row.
static func _queue(called: String, place: int, each: float, guessed: bool) -> Dictionary:
	return {"queue": called, "place": place, "each": each, "guessed": guessed}


static func _nth(i: int) -> String:
	return "next" if i == 0 else "%d in line" % (i + 1)


## "8 s (usually 12)", or "20 s (longer than the usual 12)".
## Compared as shown, in whole seconds: never "0 s (longer than the usual 0 s)" when steps take no time.
static func _countdown(spent: float, usually: float) -> String:
	if int(spent) <= roundi(usually):
		return "%d s, about %d s left" % [int(spent), maxi(0, ceili(usually - spent))]
	return "%d s (longer than the usual %d s)" % [int(spent), roundi(usually)]


## The whole list as BBCode, for the dashboard: what it's doing, what the storyteller made of the
## last narration, a line of how many are where, then a table for each part: making now, each queue
## in the order it'll be done (its heading saying how long each takes), and done in the last minute.
## Each thing: its place, its words, how far along it is (block, shaped, made from a picture, whole:
## a square each, coloured by the step), where it's got to, its countdown, and where it came from.
func text(game: Node) -> String:
	var lines := doing(game).map(func(line): return "[b]%s[/b]" % line)
	var reading: String = game.last_reading
	if reading != "":
		lines.append("[i]Read as: %s[/i]" % reading)
	var waiting: int = game._waiting.size()
	if waiting > 0:
		lines.append("%d more said, waiting to be read" % waiting)
	var all := rows(game)
	lines.append(summary(all))
	var section := ""
	var table := []
	for row in all:
		var called := _section(row)
		if called != section:
			_close(lines, table)
			section = called
			lines.append("\n[b][color=#%s]%s[/color][/b]%s" % [HEADING.to_html(false), called.to_upper(), _heading_note(all, row)])
		table.append(_cells(row))
	_close(lines, table)
	var dash: Node = game.get("dash")
	if dash != null and dash.get("frames") != null:
		lines.append("\n[i]Drawing: %s[/i]" % dash.frames.text())
	return "\n".join(PackedStringArray(lines))


## "2 making · 3 to shape · 96 to make whole": how many in each part.
static func summary(all: Array) -> String:
	var counts := {}
	var order := []
	for row in all:
		var part := _section(row)
		if not counts.has(part):
			order.append(part)
		counts[part] = int(counts.get(part, 0)) + 1
	return "[color=#%s]%s[/color]" % [DIM.to_html(false), "  ·  ".join(PackedStringArray(order.map(func(part: String) -> String: return "%d %s" % [counts[part], part.to_lower()])))]


static func _section(row: Dictionary) -> String:
	match str(row.get("group", "")):
		"now":
			return "Making now"
		"done":
			return "Done in the last minute"
	return str(row.get("queue", "Waiting"))


## A queue's heading's note: how long each takes (a guess till one's done this play).
static func _heading_note(all: Array, row: Dictionary) -> String:
	if not row.has("each"):
		return ""
	var many := all.filter(func(r: Dictionary) -> bool: return str(r.get("queue", "")) == str(row["queue"]) and r.get("group", "") == "waiting").size()
	return "[color=#%s]   %d  ·  about %d s each%s[/color]" % [DIM.to_html(false), many, ceili(float(row["each"])), " (a guess till one's done)" if row["guessed"] else ""]


static func _close(lines: Array, table: Array) -> void:
	if table.is_empty():
		return
	lines.append("[table=6]%s[/table]" % "".join(PackedStringArray(table)))
	table.clear()


## One thing's cells: place, words, progress, where it's got to, countdown, where it came from.
static func _cells(row: Dictionary) -> String:
	var group := str(row.get("group", ""))
	var ground := str(row["what"]).begins_with("the ground: ")
	var reached := (2 if row["stage"] == "made" else 1) if ground else _reached(str(row["stage"]))
	var working := group == "now"
	var place := "◆" if working else ("✔" if group == "done" else str(int(row.get("place", 0)) + 1))
	var shade: Color = (Color.WHITE if working else (FAINT if group == "done" else WORDS))
	var cells := [place, "[color=#%s]%s[/color]" % [shade.to_html(false), row["what"]], _bar(ground, reached, working),
		"[color=#%s]%s[/color]" % [STEP_COLOURS[clampi(reached - 1 + (1 if working else 0), 0, 3)].to_html(false), _short(str(row["stage"]))],
		str(row.get("when", "")), "[color=#%s]%s[/color]" % [FAINT.to_html(false), row.get("from", "")]]
	return "".join(PackedStringArray(cells.map(func(c: String) -> String: return "[cell padding=4,1,18,1]%s[/cell]" % c)))


## How many steps a thing's reached: 1 a block, 2 shaped, 3 made from a picture, 4 made whole (a
## ground: 1 a colour, 2 painted).
static func _reached(stage: String) -> int:
	for step in STEPS:
		if stage.begins_with(step[0]):
			return step[1]
	return 1


## Its steps as squares in their colours (■ reached, ◆ the one being worked on, □ still to come).
static func _bar(ground: bool, reached: int, working: bool) -> String:
	var out := ""
	for i in (2 if ground else 4):
		var colour: Color = STEP_COLOURS[i] if not ground else STEP_COLOURS[i * 2]  # a ground: a colour, then painted
		var mark := "■" if i < reached else ("◆" if working and i == reached else "□")
		out += "[color=#%s]%s[/color]" % [(colour if i < reached or (working and i == reached) else FAINT).to_html(false), mark]
	return out


## Where it's got to, in a word or two.
static func _short(stage: String) -> String:
	for step in STEPS:
		if stage.begins_with(step[0]):
			return step[2]
	return stage
