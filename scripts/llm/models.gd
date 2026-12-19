extends Node
## The game's models on the graphics card (M9): the only thing that decides when one loads. It
## shares the card, and Ollama, with whatever else is running (KTBT uses some of the same models),
## so before loading it makes sure there's room, and safe and slow beats "it should be fine":
## - A model that won't fit, with some to spare, isn't loaded: it waits, says so (`waiting`), and
##   looks again every few seconds. A model that spills into ordinary memory grinds the whole PC
##   (with KTBT's spilled, switching Chrome tabs took 7 s).
## - After loading, it checks the model is all on the card; if part spilled, it's let go (if the
##   game loaded it) and the wait starts again, now knowing its real size.
## - It only ever lets go of models the game loaded itself.
##
##   var result := await models.ready_for("storyteller", backend.warm_up)   # {"ok", "error", "waited_ms"}
##
## With no card (the fake AI), it just warms the model up.

## Says why it's waiting, for the status line ("" once it isn't).
signal waiting(text: String)

const RunLog = preload("res://scripts/util/run_log.gd")
const Card = preload("res://scripts/llm/card.gd")

## Each model the game uses: its Ollama model ("" if it isn't Ollama's), and roughly how much of the
## card it takes (MB; replaced by what Ollama says once it's been loaded).
const MODELS := {  # list-check: not content (the models the game loads, by name)
	"storyteller": {"ollama": "waisad-storyteller", "mb": 3500, "what": "the storyteller"},
	"embedder": {"ollama": "embeddinggemma", "mb": 700, "what": "the meaning-matcher"},
	"speech": {"ollama": "", "mb": 1200, "what": "the ears (whisper)"},
	"shape_maker": {"ollama": "hf.co/bartowski/LLaMA-Mesh-GGUF:Q4_K_M", "mb": 6200, "what": "the shape-maker"},
}
## Room left over after loading, so the card isn't run to its last megabyte.
const SPARE_MB := 500
## How often a released model is looked for in Ollama's list, till it's gone.
const GONE_CHECK_SECONDS := 0.25

## Reads the card (card.gd, or a fake in tests); null for none (the fake AI): no checks.
var card: Node
## How long to wait between looks at a busy card.
var check_seconds := 5.0
## How long a released model may take to leave Ollama's list.
var gone_seconds := 15.0
## Ollama names, if the backend uses others ({"storyteller": "llama3.2:3b"}).
var names := {}
## Ollama names of the models the game loaded itself: the only ones it may let go of.
var ours := {}
## Sizes learned from Ollama (MB), by Ollama model.
var _sizes := {}


## Gets a model ready, waiting for room on the card first: warm is the backend's warm_up (it
## returns {"ok", "error"}). {"ok", "error", "waited_ms"}. wait false (for work in the
## background, which shouldn't ask anyone to close anything): no room is {"ok": false, "busy":
## true}, said nowhere but the log.
func ready_for(role: String, warm: Callable, wait := true) -> Dictionary:
	var started := Time.get_ticks_msec()
	var model := str(names.get(role, MODELS[role]["ollama"]))
	if card == null:
		return await _just_warm(warm, started)
	while true:
		var there: Dictionary = await card.loaded() if model != "" else {"ok": false, "models": []}
		var entry := Card.find(there["models"], model) if model != "" else {}
		if not entry.is_empty() and int(entry["card_mb"]) >= int(entry["mb"]):
			break  # already loaded, all on the card (by the game, or anyone)
		var mem: Dictionary = card.memory()
		if not mem["ok"]:
			RunLog.write("card_unreadable", {"role": role, "error": mem["error"]})
			return await _just_warm(warm, started)  # can't tell: no worse than before there were checks
		var need := size_of(role) + SPARE_MB
		var free := int(mem["total_mb"]) - int(mem["used_mb"])
		if free < need:
			var text := waiting_text(role, need, mem, ours_on_card(there["models"]))
			RunLog.write("card_busy", {"role": role, "need_mb": need, "free_mb": free, "used_mb": mem["used_mb"], "total_mb": mem["total_mb"], "waits": wait})
			if not wait:
				return {"ok": false, "busy": true, "error": "no room on the graphics card", "waited_ms": Time.get_ticks_msec() - started}
			waiting.emit(text)
			await get_tree().create_timer(check_seconds).timeout
			continue
		var warmed: Dictionary = await warm.call()
		if not warmed.get("ok", false):
			waiting.emit("")
			return {"ok": false, "error": str(warmed.get("error", "")), "waited_ms": Time.get_ticks_msec() - started}
		if model == "":
			break
		var after: Dictionary = await card.loaded()
		var now := Card.find(after["models"], model)
		if now.is_empty():
			break
		if entry.is_empty():
			ours[model] = true
		_sizes[model] = int(now["mb"])
		if int(now["card_mb"]) < int(now["mb"]):
			RunLog.write("card_spilled", {"role": role, "model": model, "mb": now["mb"], "card_mb": now["card_mb"], "ours": ours.has(model)})
			if ours.has(model):
				await card.unload(model, role == "embedder")
				ours.erase(model)
				waiting.emit("%s didn't fit on the graphics card: waiting for room" % _capital(MODELS[role]["what"]))
				await get_tree().create_timer(check_seconds).timeout
				continue
		RunLog.write("model_ready", {"role": role, "model": model, "mb": now["mb"], "ours": ours.has(model), "waited_ms": Time.get_ticks_msec() - started})
		break
	waiting.emit("")
	return {"ok": true, "error": "", "waited_ms": Time.get_ticks_msec() - started}


