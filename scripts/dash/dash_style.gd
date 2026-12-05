extends RefCounted
## The dashboard's look (dashboard.gd): a dark surface, and colours by the job they do. The
## stages' hues are the reference dark palette's, in an order checked for colour-blind readers
## where they sit side by side (the dataviz validator: every neighbouring pair clears the gates);
## waiting is grey, as it's time nothing happens. Text is never in a series colour.

const SURFACE := Color("#191919")
const PANEL := Color("#202020")
const TEXT := Color("#efefef")
const TEXT_QUIET := Color("#9c9c9c")
const GRID := Color("#2e2e2e")
const AXIS := Color("#4a4a4a")
## The stages (session.gd STAGES), as they happen: neighbours validated against each other.
const STAGE_COLOURS := {
	"hearing": Color("#0aac23"), "waiting": Color("#6b6b6b"), "asking": Color("#338ced"), "checking": Color("#e76624"),
	"building": Color("#00a888"), "riding to it": Color("#d28e05"), "revealing": Color("#e24d8b"),
}
## Series: the first slots of the categorical palette (dark steps).
const SERIES := [Color("#338ced"), Color("#e76624"), Color("#00a888")]
## Status, always with a word or mark beside it.
const GOOD := Color("#0aac23")
const WARNING := Color("#fbb315")
const CRITICAL := Color("#dc3c3d")
const NEUTRAL := Color("#6b6b6b")
const FONT_SIZE := 13
const SMALL := 11


static func font() -> Font:
	return ThemeDB.fallback_font


## Milliseconds as people read them: "850 ms", "1.2 s", "1 min 20 s".
static func ms(value: float) -> String:
	if value < 0:
		return "-"
	if value < 1000:
		return "%d ms" % int(value)
	if value < 60000:
		return "%.1f s" % (value / 1000.0)
	return "%d min %d s" % [int(value / 60000), int(fmod(value, 60000) / 1000)]


## A tidy top for an axis: 1, 2 or 5 times a power of ten, at or above the value.
static func nice_top(value: float) -> float:
	if value <= 0:
		return 1.0
	var power := pow(10.0, floor(log(value) / log(10.0)))
	for step in [1.0, 2.0, 5.0, 10.0]:
		if step * power >= value:
			return step * power
	return 10.0 * power
