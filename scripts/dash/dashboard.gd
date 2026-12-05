extends Window
# gdlint: disable=max-line-length
## The testing dashboard: a window of its own beside the game (F1), built from the run log as it's
## written (session.gd). Across the top, the headline numbers; then tabs:
## - Overview: how long each narration took to understand and to arrive, stage by stage; the
##   graphics card's memory (everything, and the game's own models) against the 10 GB budget; the
##   frame rate.
## - Narrations: each one's whole chain, from what you said to what was built, with its waterfall.
## - Shapes: each thing sent to the shape-maker, what it was asked, each try and what came back.
## - Models: what was loaded, let go and waited for, and how long the start took.
## - Trail: the F1 trail, every step in plain words.
## Samples the card (nvidia-smi, off the main thread) and the frame rate every 2 s.

const Session = preload("res://scripts/dash/session.gd")
const DashStyle = preload("res://scripts/dash/dash_style.gd")
const BarChart = preload("res://scripts/dash/bar_chart.gd")
const LineChart = preload("res://scripts/dash/line_chart.gd")
const Waterfall = preload("res://scripts/dash/waterfall.gd")

const SAMPLE_SECONDS := 2.0
const BUDGET_MB := 10240
const UNDERSTANDING := ["hearing", "waiting", "asking", "checking"]
const ARRIVING := ["building", "riding to it", "revealing"]

var session := Session.new()
## The card (card.gd) to sample, and the models' manager (models.gd) for the game's share; null
## for none (the fake AI).
var card: Node
var models: Node
## The trail's lines (trail.gd), kept by the game.
var trail: Array = []
var _tiles := {}
var _understanding: BarChart
var _arriving: BarChart
var _memory: LineChart
var _frames: LineChart
var _list: ItemList
var _waterfall: Waterfall
var _chain: RichTextLabel
var _shape_list: ItemList
var _shape_tries: BarChart
var _shape_text: RichTextLabel
var _models_text: RichTextLabel
var _trail_text: RichTextLabel
var _tabs: TabContainer
var _dirty := true
var _picked := -1
var _picked_shape := -1
var _since_sample := 0.0
var _worst := 0.0
var _sampling := false


func _init() -> void:
	title = "WAISAD: testing dashboard"
	size = Vector2i(1360, 860)
	min_size = Vector2i(900, 600)
	wrap_controls = false
	close_requested.connect(hide)
	_build()


## Each run log line (RunLog.watchers).
func add(line: Dictionary) -> void:
	session.add(line)
	_dirty = true


func _process(delta: float) -> void:
	_worst = maxf(_worst, delta)
	_since_sample += delta
	if _since_sample >= SAMPLE_SECONDS:
		_since_sample = 0.0
		session.sample_frames(Engine.get_frames_per_second(), _worst * 1000.0)
		_worst = 0.0
		_sample_card()
		_dirty = true
	if _dirty and visible:
		_dirty = false
		refresh()


## Shows it on another screen if there is one, else beside the game's window, and gives the
## game back the keyboard.
func open_beside(game_window: Window) -> void:
	if DisplayServer.get_screen_count() > 1:
		current_screen = (game_window.current_screen + 1) % DisplayServer.get_screen_count()
	show()
	refresh()
	game_window.grab_focus()


## Shows everything as it stands now.
func refresh() -> void:
	_show_tiles()
	_show_overview()
	_show_narrations()
	_show_shapes()
	_show_models()
	_trail_text.text = "\n".join(PackedStringArray(trail))


func _sample_card() -> void:
	if card == null or _sampling:
		return
	_sampling = true
	var ours: int = models.game_mb() if models != null else 0
	var reading := card
	WorkerThreadPool.add_task(func():
		var mem: Dictionary = reading.memory()
		_sampled.call_deferred(mem, ours))


func _sampled(mem: Dictionary, ours: int) -> void:
	_sampling = false
	if mem.get("ok", false):
		session.sample_card(int(mem["used_mb"]), int(mem["total_mb"]), ours)
		_dirty = true


