extends Node
# gdlint: disable=max-line-length
## The storybook (Russell, 23 Dec; concept: "a storybook of the journey, written from what happened"):
## a page that grows as you play, so a play went somewhere. One book a journey, beside the journey's
## file (SceneWorld's: its name and "_book/", holding book.json, index.html and the photos); carrying on
## adds pages to it. A child of the game; nothing in it changes the story (golden rule 6).
##   - A page a place: each place stopped at (its name the heading), the narrations there in order;
##     going back to one is a new page, in the order things happened.
##   - The way between places a page of its own: its narrations, and a sentence or two joining them up,
##     the storyteller's own (JOIN_ASK), asked in quiet moments once the way's done (nobody waits; a
##     narration stops it and it's asked again after).
##   - The player's words kept exactly as said.
##   - A photo of each place as it's left, by then with its things made (the text box, labels and dot
##     hidden for that frame); one after STAY_PHOTO_S there too, in case the play ends there. Headless
##     runs draw nothing, so no photo.
## Opened from the pause menu ("The storybook", in the browser). Logged: `storybook` (each page begun,
## each photo, each joining).

const Language = preload("res://scripts/narration/language.gd")
const OptionsPanel = preload("res://scripts/game/options_panel.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneWorld = preload("res://scripts/scene/scene_world.gd")

const TITLE := "storybook"
const JOIN_ASK := "Below are the lines a player narrated on a journey, in order, on the way from one place to the next. Write one or two short sentences in the plain voice of a storybook that join them into a passage: keep to what they say, add nothing new, and don't repeat their words."
## A place is photographed this long after arriving (s), in case the play ends there; again as it's left.
const STAY_PHOTO_S := 45.0
## Photos are kept this wide (px).
const PHOTO_WIDTH := 1280

var game: Node
## {"pages": [{"kind": "place" or "way", "called": the place's name ('' for a way), "said": [narrations],
## "joining": the storyteller's sentences (a way), "photo": the photo's file name ('' none yet)}]}
var book := {"pages": []}
## Where the book's kept ("": nothing's kept, as the journey).
var folder := ""
var _told := -1
var _at_place_s := 0.0
var _joining := false
var _join_stopped := false
var _photo_taken := false


func _ready() -> void:
	game = get_parent()
	var world = game.get("world")
	var file := str(world.file) if world != null else ""
	if file != "":
		folder = SceneWorld.book_of(file)
		var kept = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("book.json"))) if FileAccess.file_exists(folder.path_join("book.json")) else null
		if kept is Dictionary and kept.get("pages", null) is Array:
			book = kept
	_told = int(world.data.get("narrations", 0)) if world != null else 0
	var options = game.get("_options")
	if options is Dictionary and options.has("menu") and folder != "":
		var open := OptionsPanel.button(options["menu"], "The storybook", func() -> void: OS.shell_open(ProjectSettings.globalize_path(html_path())))
		open.add_theme_font_size_override("font_size", 20)
		open.custom_minimum_size = Vector2(360, 46)
		open.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		options["menu"].move_child(open, 2)  # after Resume and Options


func html_path() -> String:
	return folder.path_join("index.html")


func _process(delta: float) -> void:
	var world = game.get("world")
	if folder == "" or world == null:
		return
	var told := int(world.data.get("narrations", 0))
	if told != _told:
		_told = told
		var story: Array = world.data.get("story", [])
		told_one(str(story[-1]) if not story.is_empty() else "", _newest_answer())
	if at_place():
		_at_place_s += delta
		if _at_place_s >= STAY_PHOTO_S and not _photo_taken:
			_photo_taken = true
			photo(book["pages"].size() - 1)
	if game.get("reading") and _joining and not _join_stopped:
		_join_stopped = true
		_backend().stop()  # what's said comes first: the joining's asked again after
	if not _joining and not game.get("reading") and not game.get("designing"):
		for i in book["pages"].size() - 1:  # a way that's done (a page after it), not yet joined
			var page: Dictionary = book["pages"][i]
			if page["kind"] == "way" and str(page.get("joining", "")) == "" and not page.get("join_tried", false):
				_join(i)
				break


## A narration kept by the world: the page it belongs on (a new one for a new place, or for setting off
## from one: that place photographed as it's left), written out.
func told_one(text: String, answer: Dictionary) -> void:
	if text == "" or folder == "":
		return
	var here := str(answer.get("place", "")).strip_edges() if Language.stops(answer) else ""
	var pages: Array = book["pages"]
	var last: Dictionary = pages[-1] if not pages.is_empty() else {}
	if here != "" and last.get("kind", "") == "place" and SceneWorld.key_of(str(last.get("called", ""))) == SceneWorld.key_of(here):
		last["said"].append(text)  # staying: more of the same place
	elif here != "":
		if last.get("kind", "") == "place":
			photo(pages.size() - 1)  # straight on from one place to the next
		_begin({"kind": "place", "called": here, "said": [text], "photo": ""})
	elif last.get("kind", "") == "way":
		last["said"].append(text)
	else:
		if last.get("kind", "") == "place":
			photo(pages.size() - 1)  # setting off: the place as it's left
		_begin({"kind": "way", "called": "", "said": [text], "joining": ""})
	write()


