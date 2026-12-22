extends CanvasLayer
# gdlint: disable=max-line-length
## The map of where you've been, as a diagram: each place stopped at a dot, joined to the next one
## gone to by a link of the same length whatever the distance (pointing the way it really lay), so
## the shape of the journey shows however far apart places are; a place come back to keeps its dot.
## You're on the last place, or a short link on from it while travelling. A mini-map always in the
## top right corner (centred on you; a click opens the full map), and the full map (Tab or the pad's View button) over the
## scene, the whole of it, every place named. Kept between plays (SceneWorld's legs and each place's spot).
##
## A place on the full map is a way to say something about it, never a way to move (golden rule 6):
## a click (A on the pad) says "We arrive back at the mill." at once, as if typed and sent; a right click
## (B) puts the place's words in what you're typing and points at it, so the reading is told what
## was there (Language.prompt's "pointed", for the next narration only). LB and RB pick a place.
##
## A child of the game: it finds the game (its ride, world and typing box) as its parent.

const RunLog = preload("res://scripts/util/run_log.gd")

const MINI := 220.0
## A link on the mini-map (px); the full map's fit to the screen.
const MINI_LINK := 46.0
## How far on from the last place you're drawn while travelling, in links.
const ON_THE_WAY := 0.6
## How near a click must be to a place's mark (px).
const PICK := 16.0
## How many of a place's things are told when it's pointed at.
const POINTED_THINGS := 6
const LINE := Color(1.0, 0.92, 0.7)
const PLACE := Color(1.0, 0.55, 0.25)
const YOU := Color(0.4, 0.85, 1.0)

var game: Node
var full := false
## The places pointed at for the next narration: [{"called", "things"}].
var pointed := []
var _mini := Control.new()
var _full := Control.new()
var _offset := Vector2.ZERO
var _picked := -1
var _said := -1


func _ready() -> void:
	game = get_parent()
	layer = 2
	_mini.clip_contents = true
	_mini.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_mini.offset_left = -MINI - 16
	_mini.offset_right = -16
	_mini.offset_top = 16
	_mini.offset_bottom = MINI + 16
	_mini.mouse_filter = Control.MOUSE_FILTER_STOP
	_mini.gui_input.connect(func(event: InputEvent) -> void:  # a click on the mini-map opens the whole map
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not full:
			toggle())
	_mini.draw.connect(_draw_mini)
	add_child(_mini)
	_full.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_full.visible = false
	_full.draw.connect(_draw_full)
	_full.gui_input.connect(_on_click)
	add_child(_full)
	add_child(load("res://scripts/scene/scene_place_names.gd").new())  # each place stopped at asked its own name
	add_child(load("res://scripts/scene/scene_compass.gd").new())  # north, from the storyteller's heading
	var trail: Array = game.world.data["trail"]
	if not trail.is_empty():
		_offset = Vector2(trail[-1][0], trail[-1][1])  # this play's way carries on from where the last ended


func toggle() -> void:
	full = not full
	_full.visible = full
	_picked = -1
	_full.queue_redraw()


## Where the traveller is now, on the map.
func here() -> Vector2:
	var at: Vector3 = game.ride.point_at(game.ride.along) if game.ride != null else Vector3.ZERO
	return Vector2(at.x, at.z) + _offset


## The places as the diagram lays them out, in the order first gone to: [{"key", "called", "at":
## Vector2 in links}].
func places() -> Array:
	return layout()["spots"]


## The diagram: {"spots": as places(), "links": [[from, to] in links], "you": Vector2 in links}.
func layout() -> Dictionary:
	var kept: Dictionary = game.world.data["places"]
	var order := []
	for leg in game.world.data["legs"]:
		var key := str(leg.get("from", ""))
		if kept.has(key) and (order.is_empty() or order[-1] != key):
			order.append(key)
	var gone := order.size()  # the places in the legs, in the order gone to; after them, those kept with no leg
	for key in kept:
		if not order.has(key):
			order.append(key)  # kept before the legs were, or never left: no way to it known, so joined to nothing
	var at := {}
	var links := []
	var heading := Vector2.UP
	var last := ""
	for k in order.size():
		var key: String = order[k]
		if not at.has(key):
			var real := _real(key) - _real(last) if last != "" and kept[last].has("at") and kept[key].has("at") else Vector2.ZERO
			heading = real.normalized() if real.length() > 1.0 else heading.rotated(0.7)
			var from: Vector2 = at.get(last, Vector2.ZERO)
			var spot := from + heading if last != "" else Vector2.ZERO
			for turn in 8:  # not on top of a place already drawn
				if not at.values().any(func(v): return v.distance_to(spot) < 0.5):
					break
				spot = from + heading.rotated(0.8 * (turn + 1))
			at[key] = spot
		if k >= gone:
			continue  # a lone dot: not joined, and not where they are
		if last != "" and last != key:
			links.append([at[last], at[key]])
		last = key
	var you := Vector2.ZERO
	var arriving := _arriving_at()
	if at.has(arriving):
		you = at[arriving]  # stopping at a place, or stopped there: on it (back at one, its own dot, wherever it's drawn again)
	elif last != "":
		var away := here() - _real(last) if kept[last].has("at") else Vector2.ZERO
		you = at[last] if away.length() < 5.0 else at[last] + away.normalized() * ON_THE_WAY
	var spots := []
	for key in order:
		spots.append({"key": key, "called": str(kept[key]["called"]), "at": at[key]})
	return {"spots": spots, "links": links, "you": you}


