extends Window
# gdlint: disable=max-line-length
## The testing dashboard: a portrait window of its own beside the game (F1), in three tabs
## (Russell, 23 Dec). "World & status", opened on: Now, what everything is doing this moment
## (whisper, the storyteller, the embedder, the shape-maker, the journey, the card, the speed),
## read live from the game (now.gd), with the card's memory as a bar; and the world as the game
## holds it (scene_world_panel.gd: what the storyteller's told next, word for word, then the
## facts). "Build queue": what it's doing and what's next, with countdowns (`progress_text`),
## hidden for a game without one (the old game opens on its stats). "Other stats", top to bottom:
## - the headline numbers (narrations, understanding and arriving times, the storyteller's
##   answers, shapes, the card, the frame rate);
## - the testing buttons (test_controls.gd);
## - the narrations, newest first; the picked one's waterfall and its whole chain, from what you
##   said to what was built (and what went on to the shape-maker, try by try);
## - small charts: understanding and arriving per narration, the storyteller's answer per ask,
##   every shape try, the card's memory and the frame rate over time;
## - the trail: every step in plain words, newest at the foot.
## Built from the run log as it's written (session.gd); samples the card (nvidia-smi, off the main
## thread) and the frame rate every 2 s.

const Session = preload("res://scripts/dash/session.gd")
const DashStyle = preload("res://scripts/dash/dash_style.gd")
const SceneWorldPanel = preload("res://scripts/scene/scene_world_panel.gd")
const BarChart = preload("res://scripts/dash/bar_chart.gd")
const LineChart = preload("res://scripts/dash/line_chart.gd")
const Waterfall = preload("res://scripts/dash/waterfall.gd")
const TestControls = preload("res://scripts/dash/test_controls.gd")
const Now = preload("res://scripts/dash/now.gd")
const CardBar = preload("res://scripts/dash/card_bar.gd")
const Models = preload("res://scripts/llm/models.gd")

const SAMPLE_SECONDS := 2.0
const NOW_SECONDS := 0.25
const BUDGET_MB := 11264  # near the 12 GB card's spilling point
const UNDERSTANDING := ["hearing", "waiting", "asking", "checking"]
const ARRIVING := ["building", "riding to it", "revealing"]
const LEVELS := {"good": "#0aac23", "busy": "#338ced", "warning": "#fbb315", "off": "#6b6b6b"}
const MARKS := {"good": "●", "busy": "◆", "warning": "▲", "off": "○"}

var session := Session.new()
## The game, for the Now panel (null in tools that only replay a log).
var game: Node
## The card (card.gd) to sample, and the models' manager (models.gd) for the game's share; null
## for none (the fake AI).
var card: Node
var models: Node
## The trail's lines (trail.gd), kept by the game.
var trail: Array = []
## The testing buttons (their signals are the game's to answer).
var controls: TestControls
var _tiles := {}
var _now: RichTextLabel
var _card_bar: CardBar
var _list: ItemList
var _waterfall: Waterfall
var _chain: RichTextLabel
var _understanding: BarChart
var _arriving: BarChart
var _answers: BarChart
var _shape_tries: BarChart
var _memory: LineChart
var _frames: LineChart
var _trail_text: RichTextLabel
var _basics: RichTextLabel
## The three tabs: world and status, the build queue, the other stats (Russell, 23 Dec).
var _tabs: TabContainer
var _opened := false
## The world as the game holds it (SceneWorldPanel), for a game that has one.
var _world: RichTextLabel
var _world_heading: Label
## Everything past the basics, and the button that shows it.
var _dirty := true
var _picked := -1
var _since_sample := 0.0
var _since_now := 0.0
var _worst := 0.0
var _sampling := false


func _init() -> void:
	title = "WAISAD: testing dashboard"
	size = Vector2i(1080, 1920)
	min_size = Vector2i(600, 700)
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
	_since_now += delta
	if _since_sample >= SAMPLE_SECONDS:
		_since_sample = 0.0
		session.sample_frames(Engine.get_frames_per_second(), _worst * 1000.0)
		_worst = 0.0
		_sample_card()
		_dirty = true
	if not visible:
		return
	if _since_now >= NOW_SECONDS:
		_since_now = 0.0
		_show_now()
	if _dirty:
		_dirty = false
		refresh()


