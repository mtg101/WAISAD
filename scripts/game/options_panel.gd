extends RefCounted
# gdlint: disable=max-line-length
## The game's Esc menu, laid out as a game's pause menu (Russell, 20 Dec): "Paused", then Resume,
## Options, Back to the journeys, Save and quit; Options on a page of its own, in groups (Sound,
## Voice, Making) with Back; the keys and the pad at the foot. The pad and keys are handled by the
## menu itself (up and down move, left and right change a slider or a choice, A or Enter presses, B
## goes back), as Godot's own focus moving missed the pad on the journey list. Built here, kept by
## the game; what's in each group is added by whoever owns it (the game, the sound).
##
##   var built := OptionsPanel.build(layer, func(mode): set_voice(mode), game)
##   # {"panel", "menu", "page", "sound", "voice", "making", "choice", "note", "resume", "quit", ...}
##   OptionsPanel.opened(built)    # on Esc: the pause page, Resume chosen

const MenuStep = preload("res://scripts/util/menu_step.gd")
const Settings = preload("res://scripts/game/settings.gd")
const OptionsPanel = preload("res://scripts/game/options_panel.gd")  # (itself: what the menu class inside calls)

const RunLog = preload("res://scripts/util/run_log.gd")
## A game that hasn't ended this long after quitting is ended (save_and_quit).
const QUIT_SECONDS := 10
const WIDE := 300.0
const TITLE := Color(1.0, 0.93, 0.8)
const WORDS := Color(0.92, 0.92, 0.9)
const HEADING := Color(0.95, 0.8, 0.55)
const HELP := "Esc or Start: close.   Up and down to choose, left and right to change, A or Enter to press, B to go back.\nPlaying: the right stick looks round (click it to look ahead), the d-pad picks a suggestion, Tab or View opens the map."


## The pad and the keys while the menu's open: move between what can be chosen, change it, press it.
class Menu:
	extends Control

	var built: Dictionary
	var _stick := 0

	func _input(event: InputEvent) -> void:
		if not visible:
			return
		var step := Vector2i.ZERO
		if event is InputEventJoypadMotion:
			var pushed := Vector2i(roundi(Input.get_joy_axis(event.device, JOY_AXIS_LEFT_X) / 0.6), roundi(Input.get_joy_axis(event.device, JOY_AXIS_LEFT_Y) / 0.6)).clamp(-Vector2i.ONE, Vector2i.ONE)
			var code := pushed.x * 3 + pushed.y
			step = pushed if code != _stick else Vector2i.ZERO
			_stick = code
		elif event.is_pressed() and not event.is_echo():
			step = MenuStep.step(event)
			if _pressing(event):
				get_viewport().set_input_as_handled()
				OptionsPanel.press(get_viewport().gui_get_focus_owner())
				return
			if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				OptionsPanel.back(built)
				return
		if step != Vector2i.ZERO:
			get_viewport().set_input_as_handled()
			OptionsPanel.move(get_viewport().gui_get_focus_owner(), step, built)

	static func _pressing(event: InputEvent) -> bool:
		return (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A) or (event is InputEventKey and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])


