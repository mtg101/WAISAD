extends GdUnitTestSuite
## The Esc menu (OptionsPanel), laid out as a game's pause menu: the pause page's four buttons, the
## options on their own page in groups, and the pad moving through them, changing and pressing.

const OptionsPanel = preload("res://scripts/game/options_panel.gd")


func _built() -> Dictionary:
	var layer: CanvasLayer = auto_free(CanvasLayer.new())
	add_child(layer)
	var built := OptionsPanel.build(layer, func(_mode: String) -> void: pass)
	OptionsPanel.toggle(built["sound"], "Quiet behind other windows", true, func(_on: bool) -> void: pass)
	OptionsPanel.volume_row(built["sound"], 1.0, func(_loud: float) -> void: pass, "Music")
	built["panel"].visible = true
	OptionsPanel.opened(built)
	return built


func _pad(built: Dictionary, button: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = button
	press.pressed = true
	built["panel"]._input(press)


func test_the_pause_page_has_a_games_four_buttons() -> void:
	var built := _built()
	var words := OptionsPanel.choosable(built["menu"]).map(func(b: Button) -> String: return b.text)
	assert_array(words).is_equal(["Resume", "Options", "Back to the journeys", "Save and quit"])
	assert_bool(built["page"].visible).is_false()
	assert_str(built["title"].text).is_equal("Paused")


func test_the_pad_opens_the_options_changes_them_and_goes_back() -> void:
	var built := _built()
	await get_tree().process_frame  # (the chosen button is focused a frame later)
	assert_object(get_viewport().gui_get_focus_owner()).is_same(built["resume"])
	_pad(built, JOY_BUTTON_DPAD_DOWN)
	assert_object(get_viewport().gui_get_focus_owner()).is_same(built["options"])
	_pad(built, JOY_BUTTON_A)
	await get_tree().process_frame
	assert_bool(built["page"].visible).is_true()
	assert_str(built["title"].text).is_equal("Options")
	var all := OptionsPanel.choosable(built["page"])
	var slider: HSlider = all.filter(func(c: Control) -> bool: return c is HSlider)[0]
	slider.grab_focus()
	_pad(built, JOY_BUTTON_DPAD_RIGHT)
	assert_float(slider.value).is_equal_approx(1.2, 0.001)  # right turns it up
	var switch: CheckButton = all.filter(func(c: Control) -> bool: return c is CheckButton)[0]
	switch.grab_focus()
	_pad(built, JOY_BUTTON_A)
	assert_bool(switch.button_pressed).is_false()  # A flips a switch
	assert_object(all[-1]).is_same(built["back"])
	_pad(built, JOY_BUTTON_B)
	assert_bool(built["page"].visible).is_false()  # B: back to the pause page
	assert_bool(built["menu"].visible).is_true()
