extends RefCounted
## How smoothly the game's drawing (golden rule 7: measure, don't guess): the frame rate and the
## slowest frames, shown on the progress line and logged every EVERY seconds (`frames`: frames a
## second, the slowest frame and how many took over a 30th of a second), so a stutter in a
## playtest can be matched in the log with what was being made or drawn then.
##
##   frames.tick(delta)    # each frame (SceneDash); logs when EVERY seconds have gone
##   frames.text()         # "60 fps, slowest 18 ms"
##   frames.shown(parent)  # the frame rate at the top left of the game's screen, as it is now

const RunLog = preload("res://scripts/util/run_log.gd")

const EVERY := 10.0
## A frame slower than this (seconds) is a stutter: under 30 frames a second.
const SLOW := 1.0 / 30.0

## The last span's frames a second and slowest frame (ms), as shown.
var fps := 0.0
var slowest_ms := 0.0
var _frames := 0
var _time := 0.0
var _worst := 0.0
var _slow := 0
var _label: Label


## One frame drawn, `delta` seconds after the last; true when a span's just been logged.
func tick(delta: float) -> bool:
	_frames += 1
	_time += delta
	_worst = maxf(_worst, delta)
	if delta > SLOW:
		_slow += 1
	if _label != null and is_instance_valid(_label):
		_label.text = "%d fps" % Engine.get_frames_per_second()
	if _time < EVERY:
		return false
	fps = _frames / _time
	slowest_ms = _worst * 1000.0
	RunLog.write("frames", {"fps": snappedf(fps, 0.1), "slowest_ms": snappedf(slowest_ms, 0.1), "slow": _slow, "frames": _frames})
	_frames = 0
	_time = 0.0
	_worst = 0.0
	_slow = 0
	return true


func text() -> String:
	if fps == 0.0:
		return "measuring the frame rate"
	return "%d fps, slowest %d ms" % [roundi(fps), roundi(slowest_ms)]


## The frame rate at the top left of the game's screen (Russell, 20 Dec), over everything else.
func shown(parent: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	_label = Label.new()
	_label.position = Vector2(10, 6)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_label)
	parent.add_child(layer)
