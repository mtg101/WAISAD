extends RefCounted
## The dark backing behind words over the scene (the suggestions' own), so they read whatever's
## behind them: a panel's "panel" style or a label's "normal" one.
##
##   Backing.on(label_or_panel)   # returns it, backed

const COLOUR := Color(0.05, 0.05, 0.08, 0.55)


static func style() -> StyleBoxFlat:
	var made := StyleBoxFlat.new()
	made.bg_color = COLOUR
	made.set_corner_radius_all(6)
	made.set_content_margin_all(10)
	return made


static func on(control: Control) -> Control:
	control.add_theme_stylebox_override("normal" if control is Label else "panel", style())
	return control
