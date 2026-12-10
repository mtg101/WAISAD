extends Node
# gdlint: disable=max-line-length
## The game playing itself, for long tests (tools/autoplay.py): the storyteller plays the traveller
## (traveller.gd), told a different way of telling it each turn (Traveller.way_for), and each thing
## it says is narrated as if the player had typed it. The next is
## asked for once the last has played out (the journey ridden, the place arrived at, the walk
## done); one that takes longer than STUCK_SECONDS is logged as stuck, with where it got to, and
## the next goes anyway. After the turns it quits. The run log has it all (`autoplay_*` events);
## tools/autoplay.py turns it into a report.
##
## After  --  on the game's command line:
##   --autoplay=<turns>     play itself for that many narrations
##   --quest=<text>         the traveller's quest (else it makes one up)
##   --speed=<times>        everything that many times faster (the model isn't)
##   --seed=<n>             the model's seed for the run (else the game's own, 1): with seed 1 the
##                          quest it made up was the same every run, all night

const Traveller = preload("res://scripts/narration/traveller.gd")
const SuggestBar = preload("res://scripts/game/suggest_bar.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## How long a narration may take to play out before it's called stuck (in game seconds).
const STUCK_SECONDS := 240.0
## How long after one's played out before the next is asked for (game seconds): a look round.
const PAUSE_SECONDS := 4.0

## The game: its parent.
var game: Node
var turns := 0
var quest := ""
var model_seed := 0
var turn := 0
## Quit the game when done (tests keep it).
var quit_when_done := true
var finished := false
var _asking := false
var _sent_clock := 0.0
var _ready_since := -1.0
var _said := ""
## What was said arriving at each place so far, for looking back and going back.
var _arrivals: Array = []


## Whether the game was asked to play itself.
static func wanted() -> bool:
	return Array(OS.get_cmdline_user_args()).any(func(a): return str(a).begins_with("--autoplay="))


func _ready() -> void:
	game = get_parent()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--autoplay="):
			turns = int(arg.trim_prefix("--autoplay="))
		elif arg.begins_with("--quest="):
			quest = arg.trim_prefix("--quest=")
		elif arg.begins_with("--speed="):
			Engine.time_scale = maxf(1.0, float(arg.trim_prefix("--speed=")))
		elif arg.begins_with("--seed="):
			model_seed = int(arg.trim_prefix("--seed="))
	RunLog.write("autoplay_start", {"turns": turns, "quest": quest, "speed": Engine.time_scale, "seed": model_seed})


func _process(_delta: float) -> void:
	if game == null or _asking or game.service == null or not game._entry.editable:
		return
	var clock: float = game._clock
	var last: Dictionary = game.story[-1] if not game.story.is_empty() else {}
	if turn > 0 and not _played_out(last):
		_ready_since = -1.0
		if clock - _sent_clock > STUCK_SECONDS:
			RunLog.write("autoplay_stuck", {"turn": turn, "said": _said, "kind": str(last.get("kind", "")), "where": game._where(last) if not last.is_empty() else "", "seconds": int(clock - _sent_clock)})
			_sent_clock = clock
			_next()
		return
	if _ready_since < 0.0:
		_ready_since = clock
		if turn > 0:
			RunLog.write("autoplay_played", {"turn": turn, "said": _said, "kind": str(last.get("kind", "")), "made": str(last.get("made", "")), "seconds": snappedf(clock - _sent_clock, 0.1)})
			if str(last.get("kind", "")) in ["arrive", "back"]:
				_arrivals.append(_said)
	if clock - _ready_since >= PAUSE_SECONDS:
		if turn >= turns:
			RunLog.write("autoplay_done", {"turns": turn, "quest": quest})
			finished = true
			set_process(false)
			if quit_when_done:
				get_tree().quit()
			return
		_next()


## Whether the last narration has played out: understood or not, and the way ridden, the place
## arrived at or the walk done; nothing waiting or held.
func _played_out(last: Dictionary) -> bool:
	if game.busy or not game._queue.is_empty() or not game._held.is_empty() or last.is_empty():
		return false
	return bool(last.get("done", false)) or str(last.get("kind", "")) in ["failed", "refused"]


func _next() -> void:
	_asking = true
	_ready_since = -1.0
	turn += 1
	var context := SuggestBar.context_of(game)
	context["recent"] = game.story.slice(-5).map(func(e): return str(e["said"]))
	# Turns since the traveller last set off or arrived (spent visiting things at the place).
	var lingering := 0
	for i in range(game.story.size() - 1, -1, -1):
		if str(game.story[i]["kind"]) != "visit":
			break
		lingering += 1
	context["lingering"] = lingering
	# The places arrived at before the last few turns, for looking back and going back.
	context["earlier"] = _arrivals.filter(func(a): return not context["recent"].has(a)).slice(-3)
	# Time to leave (Traveller.LINGER): a way that suits the road, as if already setting off.
	context["way"] = Traveller.way_for(turn, model_seed, context.has("things") and lingering < Traveller.LINGER)
	if model_seed != 0 and "options" in game.backend and game.backend.options.get("seed", 0) != model_seed:
		game.backend.options = game.backend.options.merged({"seed": model_seed}, true)
	var reply: Dictionary = await game.backend.ask_json(Traveller.messages(quest, context, turn, turns), Traveller.schema())
	var next := Traveller.parse(str(reply.get("text", ""))) if reply.get("ok", false) else {}
	_asking = false
	if next.is_empty():
		RunLog.write("autoplay_unusable", {"turn": turn, "error": str(reply.get("error", "")), "text": str(reply.get("text", "")).left(300)})
		return
	if quest == "":
		quest = next["quest"]
	_said = next["narration"]
	_sent_clock = game._clock
	RunLog.write("autoplay_said", {"turn": turn, "of": turns, "said": _said, "quest": quest, "way": str(context["way"].get("id", "")), "ms": int(reply.get("ms", 0)), "context": context})
	game.narrate(_said)
