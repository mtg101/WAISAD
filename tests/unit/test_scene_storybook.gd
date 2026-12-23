extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The storybook (scene_storybook.gd), with the fake AI, beside a stand-in for the game: a page a place,
## going back a new page, the way between its own page joined up by the storyteller; your words kept
## as said; written as a web page; carried on next play; gone with the journey.

const SceneStorybook = preload("res://scripts/scene/scene_storybook.gd")
const SceneWorld = preload("res://scripts/scene/scene_world.gd")
const SceneJourneys = preload("res://scripts/scene/scene_journeys.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

const FILE := "user://test_scene_storybook/journey_test.json"
const Language = preload("res://scripts/narration/language.gd")
const STOP := {"place": "the mill", "ends": Language.STOPPED}
const ON := {"place": "", "ends": ""}


func before_test() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_scene_storybook")
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_storybook_log")
	RunLog.new_file()


func after_test() -> void:
	SceneWorld.remove_book(FILE)
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


## A stand-in for the game: what the storybook reads of it.
func _game(world: RefCounted) -> Node:
	var source := GDScript.new()
	source.source_code = "extends Node\nvar world: RefCounted\nvar reading := false\nvar designing := false\nvar stand_ins: Node\nvar ride: Node\nvar _options := {}\n"
	source.reload()
	var game: Node = auto_free(Node.new())
	game.set_script(source)
	game.world = world
	game.stand_ins = Node.new()
	game.stand_ins.set_script(_with_backend())
	game.add_child(game.stand_ins)
	game.stand_ins.backend = FakeBackend.new()
	game.stand_ins.add_child(game.stand_ins.backend)
	add_child(game)
	return game


func _with_backend() -> GDScript:
	var source := GDScript.new()
	source.source_code = "extends Node\nvar backend: Node\n"
	source.reload()
	return source


func _book(game: Node) -> Node:
	var book: Node = SceneStorybook.new()
	game.add_child(book)
	return book


func test_a_page_a_place_the_way_its_own_page_and_going_back_a_new_page() -> void:
	var game := _game(SceneWorld.open(FILE))
	var book := _book(game)
	book.told_one("We came to the mill.", STOP)
	book.told_one("Flour on everything.", STOP)
	book.told_one("We rode on past fields.", ON)
	book.told_one("Crows in the furrows.", ON)
	book.told_one("At the pond now.", {"place": "the pond", "ends": Language.STOPPED})
	book.told_one("Back to the mill.", STOP)
	var pages: Array = book.book["pages"]
	assert_array(pages.map(func(p): return p["kind"])).is_equal(["place", "way", "place", "place"])
	assert_array(pages.map(func(p): return p["called"])).is_equal(["the mill", "", "the pond", "the mill"])
	assert_array(pages[0]["said"]).is_equal(["We came to the mill.", "Flour on everything."])  # as said
	assert_array(pages[1]["said"]).is_equal(["We rode on past fields.", "Crows in the furrows."])
	assert_str(FileAccess.get_file_as_string(RunLog.path())).contains('"event":"storybook"')


func test_a_way_thats_done_is_joined_up_by_the_storyteller_in_a_quiet_moment() -> void:
	var game := _game(SceneWorld.open(FILE))
	var book := _book(game)
	book.told_one("We rode on.", ON)
	await get_tree().process_frame
	assert_str(str(book.book["pages"][0]["joining"])).is_equal("")  # the way's not done yet
	book.told_one("We came to the mill.", STOP)
	for i in 200:
		if str(book.book["pages"][0]["joining"]) != "":
			break
		await get_tree().process_frame
	assert_str(str(book.book["pages"][0]["joining"])).is_equal(FakeBackend.joining)


func test_the_book_is_a_web_page_with_its_words_kept_safe() -> void:
	var page := SceneStorybook.html({"pages": [
		{"kind": "place", "called": "the <mill>", "said": ["Fish & chips."], "photo": "page_1.jpg"},
		{"kind": "way", "called": "", "said": ["On."], "joining": "Then they went on."}]})
	assert_str(page).contains("<h2>the &lt;mill&gt;</h2>")
	assert_str(page).contains("<p>Fish &amp; chips.</p>")
	assert_str(page).contains("<img src=\"page_1.jpg\"")
	assert_str(page).contains("<h2>On the way</h2>")
	assert_str(page).contains("<p class=\"joining\">Then they went on.</p>")


func test_carrying_on_adds_to_the_same_book_and_a_place_named_since_is_called_by_its_name() -> void:
	var world: RefCounted = SceneWorld.open(FILE)
	world.after("We came to the mill.", STOP, {})
	var book := _book(_game(world))
	book.told_one("We came to the mill.", STOP)
	assert_bool(FileAccess.file_exists(SceneWorld.book_of(FILE).path_join("index.html"))).is_true()
	assert_int(SceneWorld.open(FILE).data["narrations"]).is_equal(1)  # counted, kept between plays
	var again: RefCounted = SceneWorld.open(FILE)  # the next play
	again.rename("mill", "Grindstone Mill")
	var next := _book(_game(again))
	next.told_one("We rode on.", ON)
	assert_array(next.book["pages"].map(func(p): return p["called"])).is_equal(["Grindstone Mill", ""])
	assert_str(FileAccess.get_file_as_string(next.html_path())).contains("Grindstone Mill")


func test_nothing_kept_with_no_journey_and_the_book_gone_with_its_journey() -> void:
	var none := _book(_game(SceneWorld.open("")))
	none.told_one("We came to the mill.", STOP)
	assert_str(none.folder).is_equal("")
	var world: RefCounted = SceneWorld.open(FILE)
	world.save()
	_book(_game(world)).told_one("We came to the mill.", STOP)
	assert_bool(DirAccess.dir_exists_absolute(SceneWorld.book_of(FILE))).is_true()
	SceneJourneys.delete(FILE)
	assert_bool(DirAccess.dir_exists_absolute(SceneWorld.book_of(FILE))).is_false()