func _build() -> void:
	var back := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = DashStyle.SURFACE
	back.add_theme_stylebox_override("panel", style)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_left = 10
	page.offset_top = 10
	page.offset_right = -10
	page.offset_bottom = -10
	page.add_theme_constant_override("separation", 8)
	add_child(page)
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 8)
	page.add_child(tiles)
	for key in ["narrations", "understanding", "model", "arriving", "shapes", "card", "frames"]:
		_tiles[key] = _tile(tiles)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(_tabs)
	_build_overview()
	_build_narrations()
	_build_shapes()
	_models_text = _text("Models")
	_trail_text = _text("Trail")
	_trail_text.scroll_following = true


func _tile(row: HBoxContainer) -> Dictionary:
	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = DashStyle.PANEL
	style.set_content_margin_all(10)
	box.add_theme_stylebox_override("panel", style)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(box)
	var column := VBoxContainer.new()
	box.add_child(column)
	var caption := Label.new()
	caption.add_theme_font_size_override("font_size", DashStyle.SMALL)
	caption.add_theme_color_override("font_color", DashStyle.TEXT_QUIET)
	column.add_child(caption)
	var big := Label.new()
	big.add_theme_font_size_override("font_size", 24)
	big.add_theme_color_override("font_color", DashStyle.TEXT)
	column.add_child(big)
	var detail := Label.new()
	detail.add_theme_font_size_override("font_size", DashStyle.SMALL)
	detail.add_theme_color_override("font_color", DashStyle.TEXT_QUIET)
	column.add_child(detail)
	return {"caption": caption, "big": big, "detail": detail}


func _build_overview() -> void:
	var grid := GridContainer.new()
	grid.name = "Overview"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_tabs.add_child(grid)
	_understanding = BarChart.new()
	_understanding.title = "Understanding each narration (said to knowing what to do)"
	_arriving = BarChart.new()
	_arriving.title = "Arriving (knowing what to do to being there)"
	_memory = LineChart.new()
	_memory.title = "Graphics card memory"
	_memory.references = [{"value": BUDGET_MB / 1024.0, "label": "the game's budget, 10 GB"}]
	_frames = LineChart.new()
	_frames.title = "Frame rate"
	_frames.references = [{"value": 60.0, "label": "60 fps"}]
	for chart in [_understanding, _arriving, _memory, _frames]:
		chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_child(chart)


