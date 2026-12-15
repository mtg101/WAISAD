extends CanvasLayer
# gdlint: disable=max-line-length
## The title card while the game gets ready (the storyteller, our reader and whisper loading take
## 20 to 30 s): the title, the opening narration writing itself out a word at a time, and a quiet
## line for what's getting ready. When the first scene's drawn, the card dissolves and the world is
## there behind it: the words become the world.
##
##   intro.opening = OPENING; add_child(intro)
##   intro.doing("Getting the storyteller ready...")
##   intro.done()                                   # dissolves, then frees itself

const TITLE := "When All Is Said and Done"
## Words a second as the opening writes itself out.
const WORDS_PER_SECOND := 1.5
const DISSOLVE_SECONDS := 2.5

## The narration the journey opens with.
var opening := ""
var _cover: ColorRect
var _title: Label
var _words: Label
var _doing: Label
var _shown := 0.0
var _all: PackedStringArray
var _going := false


func _ready() -> void:
	layer = 10
	_all = opening.split(" ", false)
	_cover = ColorRect.new()
	_cover.color = Color(0.03, 0.03, 0.05)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cover)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	column.custom_minimum_size = Vector2(900, 0)
	column.position = Vector2(-450, -120)
	column.add_theme_constant_override("separation", 28)
	_cover.add_child(column)
	_title = _label(44, Color(1.0, 0.93, 0.8))
	_title.text = TITLE
	column.add_child(_title)
	_words = _label(24, Color(0.9, 0.9, 0.86))
	column.add_child(_words)
	_doing = _label(15, Color(1, 1, 1, 0.45))
	column.add_child(_doing)
	_title.modulate.a = 0.0
	create_tween().tween_property(_title, "modulate:a", 1.0, 1.5)


func _process(delta: float) -> void:
	if _going:
		return
	_shown = minf(_shown + delta * WORDS_PER_SECOND, float(_all.size()))
	_words.text = "\"%s\"" % " ".join(_all.slice(0, int(_shown))) if _shown >= 1.0 else ""


## What's being got ready, under the words.
func doing(text: String) -> void:
	if _doing != null:
		_doing.text = text


## The first scene's drawn: the opening shown whole, then the card dissolves.
func done() -> void:
	if _going:
		return
	_going = true
	_words.text = "\"%s\"" % opening
	_doing.text = ""
	var tween := create_tween()
	tween.tween_interval(0.6)
	tween.tween_property(_cover, "modulate:a", 0.0, DISSOLVE_SECONDS).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(queue_free)


static func _label(font_size: int, colour: Color) -> Label:
	var made := Label.new()
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.add_theme_font_size_override("font_size", font_size)
	made.add_theme_color_override("font_color", colour)
	return made