func _just_warm(warm: Callable, started: int) -> Dictionary:
	var warmed: Dictionary = await warm.call()
	return {"ok": warmed.get("ok", false), "error": str(warmed.get("error", "")), "waited_ms": Time.get_ticks_msec() - started}


## How much of the card a model takes (MB): what Ollama said last time, or the guess.
func size_of(role: String) -> int:
	var model := str(names.get(role, MODELS[role]["ollama"]))
	return int(_sizes.get(model, MODELS[role]["mb"]))


## MB of the card used by models the game loaded.
func ours_on_card(models: Array) -> int:
	var total := 0
	for m in models:
		if ours.has(str(m["name"])) or ours.has(str(m["name"]).trim_suffix(":latest")):
			total += int(m["card_mb"])
	return total


## How much of the card the game's own models take (MB), as last seen.
func game_mb() -> int:
	var total := 0
	for model in ours.keys():
		total += int(_sizes.get(model, 0))
	return total


## Lets go of a model, if the game loaded it, and waits until Ollama no longer lists it. Ollama
## goes on listing a model for a moment while it unloads, and one asked for again in that moment
## looked like someone else's: loaded again, and never let go (6 Dec 2026: the shape-maker kept 5 GB
## and the storyteller waited for good). One that's still listed after gone_seconds stays ours, so
## the next release tries again.
func release(role: String) -> void:
	var model := str(names.get(role, MODELS[role]["ollama"]))
	if card == null or not ours.has(model):
		return
	await card.unload(model, role == "embedder")
	var deadline := Time.get_ticks_msec() + int(gone_seconds * 1000)
	while true:
		var there: Dictionary = await card.loaded()
		if not there["ok"] or Card.find(there["models"], model).is_empty():
			break
		if Time.get_ticks_msec() > deadline:
			RunLog.write("model_still_there", {"role": role, "model": model, "seconds": gone_seconds})
			return
		await get_tree().create_timer(GONE_CHECK_SECONDS).timeout
	ours.erase(model)
	RunLog.write("model_released", {"role": role, "model": model})


## On quitting: lets go of every model the game loaded, there and then, so the card isn't held
## for Ollama's half hour after you've gone (decided 5 Dec 2026). Another program using the same
## model since just loads it again (a few seconds).
func let_go_all() -> void:
	if card == null:
		return
	var embedder := str(names.get("embedder", MODELS["embedder"]["ollama"]))
	for model in ours.keys():
		var ok: bool = card.unload_now(str(model), str(model) == embedder)
		RunLog.write("model_released", {"model": model, "on_quit": true, "ok": ok})
	ours.clear()


## "Waiting for the graphics card: something else is using 4.1 GB, and the storyteller needs 5.8."
static func waiting_text(role: String, need_mb: int, mem: Dictionary, ours_mb: int) -> String:
	var others := maxf(0.0, (float(mem["used_mb"]) - ours_mb) / 1024.0)
	return "Waiting for the graphics card: other programs are using %.1f GB of %.0f, and %s needs %.1f GB. Close something to go on." % [
		others, float(mem["total_mb"]) / 1024.0, MODELS[role]["what"], need_mb / 1024.0]


static func _capital(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)