## The picked narration's whole chain, as plain text (for the clipboard): "" if there's none.
func picked_chain() -> String:
	var count := session.narrations.size()
	if count == 0:
		return ""
	var n: Dictionary = session.narrations[_index(count)]
	var text := Chain.describe(n, session.shapes)
	var stages := Session.stages(n)
	text += "\n\nStages: " + ", ".join(PackedStringArray(stages.map(func(s): return "%s %s" % [s["stage"], DashStyle.ms(s["ms"])])))
	var plain := RegEx.create_from_string("\\[/?(b|i|code|color)(=[^\\]]*)?\\]")
	return plain.sub(text, "", true).replace("[lb]", "[")


## Shows everything as it stands now.
func refresh() -> void:
	_show_tiles()
	_show_now()
	_show_narrations()
	_show_charts()
	_trail_text.text = "\n".join(PackedStringArray(trail))


func _index(count: int) -> int:
	return _picked if _picked >= 0 and _picked < count else count - 1


func _sample_card() -> void:
	if card == null or _sampling:
		return
	_sampling = true
	var parts := game_share()
	var reading := card
	WorkerThreadPool.add_task(func():
		var mem: Dictionary = reading.memory()
		_sampled.call_deferred(mem, parts))


## The game's own share of the card, in MB: its models in Ollama, whisper (if the game started it),
## and Godot's own drawing (textures, meshes, buffers).
func game_share() -> Dictionary:
	if game != null and game.has_method("card_share"):
		return game.card_share()  # the new game says its own
	var speech = game.get("speech") if game != null else null
	return {"models": models.game_mb() if models != null else 0,
		"whisper": int(Models.MODELS["speech"]["mb"]) if speech != null and speech.started_here() else 0,
		"drawing": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0)}


func _sampled(mem: Dictionary, parts: Dictionary) -> void:
	_sampling = false
	if mem.get("ok", false):
		session.sample_card(int(mem["used_mb"]), int(mem["total_mb"]), parts)
		_dirty = true