func _build_narrations() -> void:
	var split := HSplitContainer.new()
	split.name = "Narrations"
	_tabs.add_child(split)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(340, 0)
	_list.item_selected.connect(func(i):
		_picked = i
		_dirty = true)
	split.add_child(_list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	_waterfall = Waterfall.new()
	_waterfall.custom_minimum_size = Vector2(320, 96)
	right.add_child(_waterfall)
	_chain = _rich()
	right.add_child(_chain)


func _build_shapes() -> void:
	var split := HSplitContainer.new()
	split.name = "Shapes"
	_tabs.add_child(split)
	_shape_list = ItemList.new()
	_shape_list.custom_minimum_size = Vector2(300, 0)
	_shape_list.item_selected.connect(func(i):
		_picked_shape = i
		_dirty = true)
	split.add_child(_shape_list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	_shape_tries = BarChart.new()
	_shape_tries.title = "Every try, every shape (passed the checks or not)"
	_shape_tries.custom_minimum_size = Vector2(320, 200)
	right.add_child(_shape_tries)
	_shape_text = _rich()
	right.add_child(_shape_text)


func _rich() -> RichTextLabel:
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.selection_enabled = true
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("normal_font_size", DashStyle.FONT_SIZE)
	text.add_theme_font_size_override("bold_font_size", DashStyle.FONT_SIZE)
	text.add_theme_color_override("default_color", DashStyle.TEXT)
	return text


func _text(tab: String) -> RichTextLabel:
	var text := _rich()
	text.name = tab
	_tabs.add_child(text)
	return text


func _set_tile(key: String, caption: String, big: String, detail: String) -> void:
	_tiles[key]["caption"].text = caption
	_tiles[key]["big"].text = big
	_tiles[key]["detail"].text = detail


func _show_tiles() -> void:
	var t := session.totals()
	_set_tile("narrations", "Narrations", str(t["narrations"]), "%d asked again · %d fell back · %d missed by voice" % [t["retried"], t["fell_back"], t["misses"]])
	_set_tile("understanding", "Understanding (median)", DashStyle.ms(t["thinking"]["median"]), "worst %s" % DashStyle.ms(t["thinking"]["worst"]))
	_set_tile("model", "The storyteller's answer (median)", DashStyle.ms(t["model"]["median"]), "worst %s · %d asks" % [DashStyle.ms(t["model"]["worst"]), t["model"]["n"]])
	_set_tile("arriving", "Said to arrived (median)", DashStyle.ms(t["arriving"]["median"]), "worst %s · %d arrivals" % [DashStyle.ms(t["arriving"]["worst"]), t["arriving"]["n"]])
	_set_tile("shapes", "Shapes made", "%d of %d" % [t["shapes_made"], t["shapes_wanted"]], "%d of %d tries passed · %s a try" % [t["shape_tries_passed"], t["shape_tries"], DashStyle.ms(t["shape_try"]["median"])])
	if session.card.is_empty():
		_set_tile("card", "Graphics card", "-", "not read (the fake AI)" if card == null else "reading...")
	else:
		var last: Dictionary = session.card[-1]
		_set_tile("card", "Graphics card", "%.1f of %.0f GB" % [last["used_mb"] / 1024.0, last["total_mb"] / 1024.0], "the game's models %.1f GB%s" % [last["ours_mb"] / 1024.0, "  ▲ over budget" if int(last["used_mb"]) > BUDGET_MB else ""])
	if session.frames.is_empty():
		_set_tile("frames", "Frame rate", "-", "")
	else:
		var f: Dictionary = session.frames[-1]
		var worst := 0.0
		for each in session.frames.slice(-30):
			worst = maxf(worst, float(each["worst_ms"]))
		_set_tile("frames", "Frame rate", "%d fps" % int(f["fps"]), "worst frame %d ms (last minute)" % int(worst))


func _show_overview() -> void:
	var understanding := []
	var arriving := []
	for n in session.narrations:
		var stages := Session.stages(n)
		var tip := "%d. %s\n" % [n["n"], _short(n["said"], 70)]
		var mine := stages.filter(func(s): return UNDERSTANDING.has(s["stage"]))
		understanding.append({"label": str(n["n"]), "segments": _by_stage(mine, UNDERSTANDING), "tip": tip + _stage_lines(mine)})
		var there := stages.filter(func(s): return ARRIVING.has(s["stage"]))
		if not there.is_empty():
			arriving.append({"label": str(n["n"]), "segments": _by_stage(there, ARRIVING), "tip": tip + _stage_lines(there)})
	_understanding.set_data(understanding, _colours(UNDERSTANDING), DashStyle.ms)
	_arriving.set_data(arriving, _colours(ARRIVING), DashStyle.ms)
	if not session.card.is_empty():
		_memory.fixed_top = float(session.card[-1]["total_mb"]) / 1024.0
	_memory.set_data({
		"everything": session.card.map(func(s): return [s["at"], s["used_mb"] / 1024.0]),
		"the game's models": session.card.map(func(s): return [s["at"], s["ours_mb"] / 1024.0]),
	}, {"everything": DashStyle.SERIES[0], "the game's models": DashStyle.SERIES[1]}, func(v): return "%.1f GB" % v)
	_frames.set_data({"fps": session.frames.map(func(s): return [s["at"], s["fps"]])}, {"fps": DashStyle.SERIES[0]}, func(v): return "%d" % int(v))


static func _by_stage(stages: Array, order: Array) -> Array:
	var out := []
	for stage in order:
		var ms: int = stages.filter(func(s): return s["stage"] == stage).reduce(func(sum, s): return sum + int(s["ms"]), 0)
		out.append({"series": stage, "value": ms})
	return out


static func _stage_lines(stages: Array) -> String:
	return "\n".join(PackedStringArray(stages.map(func(s): return "%s %s" % [s["stage"], DashStyle.ms(s["ms"])])))


static func _colours(order: Array) -> Dictionary:
	var out := {}
	for stage in order:
		out[stage] = DashStyle.STAGE_COLOURS[stage]
	return out


static func _short(text: String, most: int) -> String:
	return text if text.length() <= most else text.left(most - 1) + "…"


func _show_narrations() -> void:
	var count := session.narrations.size()
	if _list.item_count != count:
		_list.clear()
		for n in session.narrations:
			_list.add_item("%d. %s" % [n["n"], _short(n["said"], 60)])
	if count == 0:
		_chain.text = "[color=#9c9c9c]Nothing said yet. Each narration shows here: what you said, what the storyteller made of it, what was sent on, and where the time went.[/color]"
		_waterfall.set_stages([])
		return
	var i := _picked if _picked >= 0 and _picked < count else count - 1
	for k in count:
		var n: Dictionary = session.narrations[k]
		var thinking := Session.thinking_ms(n)
		_list.set_item_text(k, "%d. %s  %s" % [n["n"], _short(n["said"], 50), DashStyle.ms(thinking) if thinking >= 0 else "…"])
	if not _list.is_selected(i):
		_list.select(i)
	var picked: Dictionary = session.narrations[i]
	_waterfall.set_stages(Session.stages(picked))
	_chain.text = Chain.describe(picked, session.shapes)


func _show_shapes() -> void:
	var count := session.shapes.size()
	if _shape_list.item_count != count:
		_shape_list.clear()
		for s in session.shapes:
			_shape_list.add_item(s["word"])
	var tries := []
	for s in session.shapes:
		for t in s["tries"]:
			tries.append({"label": "%s %d" % [_short(s["word"], 8), t["try"]], "segments": [{"series": "passed" if t["passed"] else "turned down", "value": t["ms"]}],
				"tip": "%s, try %d: %s, %d faces\n%s" % [s["word"], t["try"], DashStyle.ms(t["ms"]), t["faces"], t["error"] if t["error"] != "" else ("passes the checks" if t["passed"] else ", ".join(PackedStringArray(t["problems"])))]})
	_shape_tries.set_data(tries, {"passed": DashStyle.SERIES[0], "turned down": DashStyle.NEUTRAL}, DashStyle.ms)
	for k in count:
		var s: Dictionary = session.shapes[k]
		_shape_list.set_item_text(k, "%s: %s" % [s["word"], s["status"]])
	if count == 0:
		_shape_text.text = "[color=#9c9c9c]No shapes wanted yet. Things the kit hasn't got are queued here, and made while the game's quiet.[/color]"
		return
	var i := _picked_shape if _picked_shape >= 0 and _picked_shape < count else count - 1
	if not _shape_list.is_selected(i):
		_shape_list.select(i)
	_shape_text.text = Chain.describe_shape(session.shapes[i])


func _show_models() -> void:
	var out := ["[b]Starting[/b]"]
	for role in session.startup.keys():
		var s: Dictionary = session.startup[role]
		out.append("  %s: %s, %s (%s)" % [role, s["backend"], "ready" if s["ok"] else "not ready", DashStyle.ms(s["ms"])])
	out.append("")
	out.append("[b]Models on the graphics card[/b] (newest first)")
	var events := session.models.duplicate()
	events.reverse()
	for e in events.slice(0, 200):
		var when := DashStyle.ms(Time.get_ticks_msec() - int(e["at"])) + " ago"
		match e["event"]:
			"model_ready":
				out.append("  %s  loaded %s for the %s (%.1f GB)%s" % [when, e["model"], e["role"], e["mb"] / 1024.0, ", after waiting %s" % DashStyle.ms(e["waited_ms"]) if int(e["waited_ms"]) > 1000 else ""])
			"model_released":
				out.append("  %s  let go of %s" % [when, e["model"]])
			"card_spilled":
				out.append("  %s  [color=#fbb315]▲[/color] %s didn't all fit on the card" % [when, e["model"]])
			"card_busy":
				out.append("  %s  [color=#fbb315]▲[/color] no room for the %s: needs %.1f GB, %.1f GB free" % [when, e["role"], e["mb"] / 1024.0, int(e.get("free_mb", 0)) / 1024.0])
	_models_text.text = "\n".join(PackedStringArray(out))


## The chain of one narration, and of one shape, in words (BBCode).
class Chain:
	const QUIET := "#9c9c9c"

	static func describe(n: Dictionary, shapes: Array) -> String:
		var out := []
		var thinking := Session.thinking_ms(n)
		var arriving := Session.arriving_ms(n)
		out.append("[b]%d. \"%s\"[/b]" % [n["n"], n["said"]])
		var facts := [n["kind"] if n["kind"] != "" else "…"]
		if thinking >= 0:
			facts.append("understood in %s" % DashStyle.ms(thinking))
		if arriving >= 0:
			facts.append("arrived %s after it was said" % DashStyle.ms(arriving))
		if n["queued"]:
			facts.append("waited its turn")
		if n["held"]:
			facts.append("held until after the place before")
		out.append("[color=%s]%s[/color]" % [QUIET, " · ".join(PackedStringArray(facts))])
		out.append("")
		if not n["heard"].is_empty():
			out.append("[b]Heard[/b] by whisper in %s, from %.1f s of speech: \"%s\"" % [DashStyle.ms(n["heard"]["ms"]), n["heard"]["seconds"], n["heard"]["text"]])
		var state: Dictionary = n["state"]
		out.append("[b]Sent to the storyteller[/b] with the world as it was: %s, %s, %s%s" % [state.get("time_of_day", "?"), state.get("weather", "?"), state.get("travel_mode", "?"), ", " + str(state["where"]) if state.has("where") else ""])
		for a in n["attempts"]:
			var line := "  Ask %d%s: " % [a["attempt"], " (again: %s)" % a["why"] if a["why"] != "" else ""]
			if not a.has("ms"):
				line += "waiting for its answer…"
			elif not a["ok"]:
				line += "[color=#dc3c3d]✗[/color] %s after %s" % [a["error"], DashStyle.ms(a["ms"])]
			else:
				var problems: Array = a["problems"]
				line += "%s, %s" % [DashStyle.ms(a["ms"]), "[color=#0aac23]✓[/color] fits" if problems.is_empty() else "[color=#fbb315]▲[/color] %d problem%s" % [problems.size(), "" if problems.size() == 1 else "s"]]
				for p in problems:
					line += "\n      [color=#fbb315]▲[/color] %s" % p
				for r in a["repairs"]:
					line += "\n      mended: %s" % r
			out.append(line)
		if n["fell_back"]:
			out.append("  [color=#dc3c3d]✗[/color] The storyteller failed: built from the narration's keywords instead")
		if n["meant"] != "":
			out.append("[b]It meant[/b]: \"%s\"%s" % [n["meant"], "" if n["meant"].strip_edges().to_lower() == n["said"].strip_edges().to_lower() else "  [color=%s](not what was said)[/color]" % QUIET])
		if not n["spec"].is_empty():
			out.append("[b]It made[/b]: " + _spec(n["spec"]))
		if not n["meanings"].is_empty():
			out.append("[b]Looked up by meaning[/b] (embeddinggemma; 0.52 or closer counts):")
			for m in n["meanings"]:
				out.append("  %s %s → %s, %.3f%s" % ["[color=#0aac23]✓[/color]" if m["sure"] else "[color=%s]✗[/color]" % QUIET, m["word"], m["asset"], m["closeness"], "" if m["sure"] else " (next %s)" % m["next"]])
		var subs: Array = n["substitutions"]
		if not subs.is_empty():
			out.append("[b]Not in the kit as asked[/b]:")
			for s in subs:
				out.append("  %s → %s%s%s" % [s.get("asked", "?"), s.get("used", "?"), " (stand-in)" if s.get("stand_in", false) else " (%s)" % s.get("how", ""), ", nearest in meaning %s %.2f" % [s["nearest"], float(s.get("closeness", 0))] if s.has("nearest") else ""])
		if not n["missing"].is_empty():
			out.append("[b]Named but not built[/b]: [color=#fbb315]▲[/color] %s" % ", ".join(PackedStringArray(n["missing"])))
		var sent_on := shapes.filter(func(s): return int(s["narration"]) == int(n["n"]))
		if not sent_on.is_empty():
			out.append("[b]Sent on to the shape-maker[/b]:")
			for s in sent_on:
				out.append("  %s: %s%s" % [s["word"], "\"%s\" → " % s["asked"] if s["asked"] != "" else "", s["status"]])
		if n["made"] != "":
			out.append("[b]What the game did[/b]: %s%s" % [n["made"], ", %d things built" % n["things"] if int(n["things"]) > 0 else ""])
		if not n["shapes_used"].is_empty():
			out.append("  Made shapes used: %s" % ", ".join(PackedStringArray(n["shapes_used"])))
		if n["raw"] != "":
			out.append("")
			out.append("[color=%s]The storyteller's reply, as sent:[/color]" % QUIET)
			out.append("[color=%s][code]%s[/code][/color]" % [QUIET, n["raw"].replace("[", "[lb]")])
		return "\n".join(PackedStringArray(out))

	static func _spec(spec: Dictionary) -> String:
		var out := ""
		if spec.get("place", null) is Dictionary:
			var place: Dictionary = spec["place"]
			out = "arriving at a %s, with %s" % [str(place.get("type", "?")).replace("_", " "), ", ".join(PackedStringArray(place.get("features", []).map(func(f): return "%s (%s)" % [f.get("id", "?"), f.get("asset", "?")])))]
		elif spec.get("travel", null) is Dictionary:
			var travel: Dictionary = spec["travel"]
			out = "a journey by %s: %s" % [travel.get("mode", "?"), "; ".join(PackedStringArray(travel.get("segments", []).map(func(s): return "%s%s%s" % [s.get("feature", "?"), " through " + ", ".join(PackedStringArray(s.get("scenery", []))) if not s.get("scenery", []).is_empty() else "", ", passing " + ", ".join(PackedStringArray(s.get("passing", []))) if not s.get("passing", []).is_empty() else ""])))]
		var changes := []
		for key in ["time_of_day", "weather"]:
			if spec.get(key, null) is String and spec[key] != "unchanged":
				changes.append("%s: %s" % [key.replace("_", " "), spec[key]])
		if not changes.is_empty():
			out += "; " + ", ".join(PackedStringArray(changes))
		if spec.has("twist"):
			out += "\n  twist: %s" % spec["twist"]
		return out

	static func describe_shape(s: Dictionary) -> String:
		var out := ["[b]%s[/b]  [color=%s]%s; wanted instead of %s, from narration %d[/color]" % [s["word"], QUIET, s["status"], s["instead_of"], s["narration"]]]
		if s["asked"] != "":
			out.append("[b]Asked %s[/b]: \"%s\"" % [s["maker"], s["asked"]])
		if s.get("why", "") != "":
			out.append("[color=#fbb315]▲[/color] %s" % s["why"])
		for t in s["tries"]:
			var verdict := "[color=#dc3c3d]✗[/color] %s" % t["error"] if t["error"] != "" else ("[color=#0aac23]✓[/color] passes the checks" if t["passed"] else "[color=#fbb315]▲[/color] " + ", ".join(PackedStringArray(t["problems"])))
			out.append("  Try %d: %s, %d faces: %s" % [t["try"], DashStyle.ms(t["ms"]), t["faces"], verdict])
			if t["reply"] != "":
				out.append("[color=%s][code]%s[/code][/color]" % [QUIET, t["reply"].replace("[", "[lb]")])
		return "\n".join(PackedStringArray(out))
