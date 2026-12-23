extends Node
# gdlint: disable=max-line-length
## Doing a thing over (Russell, 23 Dec): the player sees a badly made thing and has it made afresh with
## the game as it is now (its design asked again, a new picture, new shapes), the old one drawn till
## the new one's ready. A child of the game. From "do over" beside a thing on the dashboard's
## world tab (not in the game: a button there is too easy to press, Russell). Nothing in the story changes, and nothing
## corrects the model: it's only asked again (golden rules 1 and 6). Logged: `do_over`, with what was there.

const SceneWorldPanel = preload("res://scripts/scene/scene_world_panel.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

var game: Node


func _ready() -> void:
	game = get_parent()


## The thing made afresh: forgotten by the maker and the whole maker, designed again (if it was
## designed) and made before anything else waiting.
func again_for(words: String) -> void:
	if words == "" or game.maker == null:
		return
	var design: Dictionary = game.designs.get(words, {})
	RunLog.write("do_over", {"what": words, "was": SceneWorldPanel.stage(words, game.designs), "looks": design.get("looks", ""),
		"parts": design.get("parts", []), "glb": design.get("made", ""), "narration": game._narration_of.get(words, "")})
	game.maker.again(words)
	if game.whole != null:
		game.whole.forget(words)
	game._made_later.erase(words)
	if not game._to_make.has(words):
		game._to_make.append(words)
	if not game._doing_over.has(words):
		game._doing_over.append(words)
	if design.has("parts") and not game._to_design.has(words) and game.shaping != words:
		game._to_design.push_front(words)
	if not game.reading and game.get("_status") != null:
		game._status.text = "Doing over: %s" % words
