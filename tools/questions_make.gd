extends SceneTree
# gdlint: disable=max-line-length
## Every question the storyteller's asked besides the reading, as the game asks it, for training
## (tools/questions_make.py): each built by the game's own code, so Claude answers it word for word
## as the game would ask. Headless.
##
##   godot --headless --path . -s tools/questions_make.gd -- --answers=<json> --out=<json>
##
## <answers>: [{"id", "narration", "answer", "stand_in": {words: [shortlist]}, "sound": {words: [shortlist]}}]:
## a reading's answer, with the shortlists the embedder made for its things and what's heard (the
## game's own cut-offs). Writes [{"id", "question", "words", "messages", "schema"}]: for each answer,
## a design and a picture prompt for each thing it wants designed, what's expected, a place name if
## it arrives somewhere new, a stand-in for each thing with a shortlist, a sound for each heard with one.

const Bench = preload("res://scripts/bench/bench.gd")
const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const SceneDesigns = preload("res://scripts/scene/scene_designs.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const SceneExpected = preload("res://scripts/scene/scene_expected.gd")
const ScenePlaceNames = preload("res://scripts/scene/scene_place_names.gd")
const SceneStandIns = preload("res://scripts/scene/scene_stand_ins.gd")
const SceneSound = preload("res://scripts/scene/scene_sound.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Bench._args()
	var items: Array = JSON.parse_string(FileAccess.get_file_as_string(str(args.get("answers", ""))))
	var out := []
	for item in items:
		var answer: Dictionary = item["answer"]
		var narration := str(item["narration"])
		var wanted := SceneDrawer.wanted_designs(answer)
		for words in wanted:
			out.append(_row(item, "design", words, [_user(SceneDesigns.prompt(words, wanted[words], narration))], SceneDrawer.design_schema()))
			out.append(_row(item, "picture_prompt", words, [_user(SceneMaker.asking(words, wanted[words], narration))], SceneMaker.prompt_schema()))
		out.append(_row(item, "expected", "", [_user(SceneExpected.prompt(narration, answer))], SceneExpected.schema()))
		if bool(answer.get("somewhere_new", false)):
			var schema := {"title": ScenePlaceNames.TITLE, "type": "object", "properties": {"name": {"type": "string"}}, "required": ["name"]}
			out.append(_row(item, "place_name", str(answer.get("place", "")), [_user(ScenePlaceNames.ASK % [narration, str(answer.get("place", ""))])], schema))
		for words in item.get("stand_in", {}):
			var shortlist: Array = item["stand_in"][words]
			var schema := {"title": SceneStandIns.TITLE, "type": "object", "properties": {"stand_in": {"type": "string", "enum": shortlist + ["none"]}}, "required": ["stand_in"]}
			out.append(_row(item, "stand_in", words, [{"role": "system", "content": SceneStandIns.ASK}, _user("Named: %s\nMade: %s" % [words, "; ".join(shortlist)])], schema))
		for words in item.get("sound", {}):
			var shortlist: Array = item["sound"][words]
			var schema := {"title": SceneSound.TITLE, "type": "object", "properties": {"sound": {"type": "string", "enum": shortlist + ["none"]}}, "required": ["sound"]}
			out.append(_row(item, "sound", words, [{"role": "system", "content": SceneSound.ASK}, _user("Heard: %s\nSounds: %s" % [words, "; ".join(shortlist)])], schema))
	var file := FileAccess.open(str(args.get("out", "")), FileAccess.WRITE)
	file.store_string(JSON.stringify(out, " "))
	file.close()
	quit(0)


func _user(content: String) -> Dictionary:
	return {"role": "user", "content": content}  # list-check: not content (a chat message's keys)


func _row(item: Dictionary, question: String, words: String, messages: Array, schema: Dictionary) -> Dictionary:
	return {"id": "%s_%s_%s" % [item["id"], question, words.md5_text().substr(0, 8)], "question": question, "words": words, "messages": messages, "schema": schema}