## The place the newest said scene stops at, named, if it's the place the world says they're at: its key, else ""
## (a stop on the way with no place named stays on the way).
func _arriving_at() -> String:
	var ride: Node = game.ride
	var newest: int = ride.newest_said() if ride != null else -1
	if newest < 0 or str(ride.scenes[newest]["answer"].get("ends", ride.STILL_TRAVELLING)) == ride.STILL_TRAVELLING:
		return ""
	var last := str(game.world.data["last"])
	var key: String = game.world.key_of(last)
	var named: String = game.world.key_of(str(ride.scenes[newest]["answer"].get("place", "")))
	return key if last != "" and named == key and game.world.data["places"].has(key) else ""


func _real(key: String) -> Vector2:
	var p: Dictionary = game.world.data["places"].get(key, {})
	return Vector2(p["at"][0], p["at"][1]) if p.has("at") else here()


func _process(_delta: float) -> void:
	if game == null or game.ride == null:
		return
	game.world.mark(here(), game.ride.stopped())
	if game._story.size() != _said:  # sent: what was pointed at went with it
		_said = game._story.size()
		pointed.clear()
		game.state.erase("pointed")
	_mini.queue_redraw()
	if full:
		_full.queue_redraw()


func _input(event: InputEvent) -> void:
	var key: bool = event is InputEventKey and event.pressed and not event.echo
	var view_key: bool = (key and event.keycode == KEY_TAB) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_BACK and event.pressed)
	if view_key:
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not full or not event is InputEventJoypadButton or not event.pressed:
		return
	var spots := places()
	if spots.is_empty():
		return
	match event.button_index:
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			_picked = posmod(_picked + (1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), spots.size())
		JOY_BUTTON_A:
			if _picked >= 0:
				go_back(spots[_picked]["called"])
		JOY_BUTTON_B:
			if _picked >= 0:
				point_at(spots[_picked]["called"])
		_:
			return
	get_viewport().set_input_as_handled()


