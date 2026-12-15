extends RefCounted
# gdlint: disable=max-line-length
## The game's options (Esc): voice narration off, push to talk, or always on (not yet, so greyed
## out), with a note on how to use it and whether it's working. Built here, kept by game.gd.
##
##   var built := OptionsPanel.build(layer, func(mode): set_voice(mode))   # {"panel", "choice", "note", "column"}

const Settings = preload("res://scripts/game/settings.gd")


static func build(layer: CanvasLayer, on_voice: Callable) -> Dictionary:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(620, 0)
	panel.position = Vector2(-310, -140)
	var look := StyleBoxFlat.new()
	look.bg_color = Color(0.05, 0.05, 0.08, 0.88)
	look.set_corner_radius_all(8)
	look.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", look)
	layer.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var title := label(24, Color(1.0, 0.93, 0.8))
	title.text = "Options"
	column.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	var name_label := label(18, Color(0.92, 0.92, 0.9))
	name_label.text = "Voice narration"
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(name_label)
	var choice := OptionButton.new()
	choice.add_theme_font_size_override("font_size", 18)
	for item in ["Off", "Push to talk", "Always on (not yet)"]:
		choice.add_item(item)
	choice.set_item_disabled(2, true)
	choice.set_item_tooltip(2, "Coming later: knowing when you've finished speaking, without a key held, needs trying out first.")
	choice.item_selected.connect(func(i): on_voice.call(Settings.VOICE[i]))
	row.add_child(choice)
	var note := label(15, Color(0.85, 0.85, 0.82))
	column.add_child(note)
	var close := label(13, Color(1, 1, 1, 0.55))
	close.text = "Esc (or Start on a controller) to close. On a controller, the right stick looks round (click it to look ahead again), and the d-pad picks a suggestion."
	column.add_child(close)
	return {"panel": panel, "choice": choice, "note": note, "column": column}


## A label in the game's style: words over the world, with a shadow.
static func label(font_size: int, colour: Color) -> Label:
	var made := Label.new()
	made.autowrap_mode = TextServer.AUTOWRAP_WORD
	made.add_theme_font_size_override("font_size", font_size)
	made.add_theme_color_override("font_color", colour)
	made.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	made.add_theme_constant_override("shadow_offset_x", 1)
	made.add_theme_constant_override("shadow_offset_y", 1)
	return made
