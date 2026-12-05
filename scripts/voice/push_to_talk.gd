extends RefCounted
# gdlint: disable=max-line-length
## Push to talk: hold Alt (either one) or a controller's top face button (Y on Xbox, Triangle on
## PlayStation: one button to Godot), speak, let go. Space and Ctrl are left for typing.
##
## Alt with another key isn't talking: Alt+Tab, Alt+F4, and AltGr (which Windows sends as Ctrl
## and Alt together, for é and €) drop the recording. So does a tap too short to say anything in.
##
##   match ptt.handle(event, Time.get_ticks_msec()):
##       "start": listen       "send": hear what was said       "drop": throw it away

## Shorter than this is a tap, not talking (milliseconds).
const SHORTEST_MS := 300

## What's held down: "" (nothing), "key" (Alt) or "pad" (the controller's button).
var holding := ""
## When it was pressed (milliseconds).
var since := 0
## Another key was pressed with it: let go and nothing's sent.
var spoiled := false


## What an input event means: "start", "send", "drop" or "" (nothing to do with talking).
func handle(event: InputEvent, now: int) -> String:
	if event is InputEventKey:
		return _key(event as InputEventKey, now)
	if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_Y:
		if event.pressed and holding == "":
			return _press("pad", now)
		if not event.pressed and holding == "pad":
			return _let_go(now)
	return ""


func _key(key: InputEventKey, now: int) -> String:
	if key.echo:
		return ""
	var alt := key.keycode == KEY_ALT
	if alt and key.pressed and holding == "":
		var with_another := key.ctrl_pressed or key.shift_pressed or key.meta_pressed
		return "" if with_another else _press("key", now)
	if alt and not key.pressed and holding == "key":
		return _let_go(now)
	if key.pressed and holding == "key" and not spoiled:
		spoiled = true
		return "drop"
	return ""


## Lost hold of it (the window lost focus, say): whatever was being said is dropped.
func reset() -> String:
	var was := holding != "" and not spoiled
	holding = ""
	spoiled = false
	return "drop" if was else ""


func _press(source: String, now: int) -> String:
	holding = source
	since = now
	spoiled = false
	return "start"


func _let_go(now: int) -> String:
	var was_spoiled := spoiled
	holding = ""
	spoiled = false
	if was_spoiled:
		return ""
	return "send" if now - since >= SHORTEST_MS else "drop"
