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


## The storyteller's voice row, waiting (greyed) until fill_voices has Kokoro's voices; picking one calls on_pick(id).
static func voice_row(column: VBoxContainer, on_pick: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var words := label(16, Color(0.92, 0.92, 0.9))
	words.text = "Storyteller's voice"
	words.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(words)
	var pick := OptionButton.new()
	pick.add_theme_font_size_override("font_size", 16)
	pick.add_item("(ready once the voice has started)")
	pick.disabled = true
	pick.item_selected.connect(func(i: int) -> void: on_pick.call(str(pick.get_item_metadata(i))))
	row.add_child(pick)
	column.add_child(row)
	column.move_child(row, column.get_child_count() - 2)  # above the line on closing
	return pick


## An option that's on or off; on_toggled(on) when it's changed.
static func toggle(column: VBoxContainer, words: String, on: bool, on_toggled: Callable) -> CheckButton:
	var check := CheckButton.new()
	check.text = words
	check.add_theme_font_size_override("font_size", 16)
	check.button_pressed = on
	check.toggled.connect(func(now: bool) -> void: on_toggled.call(now))
	column.add_child(check)
	column.move_child(check, column.get_child_count() - 2)  # above the line on closing
	return check


## A button in the options; on_press() when it's pressed.
static func button(column: VBoxContainer, words: String, on_press: Callable) -> Button:
	var made := Button.new()
	made.text = words
	made.add_theme_font_size_override("font_size", 16)
	made.pressed.connect(func() -> void: on_press.call())
	column.add_child(made)
	column.move_child(made, column.get_child_count() - 2)  # above the line on closing
	return made


## The storyteller's volume: a slider from silent to twice as loud (1 as made); on_change(loudness) as it moves.
static func volume_row(column: VBoxContainer, now: float, on_change: Callable, called := "Storyteller's volume") -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var words := label(16, Color(0.92, 0.92, 0.9))
	words.text = called
	words.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(words)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 2.0
	slider.step = 0.1
	slider.value = now
	slider.custom_minimum_size = Vector2(260, 0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(loud: float) -> void: on_change.call(loud))
	row.add_child(slider)
	column.add_child(row)
	column.move_child(row, column.get_child_count() - 2)  # above the line on closing
	return slider


## Fills the voice row once, from the voices the speaker found ("bf_emma" shown as "Emma (British woman)"); now "" is the server's own.
static func fill_voices(pick: OptionButton, voices: Array, now: String) -> void:
	if not pick.disabled or voices.is_empty():
		return
	pick.clear()
	for id in voices:
		pick.add_item(voice_label(str(id)))
		pick.set_item_metadata(pick.item_count - 1, str(id))
		if str(id) == (now if now != "" else "bm_fable"):
			pick.select(pick.item_count - 1)
	pick.disabled = false


## A Kokoro voice's id said plainly: "a"/"b" American/British, "f"/"m" woman/man, then the name.
static func voice_label(id: String) -> String:
	var accent := "American" if id.begins_with("a") else "British"
	var who := "woman" if id.substr(1, 1) == "f" else "man"
	return "%s (%s %s)" % [id.get_slice("_", 1).capitalize(), accent, who]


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