func _begin(page: Dictionary) -> void:
	book["pages"].append(page)
	_at_place_s = 0.0
	_photo_taken = false
	RunLog.write("storybook", {"page": book["pages"].size(), "kind": page["kind"], "called": page["called"]})


## Whether the traveller's at the place the newest page is of.
func at_place() -> bool:
	return not book["pages"].is_empty() and book["pages"][-1]["kind"] == "place"


## The page's photo: the view now, with what's laid over it hidden for that frame (nothing drawn: none).
func photo(index: int) -> void:
	if DisplayServer.get_name() == "headless" or index < 0:
		return
	var hidden := []
	for node in game.find_children("*", "CanvasLayer", true, false) + game.find_children("*", "Label3D", true, false):
		if node.visible:
			node.visible = false
			hidden.append(node)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	for node in hidden:
		if is_instance_valid(node):
			node.visible = true
	if image == null or image.is_empty():
		return
	if image.get_width() > PHOTO_WIDTH:
		image.resize(PHOTO_WIDTH, int(image.get_height() * float(PHOTO_WIDTH) / image.get_width()), Image.INTERPOLATE_LANCZOS)
	var shot := "page_%d.jpg" % (index + 1)
	DirAccess.make_dir_recursive_absolute(folder)
	image.save_jpg(folder.path_join(shot), 0.88)
	book["pages"][index]["photo"] = shot
	RunLog.write("storybook", {"photo": shot, "page": index + 1})
	write()


## The way's joining sentences, the storyteller's own.
func _join(index: int) -> void:
	_joining = true
	_join_stopped = false
	var page: Dictionary = book["pages"][index]
	var before := str(book["pages"][index - 1]["called"]) if index > 0 else ""
	var after := str(book["pages"][index + 1]["called"]) if index + 1 < book["pages"].size() else ""
	var asked := "From: %s\nTo: %s\nNarrated:\n- %s" % [before if before != "" else "the start of the journey", after if after != "" else "further on", "\n- ".join(PackedStringArray(page["said"]))]
	var schema := {"title": TITLE, "type": "object", "properties": {"joining": {"type": "string"}}, "required": ["joining"]}
	var reply: Dictionary = await _backend().ask_json([{"role": "system", "content": JOIN_ASK}, {"role": "user", "content": asked}], schema)  # list-check: not content (a chat message's fields)
	_joining = false
	if _join_stopped:
		return  # stopped for a narration: asked again after
	var parsed = JSON.parse_string(str(reply.get("text", ""))) if reply.get("ok", false) else null
	page["joining"] = str(parsed.get("joining", "")).strip_edges() if parsed is Dictionary else ""
	page["join_tried"] = true
	RunLog.write("storybook", {"joining": page["joining"], "page": index + 1})
	write()


func _backend() -> Node:
	return game.stand_ins.backend


func _newest_answer() -> Dictionary:
	var ride: Node = game.get("ride")
	if ride == null or ride.scenes.is_empty():
		return {}
	var newest: int = ride.newest_said()
	return ride.scenes[newest]["answer"] if newest >= 0 else {}


## The book kept, and written out as its page (each place under the name it has now: places are named
## after they're reached).
func write() -> void:
	var world = game.get("world")
	for page in book["pages"]:
		var kept: Dictionary = world.called_or_was(str(page["called"])) if world != null and page["kind"] == "place" else {}
		if not kept.is_empty():
			page["called"] = str(kept["called"])
	DirAccess.make_dir_recursive_absolute(folder)
	var out := FileAccess.open(folder.path_join("book.json"), FileAccess.WRITE)
	if out != null:
		out.store_string(JSON.stringify(book, "\t"))
	out = FileAccess.open(html_path(), FileAccess.WRITE)
	if out != null:
		out.store_string(html(book))


## The book as a web page: each place's name and photo, then the words said there; each way its
## joining, then its words.
static func html(of: Dictionary) -> String:
	var body := ""
	for page in of.get("pages", []):
		var heading := str(page.get("called", "")) if page.get("kind", "") == "place" else "On the way"
		body += "<section>\n<h2>%s</h2>\n" % _plain(heading)
		if str(page.get("photo", "")) != "":
			body += "<img src=\"%s\" alt=\"%s\">\n" % [_plain(page["photo"]), _plain(heading)]
		if str(page.get("joining", "")) != "":
			body += "<p class=\"joining\">%s</p>\n" % _plain(page["joining"])
		for said in page.get("said", []):
			body += "<p>%s</p>\n" % _plain(str(said))
		body += "</section>\n"
	return ("<!DOCTYPE html>\n<html><head><meta charset=\"utf-8\"><title>The journey</title>\n<style>body{max-width:44em;margin:2em auto;padding:0 1em;"
		+ "font-family:Georgia,serif;background:#f4ecd8;color:#2b2418;line-height:1.6}h1{text-align:center;font-weight:normal}h2{font-weight:normal;"
		+ "border-bottom:1px solid #b8a888;margin-top:2.4em}img{width:100%;border:6px solid #fff;box-shadow:0 2px 8px #0004}"
		+ ".joining{font-style:italic;color:#5a4a30}</style></head>\n<body>\n<h1>The journey</h1>\n" + body + "</body></html>\n")


static func _plain(text: String) -> String:
	return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;")
