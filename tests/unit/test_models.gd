extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The models on the graphics card (M9), on a fake card: a model that fits is loaded; one that
## doesn't waits, says so, and loads once there's room; one already loaded (by anyone) isn't
## loaded again; one that spills is let go and waited for, if the game loaded it; another
## program's model is never let go; with no card it just warms up.

const Models = preload("res://scripts/llm/models.gd")
const Card = preload("res://scripts/llm/card.gd")


## A card whose memory and loaded models are set by the test; warming a model "loads" it.
class FakeCard extends "res://scripts/llm/card.gd":
	var used_mb := 3000
	var total_mb := 12288
	var models := []
	var unloaded := []
	var readable := true
	## Like Ollama: an unloaded model stays listed for this many more looks (-1: for good).
	var slow_to_go := 0
	var _going := {}

	func memory() -> Dictionary:
		return {"ok": readable, "used_mb": used_mb, "total_mb": total_mb, "error": "" if readable else "no nvidia-smi"}

	func loaded() -> Dictionary:
		await get_tree().process_frame
		for model_name in _going.keys():
			if _going[model_name] == 0:
				_gone(model_name)
			else:
				_going[model_name] -= 1
		return {"ok": true, "models": models.duplicate(true)}

	func unload(model_name: String, _embedder := false) -> void:
		await get_tree().process_frame
		unloaded.append(model_name)
		if slow_to_go != 0:
			_going[model_name] = slow_to_go
		else:
			_gone(model_name)

	func _gone(model_name: String) -> void:
		_going.erase(model_name)
		for m in models:
			if m["name"] == model_name:
				used_mb -= int(m["card_mb"])
		models = models.filter(func(m): return m["name"] != model_name)

	func unload_now(model_name: String, _embedder := false, _seconds := 2.0) -> bool:
		unloaded.append(model_name)
		return true


var card: FakeCard
var models: Models
var warms := 0
var said := []
## What warming loads: {"name", "mb", "card_mb"} ({} for nothing).
var loads := {"name": "waisad-storyteller", "mb": 5035, "card_mb": 5035}


func before_test() -> void:
	card = auto_free(FakeCard.new())
	add_child(card)
	models = auto_free(Models.new())
	add_child(models)
	models.card = card
	models.check_seconds = 0.05
	models.waiting.connect(func(text): said.append(text))
	warms = 0
	said = []
	loads = {"name": "waisad-storyteller", "mb": 5035, "card_mb": 5035}


func _warm() -> Dictionary:
	await get_tree().process_frame
	warms += 1
	if not loads.is_empty():
		card.models.append(loads.duplicate())
		card.used_mb += int(loads["card_mb"])
	return {"ok": true, "error": ""}


func test_a_model_that_fits_is_loaded_and_counted_as_ours() -> void:
	var result: Dictionary = await models.ready_for("storyteller", _warm)
	assert_bool(result["ok"]).is_true()
	assert_int(warms).is_equal(1)
	assert_bool(models.ours.has("waisad-storyteller")).is_true()
	assert_int(models.size_of("storyteller")).is_equal(5035)


func test_one_that_doesnt_fit_waits_and_says_so_then_loads_when_theres_room() -> void:
	card.used_mb = 9000  # 3.3 GB free: not enough for the storyteller and some to spare
	var free_up := func() -> void:
		await get_tree().create_timer(0.2).timeout
		card.used_mb = 3000
	free_up.call()
	var result: Dictionary = await models.ready_for("storyteller", _warm)
	assert_bool(result["ok"]).is_true()
	assert_int(warms).is_equal(1)
	assert_str(said[0]).contains("Waiting for the graphics card").contains("the storyteller needs 3.9 GB")
	assert_str(said[-1]).is_equal("")
	assert_int(result["waited_ms"]).is_greater_equal(150)


func test_work_in_the_background_doesnt_wait_or_say_so() -> void:
	card.used_mb = 9000
	var result: Dictionary = await models.ready_for("shape_maker", _warm, false)
	assert_bool(result["ok"]).is_false()
	assert_bool(result["busy"]).is_true()
	assert_int(warms).is_equal(0)
	assert_array(said).is_empty()


