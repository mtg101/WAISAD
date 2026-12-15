extends "res://scripts/game/autoplay.gd"
# gdlint: disable=max-line-length
## The new game playing itself (scene_game.gd, `--autoplay=<turns>`, tools/autoplay.py; --old the old game's): as
## the old game's (autoplay.gd), the storyteller plays the traveller and each thing it says is
## narrated as if typed. A narration's played out once it's read and its way ridden: stopped, or
## the said way ridden to where the way goes on by itself.


func _free() -> bool:
	return game.service != null and game._entry.editable


func _now() -> float:
	return game._clock


func _told() -> Array:
	return game.story.entries.map(func(e): return e.merged({"done": e["kind"] != ""}))


func _played_out(last: Dictionary) -> bool:
	if game.reading or not game._waiting.is_empty() or last.is_empty() or str(last.get("kind", "")) == "":
		return false
	if str(last["kind"]) == "failed":
		return true
	var ride: Node3D = game.ride
	return ride.stopped() or ride.newest_said() < ride.scenes.size() - 1


func _where(last: Dictionary) -> String:
	return str(last.get("made", ""))


func _context() -> Dictionary:
	return game.suggest_context()


func _backend() -> Node:
	return game.backend
