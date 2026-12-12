extends Control
# gdlint: disable=max-line-length
## The graphics card's memory as one bar, for the dashboard's Now panel: the game's own models,
## everything else, and what's free, with a tick at the 11 GB mark, near spilling, named in a line beside
## it (never colour alone).

const DashStyle = preload("res://scripts/dash/dash_style.gd")

var _used := 0.0
var _ours := 0.0
var _budget := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(0, 30)


## Fractions of the card: used by everything, by the game's models, and the budget's mark.
func set_fill(used: float, ours: float, budget: float) -> void:
	_used = clampf(used, 0.0, 1.0)
	_ours = clampf(ours, 0.0, _used)
	_budget = budget
	queue_redraw()


func _draw() -> void:
	var font := DashStyle.font()
	var bar := Rect2(0, 4, size.x * 0.62, 14)
	draw_rect(bar, DashStyle.GRID)
	if _used <= 0.0:
		draw_string(font, Vector2(bar.end.x + 10, 16), "graphics card: not read", HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.SMALL, DashStyle.TEXT_QUIET)
		return
	var ours := bar.size.x * _ours
	draw_rect(Rect2(bar.position, Vector2(ours, bar.size.y)), DashStyle.SERIES[1])
	if _used > _ours:
		draw_rect(Rect2(bar.position.x + ours + (2.0 if ours > 0 else 0.0), bar.position.y, maxf(bar.size.x * (_used - _ours) - 2.0, 1.0), bar.size.y), DashStyle.SERIES[0])
	if _budget > 0.0:
		var x := bar.position.x + bar.size.x * _budget
		draw_line(Vector2(x, 0), Vector2(x, bar.end.y + 4), DashStyle.TEXT, 2.0)
	var legend_x := bar.end.x + 10
	draw_rect(Rect2(legend_x, 6, 10, 10), DashStyle.SERIES[1])
	draw_string(font, Vector2(legend_x + 14, 16), "the game's", HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.SMALL, DashStyle.TEXT_QUIET)
	draw_rect(Rect2(legend_x + 84, 6, 10, 10), DashStyle.SERIES[0])
	draw_string(font, Vector2(legend_x + 98, 16), "everything else", HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.SMALL, DashStyle.TEXT_QUIET)
	draw_line(Vector2(legend_x + 205, 4), Vector2(legend_x + 205, 18), DashStyle.TEXT, 2.0)
	draw_string(font, Vector2(legend_x + 211, 16), "11 GB", HORIZONTAL_ALIGNMENT_LEFT, -1, DashStyle.SMALL, DashStyle.TEXT_QUIET)
