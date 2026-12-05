extends Control
# gdlint: disable=max-line-length
## Lines over time (the graphics card's memory, the frame rate), for the dashboard: 2 px lines on
## one axis, a recessive grid, reference lines (the 10 GB budget), a legend and the last value
## labelled for two or more series, and a crosshair with every series' value under the mouse.
##
##   chart.set_data({"used": [[at_ms, value], ...]}, {"used": colour}, func(v): return "%.1f GB" % v)

const DashStyle = preload("res://scripts/dash/dash_style.gd")

const PAD := {"left": 62, "right": 12, "top": 30, "bottom": 24}

var title := ""
## {series: [[at_ms, value], ...]}, in the legend's order.
var series := {}
var colours := {}
var format := func(v: float) -> String: return str(snappedf(v, 0.1))
## Lines across: [{"value", "label"}].
var references: Array = []
## The axis's top, if fixed (the card's size); else from the data.
var fixed_top := -1.0
var _mouse := -1.0


func _ready() -> void:
	custom_minimum_size = Vector2(320, 190)
	tooltip_text = " "
	mouse_exited.connect(func():
		_mouse = -1.0
		queue_redraw())


func set_data(new_series: Dictionary, new_colours: Dictionary, new_format: Callable) -> void:
	series = new_series
	colours = new_colours
	format = new_format
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = (event as InputEventMouseMotion).position.x
		queue_redraw()


func _get_tooltip(at: Vector2) -> String:
	var span := _span()
	if span.is_empty():
		return ""
	var when := _time_at(at.x, span)
	var out := ["%s ago" % DashStyle.ms(Time.get_ticks_msec() - when)]
	for key in series.keys():
		var point := _nearest(series[key], when)
		if not point.is_empty():
			out.append("%s: %s" % [key, format.call(float(point[1]))])
	return "\n".join(PackedStringArray(out))


func _plot() -> Rect2:
	return Rect2(PAD["left"], PAD["top"], size.x - PAD["left"] - PAD["right"], size.y - PAD["top"] - PAD["bottom"])


## [first ms, last ms], or [] with no data.
func _span() -> Array:
	var first := INF
	var last := -INF
	for key in series.keys():
		for point in series[key]:
			first = minf(first, float(point[0]))
			last = maxf(last, float(point[0]))
	if first == INF:
		return []
	return [first, maxf(last, first + 1000.0)]


func _top() -> float:
	if fixed_top > 0:
		return fixed_top
	var most := 0.0
	for key in series.keys():
		for point in series[key]:
			most = maxf(most, float(point[1]))
	for reference in references:
		most = maxf(most, float(reference["value"]))
	return DashStyle.nice_top(most)


func _time_at(x: float, span: Array) -> float:
	var plot := _plot()
	return lerpf(span[0], span[1], clampf((x - plot.position.x) / plot.size.x, 0.0, 1.0))


static func _nearest(points: Array, when: float) -> Array:
	var best: Array = []
	for point in points:
		if best.is_empty() or absf(float(point[0]) - when) < absf(float(best[0]) - when):
			best = point
	return best


func _draw() -> void:
	var font := DashStyle.font()
	draw_rect(Rect2(Vector2.ZERO, size), DashStyle.PANEL)
	draw_string(font, Vector2(10, 18), title, HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.FONT_SIZE, DashStyle.TEXT)
	var plot := _plot()
	var top := _top()
	for k in 5:
		var y := plot.end.y - plot.size.y * k / 4.0
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), DashStyle.GRID if k > 0 else DashStyle.AXIS, 1.0)
		draw_string(font, Vector2(4, y + 4), format.call(top * k / 4.0), HORIZONTAL_ALIGNMENT_LEFT, PAD["left"] - 8, DashStyle.SMALL, DashStyle.TEXT_QUIET)
	var span := _span()
	if span.is_empty():
		draw_string(font, plot.get_center() - Vector2(40, 0), "Nothing yet", HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.FONT_SIZE, DashStyle.TEXT_QUIET)
		return
	var to_point := func(point: Array) -> Vector2:
		return Vector2(plot.position.x + plot.size.x * (float(point[0]) - span[0]) / (span[1] - span[0]), plot.end.y - plot.size.y * clampf(float(point[1]) / top, 0.0, 1.0))
	for reference in references:
		var y := plot.end.y - plot.size.y * float(reference["value"]) / top
		draw_dashed_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), DashStyle.TEXT_QUIET, 1.0, 4.0)
		draw_string(font, Vector2(plot.position.x + 4, y - 4), str(reference["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.SMALL, DashStyle.TEXT_QUIET)
	var labelled := series.size() >= 2
	var x_legend := size.x - 12.0
	var names := series.keys()
	for key in names:
		var points: Array = series[key]
		if points.is_empty():
			continue
		var drawn := PackedVector2Array(points.map(to_point))
		if drawn.size() >= 2:
			draw_polyline(drawn, colours.get(key, DashStyle.SERIES[0]), 2.0, true)
		if labelled:
			draw_string(font, drawn[-1] + Vector2(-80, -6), format.call(float(points[-1][1])), HORIZONTAL_ALIGNMENT_RIGHT, 76, DashStyle.SMALL, DashStyle.TEXT)
	if labelled:
		var reversed := names.duplicate()
		reversed.reverse()
		for key in reversed:
			var width := font.get_string_size(str(key), HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.SMALL).x
			x_legend -= width
			draw_string(font, Vector2(x_legend, 18), str(key), HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.SMALL, DashStyle.TEXT_QUIET)
			x_legend -= 14
			draw_rect(Rect2(x_legend, 12, 10, 3), colours.get(key, DashStyle.SERIES[0]))
			x_legend -= 12
	if _mouse >= plot.position.x and _mouse <= plot.end.x:
		draw_line(Vector2(_mouse, plot.position.y), Vector2(_mouse, plot.end.y), DashStyle.TEXT_QUIET, 1.0)
		var when := _time_at(_mouse, span)
		for key in names:
			var point := _nearest(series[key], when)
			if not point.is_empty():
				var at: Vector2 = to_point.call(point)
				draw_circle(at, 5.0, DashStyle.PANEL)
				draw_circle(at, 4.0, colours.get(key, DashStyle.SERIES[0]))
	draw_string(font, Vector2(plot.position.x, plot.end.y + 16), DashStyle.ms(Time.get_ticks_msec() - span[0]) + " ago", HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.SMALL, DashStyle.TEXT_QUIET)
	draw_string(font, Vector2(plot.end.x - 60, plot.end.y + 16), "now", HORIZONTAL_ALIGNMENT_RIGHT, 60, DashStyle.SMALL, DashStyle.TEXT_QUIET)