func _on_click(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	var spot := _spot_at(event.position)
	if spot.is_empty():
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		go_back(spot["called"])
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		point_at(spot["called"])


## "We arrive back at the mill." said at once, as if typed and sent: the map closes.
func go_back(called: String) -> void:
	if full:
		toggle()
	game.narrate("We arrive back at %s." % _with_the(called))


## The place's words in what's being typed, and it's pointed at: the next reading's told what was there.
func point_at(called: String) -> void:
	var kept: Dictionary = game.world.place(called)
	var things := []
	for t in kept.get("things", []):
		var words := str(t.get("what", "")).strip_edges() if t is Dictionary else ""
		if words != "" and not things.has(words):
			things.append(words)
	pointed = pointed.filter(func(p): return p["called"] != called)
	pointed.append({"called": called, "things": things.slice(0, POINTED_THINGS)})
	game.state["pointed"] = pointed.duplicate(true)
	_type(_with_the(called))
	RunLog.write("map_pointed", {"place": called, "things": things.size()})


func _type(text: String) -> void:
	var entry: LineEdit = game._entry
	var at := entry.caret_column
	var before := entry.text.substr(0, at)
	var glue := "" if before == "" or before.ends_with(" ") else " "
	entry.text = before + glue + text + entry.text.substr(at)
	entry.caret_column = at + glue.length() + text.length()
	if full:
		toggle()
	entry.grab_focus()


## A place's words as said after "to": "the mill" as it is, "mill" as "the mill", a name ("Ashford") as it is.
static func _with_the(called: String) -> String:
	var words := called.strip_edges()
	var named := words != "" and words[0] != words[0].to_lower()
	return words if named or words.to_lower().begins_with("the ") else "the " + words


## The place whose mark is under a point on the full map, {} if none.
func _spot_at(point: Vector2) -> Dictionary:
	var fit := _fit()
	for spot in places():
		if _on(fit, spot["at"]).distance_to(point) <= PICK:
			return spot
	return {}


## The full map's scale and middle: the whole diagram fits, with room round it.
func _fit() -> Dictionary:
	var drawn := layout()
	var turn := _turn()
	var bounds := Rect2((drawn["you"] as Vector2).rotated(turn), Vector2.ZERO)
	for spot in drawn["spots"]:
		bounds = bounds.expand((spot["at"] as Vector2).rotated(turn))
	var room := _full.size - Vector2(320, 200)
	var zoom := minf(minf(room.x / maxf(bounds.size.x, 0.01), room.y / maxf(bounds.size.y, 0.01)), 140.0)
	return {"scale": zoom, "middle": bounds.get_center(), "screen": _full.size / 2.0, "turn": turn}


## How far the map's turned so north is at its top (radians), once the storyteller's said which way
## they face (Russell, 22 Dec: north pointed right); unturned before.
func _turn() -> float:
	return -PI / 2.0 - float(game.world.data["north"]) if game.world.data.has("north") else 0.0


## Where a point of the diagram is on the map: turned so north's up, scaled, about the middle.
static func _on(fit: Dictionary, at: Vector2) -> Vector2:
	return fit["screen"] + (at.rotated(float(fit.get("turn", 0.0))) - fit["middle"]) * float(fit["scale"])


func _draw_mini() -> void:
	var fit := {"scale": MINI_LINK, "middle": (layout()["you"] as Vector2).rotated(_turn()), "screen": Vector2(MINI, MINI) / 2.0, "turn": _turn()}
	_mini.draw_rect(Rect2(Vector2.ZERO, Vector2(MINI, MINI)), Color(0, 0, 0, 0.45))
	_draw_map(_mini, fit, false)
	_mini.draw_rect(Rect2(Vector2.ZERO, Vector2(MINI, MINI)), Color(1, 1, 1, 0.5), false, 2.0)
	var clock := str(game.state.get("clock", "")) if game.get("state") is Dictionary else ""
	if clock != "":  # the time on the clock (SceneDaylight), along the map's foot
		var font := ThemeDB.fallback_font
		var at := Vector2((MINI - font.get_string_size(clock, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) / 2.0, MINI - 8.0)
		_mini.draw_string_outline(font, at, clock, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color.BLACK)
		_mini.draw_string(font, at, clock, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


func _draw_full() -> void:
	_full.draw_rect(Rect2(Vector2.ZERO, _full.size), Color(0.05, 0.06, 0.1, 0.82))
	_draw_map(_full, _fit(), true)
	var font := ThemeDB.fallback_font
	var help := "Where you've been. Click a place (A) to go back there; right click (B) to point at it in what you say. LB/RB pick a place; Tab or View closes."
	_full.draw_string(font, Vector2(24, _full.size.y - 24), help, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.8))


## Where a place's name goes: right of its dot, or left of it where it would run off the map's right
## edge (a name by the edge was cut off: Russell, 22 Dec), never off its left.
static func label_at(dot: Vector2, width: float, map_width: float) -> Vector2:
	var x := dot.x + 10.0
	if x + width > map_width - 4.0:
		x = maxf(dot.x - 10.0 - width, 4.0)
	return Vector2(x, dot.y + 5.0)


func _draw_map(on: Control, fit: Dictionary, full_size: bool) -> void:
	var drawn := layout()
	for link in drawn["links"]:
		on.draw_line(_on(fit, link[0]), _on(fit, link[1]), LINE, 3.0 if full_size else 2.0, true)
	var you := _on(fit, drawn["you"])
	var font := ThemeDB.fallback_font
	var font_size := 20 if full_size else 13
	for k in drawn["spots"].size():
		var at := _on(fit, drawn["spots"][k]["at"])
		var picked: bool = full_size and k == _picked
		on.draw_circle(at, (9.0 if picked else 6.0) if full_size else 4.5, Color.WHITE if picked else PLACE)
		var called: String = drawn["spots"][k]["called"]
		var label := label_at(at, font.get_string_size(called, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x, on.size.x)
		on.draw_string_outline(font, label, called, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color.BLACK)
		on.draw_string(font, label, called, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
	var facing: Vector3 = -game.ride.camera.global_basis.z if game.ride != null else Vector3.FORWARD
	var ahead := Vector2(facing.x, facing.z).normalized().rotated(float(fit.get("turn", 0.0))) if Vector2(facing.x, facing.z).length() > 0.01 else Vector2.UP
	on.draw_colored_polygon(PackedVector2Array([you + ahead * 12.0, you + ahead.rotated(2.5) * 8.0, you + ahead.rotated(-2.5) * 8.0]), YOU)
	if game.world.data.has("north"):
		_draw_north(on, font, font_size)


## N at the top of the map, the map turned so north's up (once the storyteller's said which way they face).
static func _draw_north(on: Control, font: Font, font_size: int) -> void:
	var north := Vector2.UP
	var at := on.size / 2.0 + north * (minf(on.size.x, on.size.y) / 2.0 - font_size)
	var size := font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size + 2)
	var corner := at - Vector2(size.x / 2.0, -size.y / 3.0)
	on.draw_colored_polygon(PackedVector2Array([at - north * font_size * 1.4, at - north * font_size * 0.8 + north.orthogonal() * 4.0, at - north * font_size * 0.8 - north.orthogonal() * 4.0]), Color.WHITE)
	on.draw_string_outline(font, corner, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size + 2, 5, Color.BLACK)
	on.draw_string(font, corner, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size + 2, Color.WHITE)
