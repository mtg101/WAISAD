extends "res://scripts/voice/speech_backend.gd"
## The fake ear: hears whatever it's told to, whatever the recording, so the voice path runs and
## tests with no microphone or speech model.

const DEFAULT := "At dusk we came to an inn by the river"

## What it hears next, first in first out; when it's empty, it hears DEFAULT.
static var heard: Array = []
## Whether it's already running (whisper-server, started by anyone); if not, the game starts it
## through the models' manager, as it does whisper.
static var up := true
## Whether the game started it (so it's the game's to let go of while a shape's made).
static var started := false


func describe() -> String:
	return "fake"


func started_here() -> bool:
	return started and up


func let_go() -> bool:
	if not started_here():
		return false
	up = false
	return true


## Starting it (if it wasn't running) makes it the game's own.
func warm_up() -> Dictionary:
	await get_tree().process_frame
	if not up:
		up = true
		started = true
	return {"ok": true, "error": "", "ms": 0}


func running() -> bool:
	await get_tree().process_frame
	return up


func transcribe(_wav: PackedByteArray) -> Dictionary:
	await get_tree().process_frame
	var text := str(heard.pop_front()) if not heard.is_empty() else DEFAULT
	return {"ok": true, "text": clean(text), "error": "", "ms": 0}
