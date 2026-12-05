extends Control
# gdlint: disable=max-line-length
## One narration's stages along a time line, for the dashboard: hearing, waiting for the card,
## asking the storyteller, checking what came back, building the place, riding to it, the reveal.
## Each stage is a bar from when it started, labelled with its time where there's room, with a
## tooltip; a legend of the stages it has.
##
##   waterfall.set_stages(Session.stages(narration))   # [{"stage", "start", "ms"}]

const DashStyle = preload("res://scripts/dash/dash_style.gd")

const PAD := {"left": 12, "right": 12, "top": 30, "bottom": 22}

var title := "Where the time went"
var stages: Array = []


func _ready() -> void:
	custom_minimum_size = Vector2(320, 120)
	tooltip_text = " "


func set_stages(new_stages: Array) -> void:
	stages = new_stages
	queue_redraw()


func _get_tooltip(at: Vector2) -> String:
	var i := _stage_at(at)
	if i < 0:
		return ""
	return "%s: %s (from %s)" % [stages[i]["stage"], DashStyle.ms(stages[i]["ms"]), DashStyle.ms(stages[i]["start"])]


func _plot() -> Rect2:
	return Rect2(PAD["left"], PAD["top"], size.x - PAD["left"] - PAD["right"], size.y - PAD["top"] - PAD["bottom"])


func _end() -> float:
	var last := 0.0
	for s in stages:
		last = maxf(last, float(s["start"]) + float(s["ms"]))
	return maxf(last, 1.0)


func _stage_at(at: Vector2) -> int:
	var plot := _plot()
	var when := (at.x - plot.position.x) / plot.size.x * _end()
	for i in stages.size():
		if when >= float(stages[i]["start"]) and when <= float(stages[i]["start"]) + float(stages[i]["ms"]):
			return i
	return -1


func _draw() -> void:
	var font := DashStyle.font()
	draw_rect(Rect2(Vector2.ZERO, size), DashStyle.PANEL)
	var plot := _plot()
	var end := _end()
	draw_string(font, Vector2(10, 18), "%s: %s" % [title, DashStyle.ms(end) if not stages.is_empty() else "-"], HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.FONT_SIZE, DashStyle.TEXT)
	if stages.is_empty():
		return
	var x_legend := size.x - 12.0
	var shown := DashStyle.STAGE_COLOURS.keys().filter(func(n): return stages.any(func(s): return s["stage"] == n))
	shown.reverse()
	for stage in shown:
		var width := font.get_string_size(str(stage), HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.SMALL).x
		x_legend -= width
		draw_string(font, Vector2(x_legend, 18), str(stage), HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.SMALL, DashStyle.TEXT_QUIET)
		x_legend -= 14
		draw_rect(Rect2(x_legend, 9, 10, 10), DashStyle.STAGE_COLOURS[stage])
		x_legend -= 12
	var height := minf(plot.size.y, 28.0)
	var y := plot.position.y + (plot.size.y - height) / 2.0
	for s in stages:
		var x := plot.position.x + plot.size.x * float(s["start"]) / end
		var width := maxf(plot.size.x * float(s["ms"]) / end - 2.0, 1.0)
		draw_rect(Rect2(x, y, width, height), DashStyle.STAGE_COLOURS.get(s["stage"], DashStyle.NEUTRAL))
		var text := DashStyle.ms(s["ms"])
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.SMALL).x + 6 < width:
			draw_string(font, Vector2(x + 3, y + height / 2.0 + 4), text, HORIZONTAL_ALIGNMENT_LEFT, width - 4, DashStyle.SMALL, DashStyle.SURFACE)
	draw_line(Vector2(plot.position.x, plot.end.y), Vector2(plot.end.x, plot.end.y), DashStyle.AXIS, 1.0)
	draw_string(font, Vector2(plot.position.x, plot.end.y + 16), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.SMALL, DashStyle.TEXT_QUIET)
	draw_string(font, Vector2(plot.end.x - 80, plot.end.y + 16), DashStyle.ms(end), HORIZONTAL_ALIGNMENT_RIGHT, 80, DashStyle.SMALL, DashStyle.TEXT_QUIET)
