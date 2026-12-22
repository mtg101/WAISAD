extends PanelContainer
# gdlint: disable=max-line-length
## The story so far, above the box (scene_game.gd): the last few narrations, newest at the bottom,
## each with what came of it in a few words ("stopped at the mill: 120 m, 6 things", "still
## travelling", "back at the inn", "put right by our reader: still travelling"). The game tells it:
## `said` on sending, `made` once read, `put_right` when a second look changes it.

const Language = preload("res://scripts/narration/language.gd")
const Backing = preload("res://scripts/util/backing.gd")

## How many narrations are shown.
const SHOWN := 5

## [{"said", "made", "kind"}]: every narration this play; kind is "" while it's read, then
## "journey" (still travelling), "arrive" (stopped somewhere it wasn't), "visit" (stopped again
## where it was) or "failed".
var entries: Array = []
## The lines, on a dark backing (hidden till there's a narration).
var column := VBoxContainer.new()


func _ready() -> void:
	Backing.on(self)
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	visible = false


func said(text: String) -> void:
	entries.append({"said": text, "made": "being read...", "kind": ""})
	_show()


## What came of a narration: the answer (empty: not understood), and where the traveller was before it.
func made(text: String, answer: Dictionary, where_before: String) -> void:
	var entry := _of(text)
	if entry.is_empty():
		return
	entry["made"] = made_of(answer)
	entry["kind"] = kind_of(answer, where_before)
	_show()


func put_right(text: String, answer: Dictionary) -> void:
	var entry := _of(text)
	if entry.is_empty():
		return
	entry["made"] = "put right by our reader: %s" % made_of(answer)
	_show()


## The newest entry for a narration still being read or the newest with its words.
func _of(text: String) -> Dictionary:
	for i in range(entries.size() - 1, -1, -1):
		if entries[i]["said"] == text:
			return entries[i]
	return {}


## What came of a narration, in a few words.
static func made_of(answer: Dictionary) -> String:
	if answer.is_empty():
		return "not caught: say it another way"
	var place := str(answer.get("place", "")).strip_edges()
	var bits := []
	if answer.has("back_to"):
		bits.append("back at %s" % str(answer["back_to"]))
	elif Language.stops(answer):
		bits.append("stopped" + (" at %s" % place if place != "" else ""))
	else:
		bits.append("still travelling")
	var metres := 0.0
	for stretch in answer.get("stretches", []) if answer.get("stretches", []) is Array else []:
		metres += float(stretch.get("length_m", 0.0)) if stretch is Dictionary else 0.0
	var things: int = (answer.get("things", []) as Array).size() if answer.get("things", []) is Array else 0
	var more := []
	if metres >= 1.0:
		more.append("%d m" % int(metres))
	if things > 0:
		more.append("%d thing%s" % [things, "" if things == 1 else "s"])
	return bits[0] + (": " + ", ".join(PackedStringArray(more)) if not more.is_empty() else "")


static func kind_of(answer: Dictionary, where_before: String) -> String:
	if answer.is_empty():
		return "failed"
	if not Language.stops(answer):
		return "journey"
	var place := str(answer.get("place", "")).strip_edges().to_lower()
	return "visit" if place == "" or place == where_before.strip_edges().to_lower() else "arrive"


func _show() -> void:
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	var shown := entries.slice(-SHOWN)
	visible = not shown.is_empty()
	for i in shown.size():
		var newest := i == shown.size() - 1
		var line := Label.new()
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.text = "“%s”  —  %s" % [shown[i]["said"], shown[i]["made"]]
		line.add_theme_font_size_override("font_size", 15)
		line.add_theme_color_override("font_color", Color(1, 1, 1, 0.9 if newest else 0.45 + 0.1 * i))
		line.add_theme_color_override("font_outline_color", Color.BLACK)
		line.add_theme_constant_override("outline_size", 5)
		column.add_child(line)
