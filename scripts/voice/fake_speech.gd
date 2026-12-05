extends "res://scripts/voice/speech_backend.gd"
## The fake ear: hears whatever it's told to, whatever the recording, so the voice path runs and
## tests with no microphone or speech model.

const DEFAULT := "At dusk we came to an inn by the river"

## What it hears next, first in first out; when it's empty, it hears DEFAULT.
static var heard: Array = []
## Whether it's already running (whisper-server, started by anyone); if not, the game starts it
## through the models' manager, as it does whisper.
static var up := true


func describe() -> String:
	return "fake"


func running() -> bool:
	await get_tree().process_frame
	return up


func transcribe(_wav: PackedByteArray) -> Dictionary:
	await get_tree().process_frame
	var text := str(heard.pop_front()) if not heard.is_empty() else DEFAULT
	return {"ok": true, "text": clean(text), "error": "", "ms": 0}
