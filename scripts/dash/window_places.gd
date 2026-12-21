extends RefCounted
## Where the game's window and the dashboard's go: two ordinary windows, the game 1920×1080
## landscape and the dashboard 1080×1920 portrait, each with its title bar on screen to move it
## by; the dashboard on another screen if there is one, else beside the game. Both are remembered
## (the settings' "windows" section) once moved or resized, and put back next time. Sizes are cut
## down to fit the screen they're on.

const GAME := Vector2i(1920, 1080)
const DASHBOARD := Vector2i(1080, 1920)
## Room for a title bar above a window's position (which is its inside's top-left).
const TITLE_BAR := 32
const HALF_BAR := 16


## The game's window: as it was left, or 1920×1080 in the middle of its screen.
static func place_game(game: Window, settings: ConfigFile) -> void:
	game.mode = Window.MODE_WINDOWED
	var saved = settings.get_value("windows", "game") if settings.has_section_key("windows", "game") else null
	if saved is Rect2i and _on_a_screen(saved):
		game.size = saved.size
		game.position = saved.position
		return
	var area := DisplayServer.screen_get_usable_rect(game.current_screen)
	game.size = _fit(GAME, area)
	game.position = area.position + Vector2i(Vector2(area.size - game.size) * 0.5) + Vector2i(0, HALF_BAR)


## The dashboard: as it was left, else on another screen, else beside the game (or over its
## right-hand side if there's no room).
static func place_dashboard(dash: Window, game: Window, settings: ConfigFile) -> void:
	var saved = settings.get_value("windows", "dashboard") if settings.has_section_key("windows", "dashboard") else null
	if saved is Rect2i and _on_a_screen(saved):
		dash.size = saved.size
		dash.position = saved.position
		return
	var screens := DisplayServer.get_screen_count()
	if screens > 1:
		var other := (game.current_screen + 1) % screens
		var there := DisplayServer.screen_get_usable_rect(other)
		dash.size = _fit(DASHBOARD, there)
		dash.position = there.position + Vector2i(0, TITLE_BAR)
		return
	var area := DisplayServer.screen_get_usable_rect(game.current_screen)
	dash.size = _fit(DASHBOARD, area)
	var right := game.position.x + game.size.x + 8
	var x := right if right + dash.size.x <= area.end.x else area.end.x - dash.size.x
	dash.position = Vector2i(x, area.position.y + TITLE_BAR)


## Keeps where both windows are, for next time.
static func remember(game: Window, dash: Window, settings: ConfigFile) -> void:
	if game.mode == Window.MODE_WINDOWED:
		settings.set_value("windows", "game", Rect2i(game.position, game.size))
	if dash != null and dash.visible:
		settings.set_value("windows", "dashboard", Rect2i(dash.position, dash.size))


static func _fit(wanted: Vector2i, area: Rect2i) -> Vector2i:
	return Vector2i(mini(wanted.x, area.size.x), mini(wanted.y, area.size.y - TITLE_BAR))


## Whether a saved window's title bar is still on a screen (screens change).
static func _on_a_screen(rect: Rect2i) -> bool:
	for screen in DisplayServer.get_screen_count():
		var area := DisplayServer.screen_get_usable_rect(screen)
		if area.has_point(rect.position + Vector2i(40, -HALF_BAR)):
			return true
	return false
