extends RefCounted
# gdlint: disable=max-line-length
## The things in an answer that are ones already there (language draft 27: each thing says which
## of those round the traveller it is, word for word as the prompt listed them), given to the one
## drawn, where it is, not drawn again on the way ahead: "the windmill's sails begin to turn" turns
## the windmill passed, not a second one 120 m on. The model decides which it is (golden rule 4);
## this only finds the one it named, by the words the prompt gave it (Language.around_of).
##
##   answer = SceneAlready.keep(ride, answer)   # before ride.add(answer)

const Language = preload("res://scripts/narration/language.gd")
const RunLog = preload("res://scripts/util/run_log.gd")


## The answer without the things already there; those go into the scene they're in (the newest
## said, the one the prompt told of), in place of the one drawn, which is drawn again.
static func keep(ride: Node, answer: Dictionary) -> Dictionary:
	var last: int = ride.newest_said()
	if last < 0:
		return answer
	var split := split_off(answer, ride.scenes[last]["answer"])
	if split["moved"].is_empty():
		return answer
	ride.scenes[last]["answer"] = split["before"]
	ride.redraw(ride.scenes[last]["node"])
	RunLog.write("already_there", {"moved": split["moved"]})
	return split["answer"]


## {"answer": without the things already there (and their parts), "before": the scene's answer with
## them in place of the ones they are, "moved": the words they were named by}. A thing that names
## something not among the scene's things (its way, a ground) stays in the answer, drawn as said.
static func split_off(answer: Dictionary, before: Dictionary) -> Dictionary:
	var out := {"answer": answer, "before": before, "moved": []}
	var olds: Array = before.get("things", []) if before.get("things", []) is Array else []
	var things: Array = answer.get("things", []) if answer.get("things", []) is Array else []
	var said := {}  # the words each drawn thing was told by: its index
	for k in olds.size():
		if olds[k] is Dictionary:
			said[Language.told_as(olds[k])] = k
	var kept := []
	var gone := {}  # a moved thing's id in the answer: the one it is
	var now := olds.duplicate(true)
	for t in things:
		var named := str(t.get("already_there", "")) if t is Dictionary else ""
		if named == "" or not said.has(named):
			continue
		var old: Dictionary = now[said[named]]
		var changed: Dictionary = t.duplicate(true)
		changed.erase("already_there")
		changed["id"] = old.get("id", changed.get("id", ""))  # its parts drawn already still hang on it
		changed["at"] = old.get("at", changed.get("at", {}))  # where it is stays where it is
		now[said[named]] = changed
		gone[str(t.get("id", ""))] = changed
		out["moved"].append(named)
	if gone.is_empty():
		return out
	for t in things:
		if not t is Dictionary or str(t.get("already_there", "")) != "" and said.has(str(t["already_there"])):
			continue  # moved above
		var whole := str(t.get("hangs_on", ""))
		if gone.has(whole):  # a part of one already there goes with it: its whole's place, its own height
			var part: Dictionary = t.duplicate(true)
			part["hangs_on"] = gone[whole]["id"]
			var at: Dictionary = (gone[whole]["at"] as Dictionary).duplicate(true)
			at["height_m"] = (t.get("at", {}) as Dictionary).get("height_m", 0.0) if t.get("at", {}) is Dictionary else 0.0
			part["at"] = at
			now.append(part)
		else:
			kept.append(t)
	out["answer"] = answer.duplicate()
	out["answer"]["things"] = kept
	out["before"] = before.duplicate()
	out["before"]["things"] = now
	return out
