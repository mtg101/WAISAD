extends GdUnitTestSuite
## The meaning reader in the game: its sum, what it makes of a file, and where the traveller is said
## as its training narrations had it. The numbers here are made up: the saved reader's own are
## tools/meaning_reader.py's, examined there.

const MeaningReader = preload("res://scripts/narration/meaning_reader.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")


## A reader of two movements over meanings of `size` numbers each, leaning to `lean` (0 or 1).
static func made(size: int, lean: int) -> MeaningReader:
	var reader := MeaningReader.new()
	reader.moves = ["arriving", "travelling_on"]
	reader.stops = {"arriving": true, "travelling_on": false}
	reader.bias = PackedFloat32Array([1.0 if lean == 0 else 0.0, 1.0 if lean == 1 else 0.0])
	for i in 2:
		var row := PackedFloat32Array()
		row.resize(size * 2)
		reader.weights.append(row)
	return reader


func test_the_movement_is_the_biggest_sum() -> void:
	var reader := made(2, 0)
	reader.weights[1] = PackedFloat32Array([0.0, 0.0, 5.0, 0.0])  # the narration's first number says "travelling on"
	assert_str(reader.movement(PackedFloat32Array([1.0, 0.0]), PackedFloat32Array([0.0, 0.0]))).is_equal("arriving")
	assert_str(reader.movement(PackedFloat32Array([1.0, 0.0]), PackedFloat32Array([1.0, 0.0]))).is_equal("travelling_on")


func test_meanings_of_the_wrong_size_say_nothing() -> void:
	assert_str(made(2, 0).movement(PackedFloat32Array([1.0]), PackedFloat32Array([1.0]))).is_equal("")


func test_it_reads_with_the_backends_meanings() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	var read: Dictionary = await made(FakeBackend.EMBED_SIZE, 1).read(backend, "on the road", "We ride on.")
	assert_str(read["movement"]).is_equal("travelling_on")
	assert_bool(read["stops"]).is_false()


func test_a_missing_or_broken_file_is_no_reader() -> void:
	assert_object(MeaningReader.load_from("user://no_such_reader.json")).is_null()
	var path := "user://test_meaning_reader.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"moves": ["arriving"], "bias": [0], "weights": []}')
	f.close()
	assert_object(MeaningReader.load_from(path)).is_null()
	DirAccess.remove_absolute(path)


func test_the_saved_reader_loads_whole() -> void:
	var reader := MeaningReader.load_from() as MeaningReader
	assert_object(reader).is_not_null()
	assert_int(reader.weights.size()).is_equal(reader.moves.size())
	for move in reader.moves:
		assert_bool(reader.stops.has(move)).is_true()


func test_where_the_traveller_is_is_said_as_in_training() -> void:
	assert_str(MeaningReader.context({})).is_equal("on the road, travelling by road; it is day, and the weather is clear.")
	assert_str(MeaningReader.context({"where": "the mill", "riding": "on foot"})).starts_with("the mill, travelling on foot;")
