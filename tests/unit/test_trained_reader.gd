extends GdUnitTestSuite
## Our own reader (trained_reader.gd): loaded from its file, asked its own question, its answer read.

const TrainedReader = preload("res://scripts/narration/trained_reader.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")

const FILE := "user://test_trained_reader.json"


## A reader as the file would give it.
static func made() -> TrainedReader:
	var reader := TrainedReader.new()
	reader.model = "waisad-reader"
	reader.question = "Where: {context}\nNarration: \"{narration}\"\n- movement: arriving, leaving, staying or travelling_on?"
	reader.moves = ["arriving", "leaving", "staying", "travelling_on"]
	reader.stops = {"arriving": true, "leaving": false, "staying": true, "travelling_on": false}
	return reader


func after_test() -> void:
	FakeBackend.movement = "travelling_on"
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))


func _saved(data: Dictionary) -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()


func test_it_loads_whole_from_its_file() -> void:
	var r := made()
	_saved({"model": r.model, "question": r.question, "moves": r.moves, "stops": r.stops})
	var loaded := TrainedReader.load_from(FILE) as TrainedReader
	assert_object(loaded).is_not_null()
	assert_str(loaded.model).is_equal("waisad-reader")
	assert_array(loaded.moves).is_equal(r.moves)
	assert_bool(bool(loaded.stops["arriving"])).is_true()


func test_a_missing_or_broken_file_is_no_reader() -> void:
	assert_object(TrainedReader.load_from("user://no_such_reader.json")).is_null()
	_saved({"model": "waisad-reader", "question": "no blanks to fill", "moves": ["arriving"]})
	assert_object(TrainedReader.load_from(FILE)).is_null()
	_saved({"question": "{context} {narration}", "moves": ["arriving"]})
	assert_object(TrainedReader.load_from(FILE)).is_null()


func test_it_asks_its_question_and_reads_the_answer() -> void:
	var backend: FakeBackend = auto_free(FakeBackend.new())
	add_child(backend)
	FakeBackend.movement = "arriving"
	var said := await made().read(backend, "on the road", "We came at last to the mill.")
	assert_str(str(said["movement"])).is_equal("arriving")
	assert_bool(bool(said["stops"])).is_true()


func test_its_question_is_filled_in() -> void:
	var r := made()
	var asked := r.question.format({"context": "on the road", "narration": "We rode on."})
	assert_str(asked).contains("Where: on the road").contains("\"We rode on.\"")
	assert_dict(r.schema()["properties"]["movement"]).contains_key_value("enum", r.moves)
