extends Control
# gdlint: disable=max-line-length
## Stacked bars, one per item (a narration, a shape try), each made of coloured segments, on one
## axis, for the dashboard. Thin bars with a rounded top, a 2 px gap between segments, a
## recessive grid, a legend for two or more series, and a tooltip for each bar.
##
##   chart.set_data([{"label": "3", "segments": [{"series": "asking", "value": 1200}], "tip": "..."}],
##       DashStyle.STAGE_COLOURS, DashStyle.ms)

const DashStyle = preload("res://scripts/dash/dash_style.gd")

const PAD := {"left": 62, "right": 12, "top": 30, "bottom": 24}
const GAP := 2.0

var title := ""
## [{"label", "segments": [{"series", "value"}], "tip"}]
var bars: Array = []
## {series: Color}, in the legend's order.
var colours := {}
## Formats a value for the axis and tooltips.
var format := func(v: float) -> String: return str(int(v))
## A line across at this value ("" label for none): {"value", "label"}.
var marker := {}
var _hover := -1


func _ready() -> void:
	custom_minimum_size = Vector2(320, 190)
	tooltip_text = " "
	mouse_exited.connect(func():
		_hover = -1
		queue_redraw())


func set_data(new_bars: Array, new_colours: Dictionary, new_format: Callable) -> void:
	bars = new_bars
	colours = new_colours
	format = new_format
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var hit := _bar_at((event as InputEventMouseMotion).position)
		if hit != _hover:
			_hover = hit
			queue_redraw()


func _get_tooltip(at: Vector2) -> String:
	var i := _bar_at(at)
	return str(bars[i].get("tip", "")) if i >= 0 else ""


func _plot() -> Rect2:
	return Rect2(PAD["left"], PAD["top"], size.x - PAD["left"] - PAD["right"], size.y - PAD["top"] - PAD["bottom"])


func _top() -> float:
	var most := 0.0
	for bar in bars:
		most = maxf(most, bar["segments"].reduce(func(sum, s): return sum + float(s["value"]), 0.0))
	if not marker.is_empty():
		most = maxf(most, float(marker["value"]))
	return DashStyle.nice_top(most)


func _slot() -> float:
	return _plot().size.x / maxf(1.0, bars.size())


func _bar_at(at: Vector2) -> int:
	var plot := _plot()
	if bars.is_empty() or at.x < plot.position.x or at.x > plot.end.x:
		return -1
	return clampi(int((at.x - plot.position.x) / _slot()), 0, bars.size() - 1)


func _draw() -> void:
	var font := DashStyle.font()
	draw_rect(Rect2(Vector2.ZERO, size), DashStyle.PANEL)
	draw_string(font, Vector2(10, 18), title, HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.FONT_SIZE, DashStyle.TEXT)
	_draw_legend(font)
	var plot := _plot()
	var top := _top()
	for k in 5:
		var y := plot.end.y - plot.size.y * k / 4.0
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), DashStyle.GRID if k > 0 else DashStyle.AXIS, 1.0)
		draw_string(font, Vector2(4, y + 4), format.call(top * k / 4.0), HORIZONTAL_ALIGNMENT_LEFT, PAD["left"] - 8, DashStyle.SMALL, DashStyle.TEXT_QUIET)
	if bars.is_empty():
		draw_string(font, plot.get_center() - Vector2(40, 0), "Nothing yet", HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.FONT_SIZE, DashStyle.TEXT_QUIET)
		return
	var slot := _slot()
	var width := clampf(slot * 0.6, 3.0, 28.0)
	var every := maxi(1, int(ceil(bars.size() * 34.0 / plot.size.x)))
	for i in bars.size():
		var x := plot.position.x + slot * (i + 0.5) - width / 2.0
		if i == _hover:
			draw_rect(Rect2(plot.position.x + slot * i, plot.position.y, slot, plot.size.y), Color(1, 1, 1, 0.05))
		var y := plot.end.y
		var segments: Array = bars[i]["segments"].filter(func(s): return float(s["value"]) > 0)
		for j in segments.size():
			var h := plot.size.y * float(segments[j]["value"]) / top
			var rect := Rect2(x, y - h, width, maxf(h - (GAP if j > 0 else 0.0), 1.0))
			var colour: Color = colours.get(segments[j]["series"], DashStyle.NEUTRAL)
			if j == segments.size() - 1 and h > 6:
				var box := StyleBoxFlat.new()
				box.bg_color = colour
				box.corner_radius_top_left = 4
				box.corner_radius_top_right = 4
				draw_style_box(box, rect)
			else:
				draw_rect(rect, colour)
			y -= h
		if i % every == 0:
			draw_string(font, Vector2(x - 6, plot.end.y + 16), str(bars[i].get("label", "")), HORIZONTAL_ALIGNMENT_CENTER, width + 12, DashStyle.SMALL, DashStyle.TEXT_QUIET)
	if not marker.is_empty():
		var my := plot.end.y - plot.size.y * float(marker["value"]) / top
		draw_dashed_line(Vector2(plot.position.x, my), Vector2(plot.end.x, my), DashStyle.TEXT_QUIET, 1.0, 4.0)
		draw_string(font, Vector2(plot.end.x - 160, my - 4), str(marker.get("label", "")), HORIZONTAL_ALIGNMENT_RIGHT, 156, DashStyle.SMALL, DashStyle.TEXT_QUIET)


func _draw_legend(font: Font) -> void:
	var used := {}
	for bar in bars:
		for s in bar["segments"]:
			if float(s["value"]) > 0:
				used[s["series"]] = true
	if used.size() < 2:
		return
	var x := size.x - 12.0
	var names := colours.keys().filter(func(n): return used.has(n))
	names.reverse()
	for series in names:
		var width := font.get_string_size(str(series), HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.SMALL).x
		x -= width
		draw_string(font, Vector2(x, 18), str(series), HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.SMALL, DashStyle.TEXT_QUIET)
		x -= 14
		draw_rect(Rect2(x, 9, 10, 10), colours[series])
		x -= 12
