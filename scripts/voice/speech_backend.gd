extends Node
# gdlint: disable=max-line-length
## What every speech-to-text backend offers: a recording (a WAV file's bytes) turned into words.
## WhisperBackend talks to whisper.cpp's server on this PC; FakeSpeech answers with canned text
## (tests, and anywhere there's no microphone). Both are Nodes (HTTP requests and frame waits need
## the scene tree); add one as a child.
##
##   var heard := await speech.transcribe(wav_bytes)   # {ok, text, error, ms}

## What whisper writes for sounds that aren't words: [BLANK_AUDIO], (wind blowing), *coughs*.
const NOT_WORDS := "\\[[^\\]]*\\]|\\([^)]*\\)|\\*[^*]*\\*"


## A short name for logs ("whisper small.en", "fake").
func describe() -> String:
	return "none"


## The words in a recording: {"ok": bool, "text": what was heard ("" if nothing was), "error": why not, "ms": how long it took}.
func transcribe(_wav: PackedByteArray) -> Dictionary:
	await get_tree().process_frame
	return {"ok": false, "text": "", "error": "no speech backend", "ms": 0}


## Whether this started the server (so it's the game's, to let go of and start again).
func started_here() -> bool:
	return false


## Stops the server, if this started it (to make room on the graphics card): whether it did.
func let_go() -> bool:
	return false


## Gets it ready to listen (starts it, loads its model). {"ok": bool, "error": String, "ms": int}.
func warm_up() -> Dictionary:
	await get_tree().process_frame
	return {"ok": true, "error": "", "ms": 0}


## What was heard, without the marks for sounds that aren't words, on one line, trimmed.
static func clean(text: String) -> String:
	var out := RegEx.create_from_string(NOT_WORDS).sub(text, "", true)
	out = RegEx.create_from_string("\\s+").sub(out, " ", true)
	return out.strip_edges()