func test_one_already_loaded_by_anyone_isnt_loaded_again() -> void:
	card.used_mb = 11000  # full, but it's already there
	card.models = [{"name": "waisad-storyteller", "mb": 5035, "card_mb": 5035}]
	var result: Dictionary = await models.ready_for("storyteller", _warm)
	assert_bool(result["ok"]).is_true()
	assert_int(warms).is_equal(0)
	assert_bool(models.ours.has("waisad-storyteller")).is_false()


func test_one_that_spills_is_let_go_and_waited_for() -> void:
	loads = {"name": "waisad-storyteller", "mb": 5035, "card_mb": 4000}  # a gigabyte in ordinary memory
	var fix := func() -> void:
		await get_tree().create_timer(0.1).timeout
		loads = {"name": "waisad-storyteller", "mb": 5035, "card_mb": 5035}
	fix.call()
	var result: Dictionary = await models.ready_for("storyteller", _warm)
	assert_bool(result["ok"]).is_true()
	assert_array(card.unloaded).contains(["waisad-storyteller"])
	assert_int(warms).is_greater_equal(2)
	assert_bool(said.any(func(t): return str(t).contains("didn't fit"))).is_true()


func test_another_programs_model_is_never_let_go() -> void:
	card.models = [{"name": "waisad-storyteller", "mb": 5035, "card_mb": 4000}]  # KTBT's, already spilled
	loads = {}
	var result: Dictionary = await models.ready_for("storyteller", _warm)
	assert_bool(result["ok"]).is_true()
	assert_array(card.unloaded).is_empty()
	await models.release("storyteller")
	assert_array(card.unloaded).is_empty()


func test_release_lets_go_of_ours() -> void:
	await models.ready_for("storyteller", _warm)
	await models.release("storyteller")
	assert_array(card.unloaded).is_equal(["waisad-storyteller"])
	assert_bool(models.ours.has("waisad-storyteller")).is_false()
	# On quitting, every one of ours goes, there and then; not another program's.
	card.models.append({"name": "qwen3:8b", "mb": 5000, "card_mb": 5000})
	await models.ready_for("storyteller", _warm)
	models.let_go_all()
	assert_array(card.unloaded).is_equal(["waisad-storyteller", "waisad-storyteller"])
	assert_dict(models.ours).is_empty()


func test_one_asked_for_again_as_it_goes_is_still_ours() -> void:
	# 6 Dec 2026: the shape-maker, let go and asked for again at once, was still listed, looked
	# like another program's, was never let go and kept the storyteller waiting for good.
	loads = {"name": "hf.co/bartowski/LLaMA-Mesh-GGUF:Q4_K_M", "mb": 5035, "card_mb": 5035}
	card.slow_to_go = 3
	await models.ready_for("shape_maker", _warm, false)
	await models.release("shape_maker")
	assert_array(card.models).is_empty()
	assert_bool(models.ours.is_empty()).is_true()
	await models.ready_for("shape_maker", _warm, false)
	assert_int(warms).is_equal(2)
	assert_bool(models.ours.has(loads["name"])).is_true()
	await models.release("shape_maker")
	assert_array(card.models).is_empty()


func test_one_that_wont_go_stays_ours_to_try_again() -> void:
	models.gone_seconds = 0.2
	card.slow_to_go = -1
	await models.ready_for("storyteller", _warm)
	await models.release("storyteller")
	assert_bool(models.ours.has("waisad-storyteller")).is_true()
	card.slow_to_go = 0
	card._going.clear()
	await models.release("storyteller")
	assert_bool(models.ours.is_empty()).is_true()
	assert_array(card.models).is_empty()


func test_with_no_card_or_an_unreadable_one_it_just_warms_up() -> void:
	card.readable = false
	assert_bool((await models.ready_for("speech", _warm))["ok"]).is_true()
	models.card = null
	assert_bool((await models.ready_for("storyteller", _warm))["ok"]).is_true()
	assert_int(warms).is_equal(2)


func test_reading_nvidia_smi_and_ollama() -> void:
	assert_dict(Card.parse_memory("9477, 12288\n")).contains_key_value("used_mb", 9477).contains_key_value("total_mb", 12288)
	assert_bool(Card.parse_memory("NVIDIA-SMI has failed")["ok"]).is_false()
	var models_there := Card.parse_loaded({"models": [{"name": "embeddinggemma:latest", "size": 685768704, "size_vram": 685768704}]})
	assert_dict(Card.find(models_there, "embeddinggemma")).contains_key_value("mb", 654)
