extends RefCounted
## Which way a menu's focus moves for a press: the D-pad or the arrow keys (the journeys menu and
## the options both use it).
##
##   MenuStep.step(event)   # Vector2i.UP, DOWN, LEFT, RIGHT, or ZERO for anything else

## The D-pad's buttons and the arrow keys, by the way each moves.
const PAD := {JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT}
const KEYS := {KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN, KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT}


static func step(event: InputEvent) -> Vector2i:
	if event is InputEventJoypadButton:
		return PAD.get((event as InputEventJoypadButton).button_index, Vector2i.ZERO)
	if event is InputEventKey:
		return KEYS.get((event as InputEventKey).keycode, Vector2i.ZERO)
	return Vector2i.ZERO
