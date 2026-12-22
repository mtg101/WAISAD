extends RefCounted
## How smoothly the game's drawing (golden rule 7: measure, don't guess): the frame rate and the
## slowest frames, shown on the progress line and logged every EVERY seconds (`frames`: frames a
## second, the slowest frame and how many took over a 30th of a second), so a stutter in a
## playtest can be matched in the log with what was being made or drawn then. With them, what the
## drawing costs (the frame rate at 23, 21 Dec: the made shapes' weight or the card being shared?):
## the most draw calls, triangles and things drawn in a frame, and the mean milliseconds a frame takes
## to draw on the processor and on the card (`cpu_ms`, `gpu_ms`: the card's time as Godot measures
## it, so a card busy with painting shows as frames slow while gpu_ms stays low).
##
##   frames.tick(delta)    # each frame (SceneDash); logs when EVERY seconds have gone
##   frames.text()         # "60 fps, slowest 18 ms"
##   frames.shown(parent)  # the frame rate at the top left of the game's screen, as it is now; capped at MOST_FPS

const RunLog = preload("res://scripts/util/run_log.gd")

const EVERY := 10.0
## The most frames a second drawn (Russell, 21 Dec): uncapped, the game drew 120 to 140, taking about three
## quarters of the card's time, and TRELLIS.2 took 50 to 130 s a thing against 23 to 40 alone; 60 is still
## smooth and hands about half the card's drawing time back to the makers and the storyteller.
const MOST_FPS := 60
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
var _viewport := RID()
var _draws := 0
var _triangles := 0
var _drawn := 0
var _cpu_ms := 0.0
var _gpu_ms := 0.0


## One frame drawn, `delta` seconds after the last; true when a span's just been logged.
func tick(delta: float) -> bool:
	_frames += 1
	_time += delta
	_worst = maxf(_worst, delta)
	if delta > SLOW:
		_slow += 1
	_draws = maxi(_draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	_triangles = maxi(_triangles, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	_drawn = maxi(_drawn, int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
	if _viewport.is_valid():
		_cpu_ms += RenderingServer.viewport_get_measured_render_time_cpu(_viewport) + RenderingServer.get_frame_setup_time_cpu()
		_gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(_viewport)
	if _label != null and is_instance_valid(_label):
		_label.text = "%d fps" % Engine.get_frames_per_second()
	if _time < EVERY:
		return false
	fps = _frames / _time
	slowest_ms = _worst * 1000.0
	RunLog.write("frames", {"fps": snappedf(fps, 0.1), "slowest_ms": snappedf(slowest_ms, 0.1), "slow": _slow, "frames": _frames,
		"draws": _draws, "triangles": _triangles, "drawn": _drawn,
		"cpu_ms": snappedf(_cpu_ms / _frames, 0.01), "gpu_ms": snappedf(_gpu_ms / _frames, 0.01)})
	_draws = 0
	_triangles = 0
	_drawn = 0
	_cpu_ms = 0.0
	_gpu_ms = 0.0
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
	if DisplayServer.get_name() != "headless":
		Engine.max_fps = MOST_FPS  # played, not the headless tests
	_viewport = parent.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_viewport, true)
	var layer := CanvasLayer.new()
	layer.layer = 4
	_label = preload("res://scripts/util/backing.gd").on(Label.new())
	_label.position = Vector2(10, 8)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_label)
	parent.add_child(layer)