static func build(layer: CanvasLayer, on_voice: Callable, game: Node = null) -> Dictionary:
	var panel := Menu.new()
	panel.visible = false
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.02, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(centre)
	var box := PanelContainer.new()
	var look := StyleBoxFlat.new()
	look.bg_color = Color(0.05, 0.05, 0.08, 0.94)
	look.set_corner_radius_all(10)
	look.set_content_margin_all(28)
	look.border_color = Color(1.0, 0.93, 0.8, 0.25)
	look.set_border_width_all(1)
	box.add_theme_stylebox_override("panel", look)
	centre.add_child(box)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	box.add_child(root)
	var title := label(30, TITLE)
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)
	# The pause page: the four things a game's pause menu does.
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 10)
	root.add_child(menu)
	var built := {"panel": panel, "menu": menu, "title": title}
	built["resume"] = _big(menu, "Resume", func() -> void:
		if game != null:
			game._show_options(false))
	built["options"] = _big(menu, "Options", func() -> void: show_page(built, true))
	built["journeys"] = _big(menu, "Back to the journeys", func() -> void:
		if game != null:
			game.get_tree().reload_current_scene())
	built["quit"] = _big(menu, "Save and quit", func() -> void: save_and_quit(game))
	# The options page: grouped, with Back.
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.visible = false
	root.add_child(page)
	built["page"] = page
	built["sound"] = _group(page, "Sound")
	var voice := _group(page, "Voice")
	built["voice"] = voice
	var row := _row(voice, "Voice narration")
	var choice := OptionButton.new()
	choice.add_theme_font_size_override("font_size", 16)
	choice.custom_minimum_size = Vector2(WIDE, 0)
	for item in ["Off", "Push to talk", "Always on (not yet)"]:
		choice.add_item(item)
	choice.set_item_disabled(2, true)
	choice.set_item_tooltip(2, "Coming later: knowing when you've finished speaking, without a key held, needs trying out first.")
	choice.item_selected.connect(func(i): on_voice.call(Settings.VOICE[i]))
	row.add_child(choice)
	var note := label(14, Color(0.8, 0.8, 0.77))
	voice.add_child(note)
	built["choice"] = choice
	built["note"] = note
	built["making"] = _group(page, "Making")
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	page.add_child(gap)
	built["back"] = _big(page, "Back", func() -> void: show_page(built, false))
	root.add_child(HSeparator.new())
	var help := label(13, Color(1, 1, 1, 0.55))
	help.text = HELP
	help.custom_minimum_size = Vector2(620, 0)
	root.add_child(help)
	panel.built = built
	layer.add_child(panel)
	return built


## On Esc: the pause page, with Resume chosen.
static func opened(built: Dictionary) -> void:
	show_page(built, false)


## The options page (true) or the pause page.
static func show_page(built: Dictionary, options: bool) -> void:
	built["menu"].visible = not options
	built["page"].visible = options
	built["title"].text = "Options" if options else "Paused"
	(built["choice"] if options else built["resume"]).call_deferred("grab_focus")


## B: from the options back to the pause page; from the pause page, back to the game.
static func back(built: Dictionary) -> void:
	if built["page"].visible:
		show_page(built, false)
	else:
		built["resume"].pressed.emit()


## The journey's kept after each narration already; kept once more, then the game ends.
static func save_and_quit(game: Node) -> void:
	if game == null:
		return
	closed(game)
	game.get_tree().quit()


## Save and quit, or the window closed with X (Godot then quits by itself): the journey kept once
## more, and in play a watcher started that ends the game if it's still there QUIT_SECONDS on
## (holding the process, so never another). Once the game closed with X sat idle, not answering,
## after its own servers were stopped, somewhere in Godot's ending (21 Dec; not seen again headless).
static func closed(game: Node) -> void:
	if game.get("world") != null:
		game.world.save()
	var maker = game.get("maker")
	if maker == null or maker.fake:
		return  # tests and fake runs: nothing to watch
	RunLog.write("quitting", {"watched_s": QUIT_SECONDS})
	var watch := "$p = Get-Process -Id %d; Start-Sleep %d; if (-not $p.HasExited) { $p.Kill() }" % [OS.get_process_id(), QUIT_SECONDS]
	OS.create_process("powershell", ["-NoProfile", "-WindowStyle", "Hidden", "-Command", watch], false)


## A or Enter on what's chosen: a button pressed, a switch flipped, a choice moved on.
static func press(chosen: Control) -> void:
	if chosen is OptionButton:
		_next_choice(chosen, 1)
	elif chosen is BaseButton and not (chosen as BaseButton).disabled:
		if (chosen as BaseButton).toggle_mode:
			(chosen as BaseButton).button_pressed = not (chosen as BaseButton).button_pressed
		else:
			(chosen as BaseButton).pressed.emit()


