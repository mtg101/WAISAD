extends Node
# gdlint: disable=max-line-length
## Speaking a narration, for the new game: push to talk (push_to_talk.gd: hold Alt, or Y /
## Triangle on a controller), the microphone (recorder.gd), and whisper (or the fake) turning it
## into words. What's heard is handed on with `heard`; the game puts it in the box and sends it
## after a moment unless it's changed. `say` carries what to show the player.
##
##   voice.speech = FakeSpeech.new() (or WhisperBackend); add_child(voice); voice.turn(true)
##   voice.heard.connect(func(text): ...)      voice.said.connect(func(text): _status.text = text)
##   in _input: voice.handle(event)

signal heard(text: String)
signal said(text: String)

const RunLog = preload("res://scripts/util/run_log.gd")
const Recorder = preload("res://scripts/voice/recorder.gd")
const PushToTalk = preload("res://scripts/voice/push_to_talk.gd")
const FakeSpeech = preload("res://scripts/voice/fake_speech.gd")
## The last thing said out loud, as recorded (to listen to if it was misheard).
const LAST_RECORDING := "user://last_heard.wav"

## The speech backend (set before it's added).
var speech: Node
var recorder: Recorder
## "off", "" (not started), "starting", "ready", or why it isn't working.
var state := "off"
var _ptt := PushToTalk.new()
var _hearing := false


func _ready() -> void:
	recorder = Recorder.new()
	add_child(recorder)
	add_child(speech)


## Voice on (whisper started, if it isn't) or off.
func turn(on: bool) -> void:
	if not on:
		state = "off"
		if recorder.is_listening():
			recorder.stop()
		return
	if state in ["ready", "starting"]:
		return
	state = "starting"
	var warm: Dictionary = await speech.warm_up()
	if state != "starting":
		return  # turned off meanwhile
	state = "ready" if warm["ok"] else str(warm["error"])
	RunLog.write("speech_warm_up", {"backend": speech.describe(), "ok": warm["ok"], "error": warm["error"], "ms": warm.get("ms", 0)})


## What the options say about it now.
func note() -> String:
	match state:
		"off":
			return "Off: type what happens, or pick a suggestion."
		"ready":
			return "Hold Alt (either one), or Y / Triangle on a controller, say what happens, and let go. Listening with %s." % speech.describe()
		"starting", "":
			return "Getting %s ready..." % speech.describe()
	return "Voice isn't working: %s." % state


## An input event: push to talk pressed, let go, or spoilt. Whether it was talking.
func handle(event: InputEvent) -> bool:
	if state == "off":
		return false
	match _ptt.handle(event, Time.get_ticks_msec()):
		"start":
			_start()
			return true
		"send":
			_stop(true)
			return true
		"drop":
			_stop(false)
			return true
	return false


## The window lost the focus: whatever was being said is dropped.
func lost_focus() -> void:
	if _ptt.reset() == "drop":
		_stop(false)


func _start() -> void:
	if _hearing:
		said.emit("Still hearing the last one: a moment.")
		return
	if state != "ready":
		said.emit("Voice isn't ready (%s): type it instead. Esc for options." % ("still starting" if state == "starting" else state))
		return
	recorder.start()
	said.emit("Listening... let go to send.")


func _stop(send: bool) -> void:
	if not recorder.is_listening():
		return
	var seconds := recorder.seconds()
	var wav := recorder.stop()
	var loudest := recorder.peak()
	if not send:
		said.emit("Not sent: hold Alt and say it again.")
		RunLog.write("heard", {"dropped": true, "seconds": seconds, "peak": loudest})
		return
	var file := FileAccess.open(LAST_RECORDING, FileAccess.WRITE)
	if file != null:
		file.store_buffer(wav)
	if loudest < 0.001 and not speech is FakeSpeech:
		said.emit("The microphone gave nothing: check it's the default recording device in Windows' sound settings.")
		RunLog.write("heard", {"silent": true, "seconds": seconds, "peak": loudest})
		return
	await hear(wav, seconds, loudest)


## Words from a recording, handed on with `heard`.
func hear(wav: PackedByteArray, seconds := 0.0, loudest := 0.0) -> void:
	_hearing = true
	said.emit("Hearing...")
	var got: Dictionary = await speech.transcribe(wav)
	_hearing = false
	RunLog.write("heard", {"backend": speech.describe(), "ok": got["ok"], "text": got["text"], "error": got["error"], "ms": got["ms"], "seconds": seconds, "peak": loudest})
	if not got["ok"]:
		said.emit("Couldn't hear that (%s): say it again, or type it." % got["error"])
	elif str(got["text"]) == "":
		said.emit("No words heard: hold Alt and say it again.")
	else:
		heard.emit(str(got["text"]))