func _build() -> void:
	var back := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = DashStyle.SURFACE
	back.add_theme_stylebox_override("panel", style)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_tabs = TabContainer.new()
	_tabs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_tabs)
	var page := _tab("World & status")
	page.add_child(_heading("Now"))
	_now = _rich(false)
	_now.fit_content = true
	page.add_child(_now)
	_card_bar = CardBar.new()
	page.add_child(_card_bar)
	_world_heading = _heading("The world, as the game holds it (\"do over\" makes a thing afresh)")
	page.add_child(_world_heading)
	_world = _rich(true)
	_world.meta_clicked.connect(func(meta) -> void:
		for part in game.get_children() if game != null else []:  # scene_do_over.gd
			if part.has_method("again_for"):
				part.again_for(str(meta)))
	_world.fit_content = true
	_world.add_theme_font_size_override("normal_font_size", 18)
	_world.add_theme_font_size_override("bold_font_size", 19)
	page.add_child(_world)
	page = _tab("Build queue")
	page.add_child(_heading("What it's doing, what's next"))
	_basics = _rich(true)
	_basics.fit_content = true
	_basics.add_theme_font_size_override("normal_font_size", 22)
	_basics.add_theme_font_size_override("bold_font_size", 24)
	_basics.add_theme_font_size_override("italics_font_size", 20)
	page.add_child(_basics)
	page = _tab("Other stats")
	var tiles := GridContainer.new()
	tiles.columns = 4
	tiles.add_theme_constant_override("h_separation", 8)
	tiles.add_theme_constant_override("v_separation", 8)
	page.add_child(tiles)
	for key in ["narrations", "understanding", "model", "arriving", "shapes", "card", "frames", "voice"]:
		_tiles[key] = _tile(tiles)
	controls = TestControls.new()
	page.add_child(controls)
	page.add_child(_heading("Narrations (pick one; Copy chain copies it)"))
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(0, 150)
	_list.item_selected.connect(func(i):
		_picked = session.narrations.size() - 1 - i
		_dirty = true)
	page.add_child(_list)
	_waterfall = Waterfall.new()
	_waterfall.custom_minimum_size = Vector2(0, 86)
	page.add_child(_waterfall)
	_chain = _rich(true)
	_chain.custom_minimum_size = Vector2(0, 430)
	page.add_child(_chain)
	page.add_child(_heading("Over the session"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	page.add_child(grid)
	_understanding = BarChart.new()
	_understanding.title = "Understanding, per narration"
	_arriving = BarChart.new()
	_arriving.title = "Arriving, per arrival"
	_answers = BarChart.new()
	_answers.title = "The storyteller's answer, per ask"
	_shape_tries = BarChart.new()
	_shape_tries.title = "Shape tries"
	_memory = LineChart.new()
	_memory.title = "Graphics card memory"
	_memory.references = [{"value": BUDGET_MB / 1024.0, "label": "11 GB: near spilling"}]
	_frames = LineChart.new()
	_frames.title = "Frame rate"
	_frames.references = [{"value": 60.0, "label": "60"}]
	for chart in [_understanding, _arriving, _answers, _shape_tries, _memory, _frames]:
		chart.custom_minimum_size = Vector2(0, 170)
		chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(chart)
	page.add_child(_heading("Trail (every step, newest at the foot)"))
	_trail_text = _rich(true)
	_trail_text.custom_minimum_size = Vector2(0, 320)
	_trail_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_trail_text.scroll_following = true
	page.add_child(_trail_text)


## A tab of the dashboard: its own scrolling page, named.
func _tab(called: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = called
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 8)
	margin.add_child(page)
	return page


func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", DashStyle.FONT_SIZE)
	label.add_theme_color_override("font_color", DashStyle.TEXT_QUIET)
	return label


func _tile(row: Container) -> Dictionary:
	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = DashStyle.PANEL
	style.set_content_margin_all(8)
	box.add_theme_stylebox_override("panel", style)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	box.add_child(column)
	var caption := Label.new()
	caption.add_theme_font_size_override("font_size", DashStyle.SMALL)
	caption.add_theme_color_override("font_color", DashStyle.TEXT_QUIET)
	column.add_child(caption)
	var big := Label.new()
	big.add_theme_font_size_override("font_size", 20)
	big.add_theme_color_override("font_color", DashStyle.TEXT)
	column.add_child(big)
	var detail := Label.new()
	detail.add_theme_font_size_override("font_size", DashStyle.SMALL)
	detail.add_theme_color_override("font_color", DashStyle.TEXT_QUIET)
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.custom_minimum_size = Vector2(60, 0)
	column.add_child(detail)
	return {"caption": caption, "big": big, "detail": detail}


func _rich(panel: bool) -> RichTextLabel:
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.selection_enabled = true
	text.add_theme_font_size_override("normal_font_size", DashStyle.FONT_SIZE)
	text.add_theme_font_size_override("bold_font_size", DashStyle.FONT_SIZE)
	text.add_theme_color_override("default_color", DashStyle.TEXT)
	if panel:
		var style := StyleBoxFlat.new()
		style.bg_color = DashStyle.PANEL
		style.set_content_margin_all(8)
		text.add_theme_stylebox_override("normal", style)
	return text


func _set_tile(key: String, caption: String, big: String, detail: String) -> void:
	_tiles[key]["caption"].text = caption
	_tiles[key]["big"].text = big
	_tiles[key]["detail"].text = detail


func _show_tiles() -> void:
	var t := session.totals()
	_set_tile("narrations", "Narrations", str(t["narrations"]), "%d asked again · %d fell back" % [t["retried"], t["fell_back"]])
	_set_tile("understanding", "Understanding (median)", DashStyle.ms(t["thinking"]["median"]), "worst %s" % DashStyle.ms(t["thinking"]["worst"]))
	_set_tile("model", "Storyteller's answer (median)", DashStyle.ms(t["model"]["median"]), "worst %s · %d asks" % [DashStyle.ms(t["model"]["worst"]), t["model"]["n"]])
	_set_tile("arriving", "Said to arrived (median)", DashStyle.ms(t["arriving"]["median"]), "worst %s · %d arrivals" % [DashStyle.ms(t["arriving"]["worst"]), t["arriving"]["n"]])
	_set_tile("shapes", "Shapes made", "%d of %d" % [t["shapes_made"], t["shapes_wanted"]], "%d of %d tries passed" % [t["shape_tries_passed"], t["shape_tries"]])
	if session.card.is_empty():
		_set_tile("card", "Graphics card", "-", "not read" if card == null else "reading…")
	else:
		var last: Dictionary = session.card[-1]
		_set_tile("card", "Graphics card", "%.1f / %.0f GB" % [last["used_mb"] / 1024.0, last["total_mb"] / 1024.0], "game's %.1f GB%s" % [last["ours_mb"] / 1024.0, " · ▲ near spilling" if int(last["used_mb"]) > BUDGET_MB else ""])
	if session.frames.is_empty():
		_set_tile("frames", "Frame rate", "-", "")
	else:
		var worst := 0.0
		for each in session.frames.slice(-30):
			worst = maxf(worst, float(each["worst_ms"]))
		_set_tile("frames", "Frame rate", "%d fps" % int(session.frames[-1]["fps"]), "worst frame %d ms (last min)" % int(worst))
	var heard := session.narrations.filter(func(n): return not n["heard"].is_empty())
	var hearing := heard.map(func(n): return int(n["heard"]["ms"]))
	hearing.sort()
	_set_tile("voice", "Whisper (median hearing)", DashStyle.ms(hearing[int(hearing.size() / 2.0)]) if not hearing.is_empty() else "-", "%d heard · %d missed" % [heard.size(), t["misses"]])


func _show_now() -> void:
	var basics := game != null and game.has_method("progress_text")
	_tabs.set_tab_hidden(1, not basics)
	if basics:
		_basics.text = game.progress_text()
	elif not _opened:
		_tabs.current_tab = 2  # a game with no build queue or world (the old one): its stats
	_opened = true
	var world := basics and game.get("ride") != null and game.get("state") is Dictionary
	_world_heading.visible = world
	_world.visible = world
	if world:
		var world_now := SceneWorldPanel.bbcode(SceneWorldPanel.sections(game), true)
		if world_now != _world.text:  # only when it's changed: set anew, a click in it is lost
			_world.text = world_now
	if game == null:
		_now.text = "[color=#9c9c9c]Not attached to a game.[/color]"
		return
	var out := []
	var card_row := {}
	for row in Now.rows(game, session):
		out.append("[color=%s]%s[/color] [b]%s[/b]  %s" % [LEVELS.get(row["level"], "#9c9c9c"), MARKS.get(row["level"], "○"), row["what"], row["state"]])
		if row.has("fill"):
			card_row = row
	_now.text = "\n".join(PackedStringArray(out))
	_card_bar.set_fill(float(card_row.get("fill", 0.0)), float(card_row.get("ours", 0.0)), float(BUDGET_MB) / float(session.card[-1]["total_mb"]) if not session.card.is_empty() else 0.0)


func _show_narrations() -> void:
	var count := session.narrations.size()
	if _list.item_count != count:
		_list.clear()
		for k in count:
			_list.add_item("")
	for k in count:
		var n: Dictionary = session.narrations[count - 1 - k]
		var thinking := Session.thinking_ms(n)
		var flags := []
		if n["attempts"].size() > 1:
			flags.append("asked %d×" % n["attempts"].size())
		if n["fell_back"]:
			flags.append("fell back")
		if not n["missing"].is_empty():
			flags.append("%d missing" % n["missing"].size())
		_list.set_item_text(k, "%d. %s   %s · %s%s" % [n["n"], _short(n["said"], 70), n["kind"] if n["kind"] != "" else "…", DashStyle.ms(thinking) if thinking >= 0 else "…", "  ▲ " + ", ".join(PackedStringArray(flags)) if not flags.is_empty() else ""])
	if count == 0:
		_chain.text = "[color=#9c9c9c]Nothing said yet. Each narration shows here: what you said, what the storyteller made of it, what was sent on, and where the time went.[/color]"
		_waterfall.set_stages([])
		return
	var i := _index(count)
	if not _list.is_selected(count - 1 - i):
		_list.select(count - 1 - i)
	var picked: Dictionary = session.narrations[i]
	_waterfall.set_stages(Session.stages(picked))
	_chain.text = Chain.describe(picked, session.shapes)


func _show_charts() -> void:
	var understanding := []
	var arriving := []
	var answers := []
	for n in session.narrations:
		var stages := Session.stages(n)
		var tip := "%d. %s\n" % [n["n"], _short(n["said"], 70)]
		var mine := stages.filter(func(s): return UNDERSTANDING.has(s["stage"]))
		understanding.append({"label": str(n["n"]), "segments": _by_stage(mine, UNDERSTANDING), "tip": tip + _stage_lines(mine)})
		var there := stages.filter(func(s): return ARRIVING.has(s["stage"]))
		if not there.is_empty():
			arriving.append({"label": str(n["n"]), "segments": _by_stage(there, ARRIVING), "tip": tip + _stage_lines(there)})
		for a in n["attempts"]:
			if a.has("ms"):
				answers.append({"label": "%d" % n["n"] if a["attempt"] == 1 else "", "segments": [{"series": "first ask" if a["attempt"] == 1 else "asked again", "value": a["ms"]}],
					"tip": "%sask %d: %s, %s" % [tip, a["attempt"], DashStyle.ms(a["ms"]), "fits" if (a["problems"] as Array).is_empty() else "%d problems" % (a["problems"] as Array).size()]})
	_understanding.set_data(understanding, _colours(UNDERSTANDING), DashStyle.ms)
	_arriving.set_data(arriving, _colours(ARRIVING), DashStyle.ms)
	_answers.set_data(answers, {"first ask": DashStyle.SERIES[0], "asked again": DashStyle.SERIES[1]}, DashStyle.ms)
	var tries := []
	for s in session.shapes:
		for t in s["tries"]:
			tries.append({"label": "", "segments": [{"series": "passed" if t["passed"] else "turned down", "value": t["ms"]}],
				"tip": "%s, try %d: %s, %d faces\n%s" % [s["word"], t["try"], DashStyle.ms(t["ms"]), t["faces"], t["error"] if t["error"] != "" else ("passes the checks" if t["passed"] else ", ".join(PackedStringArray(t["problems"])))]})
	_shape_tries.set_data(tries, {"passed": DashStyle.SERIES[0], "turned down": DashStyle.NEUTRAL}, DashStyle.ms)
	if not session.card.is_empty():
		_memory.fixed_top = float(session.card[-1]["total_mb"]) / 1024.0
	_memory.set_data({
		"everything": session.card.map(func(s): return [s["at"], s["used_mb"] / 1024.0]),
		"the game's": session.card.map(func(s): return [s["at"], s["ours_mb"] / 1024.0]),
	}, {"everything": DashStyle.SERIES[0], "the game's": DashStyle.SERIES[1]}, func(v): return "%.1f GB" % v)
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
		if n.has("second_look"):
			var look: Dictionary = n["second_look"]
			out.append("[b]Our reader[/b] looked again in %s: %s, %s" % [DashStyle.ms(look["ms"]), look["movement"], "agrees" if look["agree"] else "[color=#fbb315]disagrees[/color]"])
		if n.has("put_right"):
			out.append("  [color=#fbb315]▲[/color] Put right by %s" % n["put_right"])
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
				out.append(describe_shape(s).indent("  "))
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