## Up and down move to the next thing that can be chosen on the page shown; left and right change it.
static func move(chosen: Control, step: Vector2i, built: Dictionary) -> void:
	var shown: Control = built["page"] if built["page"].visible else built["menu"]
	if chosen == null or not shown.is_ancestor_of(chosen):
		(built["choice"] if built["page"].visible else built["resume"]).grab_focus()
		return
	if step.y != 0:
		var all := choosable(shown)
		var at := all.find(chosen)
		all[clampi(at + step.y, 0, all.size() - 1)].grab_focus()
	elif chosen is Range:
		(chosen as Range).value += (chosen as Range).step * 2.0 * step.x
	elif chosen is OptionButton:
		_next_choice(chosen, step.x)


## What can be chosen on a page, top to bottom.
static func choosable(page: Control) -> Array:
	var out := []
	for child in page.find_children("*", "Control", true, false):
		var c := child as Control
		if c.focus_mode != Control.FOCUS_NONE and c.is_visible_in_tree() and not (c is BaseButton and (c as BaseButton).disabled):
			out.append(c)
	return out


static func _next_choice(pick: OptionButton, by: int) -> void:
	if pick.disabled or pick.item_count == 0:
		return
	var i := pick.selected
	for _try in pick.item_count:
		i = posmod(i + by, pick.item_count)
		if not pick.is_item_disabled(i):
			break
	if i != pick.selected:
		pick.select(i)
		pick.item_selected.emit(i)


## The storyteller's voice row, waiting (greyed) until fill_voices has Kokoro's voices; picking one calls on_pick(id).
static func voice_row(column: VBoxContainer, on_pick: Callable) -> OptionButton:
	var row := _row(column, "Storyteller's voice")
	var pick := OptionButton.new()
	pick.add_theme_font_size_override("font_size", 16)
	pick.custom_minimum_size = Vector2(WIDE, 0)
	pick.add_item("(ready once the voice has started)")
	pick.disabled = true
	pick.item_selected.connect(func(i: int) -> void: on_pick.call(str(pick.get_item_metadata(i))))
	row.add_child(pick)
	return pick


## An option that's on or off, its words on the left and its switch on the right; on_toggled(on) when it's changed.
static func toggle(column: VBoxContainer, words: String, on: bool, on_toggled: Callable) -> CheckButton:
	var row := _row(column, words)
	var check := CheckButton.new()
	check.button_pressed = on
	check.toggled.connect(func(now: bool) -> void: on_toggled.call(now))
	row.add_child(check)
	return check


## A button in a group; on_press() when it's pressed.
static func button(column: VBoxContainer, words: String, on_press: Callable) -> Button:
	var made := Button.new()
	made.text = words
	made.add_theme_font_size_override("font_size", 16)
	made.pressed.connect(func() -> void: on_press.call())
	column.add_child(made)
	return made


## A volume: a slider from silent to twice as loud (1 as made); on_change(loudness) as it moves.
static func volume_row(column: VBoxContainer, now: float, on_change: Callable, called := "Storyteller's volume") -> HSlider:
	var row := _row(column, called)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 2.0
	slider.step = 0.1
	slider.value = now
	slider.custom_minimum_size = Vector2(WIDE, 0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(loud: float) -> void: on_change.call(loud))
	row.add_child(slider)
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


## One of the pause page's big buttons.
static func _big(column: VBoxContainer, words: String, on_press: Callable) -> Button:
	var made := button(column, words, on_press)
	made.add_theme_font_size_override("font_size", 20)
	made.custom_minimum_size = Vector2(360, 46)
	made.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return made


## A group on the options page: its heading, and the column its rows go in.
static func _group(page: VBoxContainer, heading: String) -> VBoxContainer:
	var head := label(17, HEADING)
	head.text = heading.to_upper()
	page.add_child(head)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	page.add_child(column)
	return column


## A row in a group: its words on the left, what changes it added on the right.
static func _row(column: VBoxContainer, words: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var said := label(16, WORDS)
	said.text = words
	said.custom_minimum_size = Vector2(320, 0)
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(said)
	column.add_child(row)
	return row
