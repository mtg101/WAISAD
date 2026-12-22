extends Node
# gdlint: disable=max-line-length
## Things move as they're said (Russell, 22 Dec: still seagulls look like they're falling out of the
## sky). The language gives each thing a path (its `path.kind`, one of the language's own five ways
## anything moves, with its speed, heading and distance), and this moves each piece of it so, every
## frame; the drawer lays them out where they start (its `home`, kept on the piece), and nothing here
## decides how a thing moves: the answer says (golden rules 3 and 4).
## - flying or going round in circles: each one wheels round its spot, its own start round the circle
##   and a little nearer or further, banking into the turn; up in the air, a squash and bob that reads
##   as flapping from afar (real wings need shapes with joints: later).
## - passing across and away: across the scene, heading_deg from the way ahead, for for_m, then round
##   again from the start (shrinking away at the end and growing in at the start, not popping).
## - following the traveller: once the traveller comes near, it keeps beside them for for_m, then stays.
## - spinning in place: the whole thing turns when nothing narrower spins; a part of it (what_spins:
##   a windmill's sails) can't be turned alone in a made shape, so it stays still till parts can.
## - swinging or flapping in place (draft 44): it sways back and forth from its top (washing, a sign, a flag).
## - still: left as drawn (a cat in a village).
## Draft 44 also says how long after the scene's there it starts (starts_after_s: a cart leaving the
## yard later), and what it does when the traveller comes near it or looks at it (inspecting it):
## its path's when_near (scatters, flies away, looks up, comes over, within near_m); it does it once,
## then stays where it got to (flown away: gone). Never waiting for the traveller (golden rule 5).
## A child of the game; reads the ride's scenes, each "Made" node's `placed` beside its answer's things.

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
## The language's ways of moving (scripts/narration/language.gd's path), read here, never chosen.
const FLYING := "flying or going round in circles"
const PASSING := "passing across and away"
const FOLLOWING := "following the traveller"
const SPINNING := "spinning in place"
const SWINGING := "swinging or flapping in place"
## What a thing does when the traveller comes near (draft 44's when_near), read here, never chosen.
const SCATTERS := "scatters"
const FLIES_AWAY := "flies away"
const LOOKS_UP := "looks up"
const COMES_OVER := "comes over"
## A circle's size (m) when the group gives none (from the thing's size), and its least and most.
const CIRCLE_BY_SIZE := 6.0
const LEAST_CIRCLE_M := 6.0
const MOST_CIRCLE_M := 30.0
## How far into a turn a flier leans (degrees); how high above the ground it counts as up in the air (m).
const BANK_DEG := 20.0
const ALOFT_M := 0.5
## Flapping: how much it squashes, how far it bobs (m), and how fast (beats a second for a thing 1 m across).
const FLAP := 0.15
const FLAP_BOB_M := 0.15
const FLAP_HZ := 2.0
## How fast when the answer says 0 (m/s): a flier, something passing, something spinning (its edge).
const FLYING_M_S := 5.0
const PASSING_M_S := 1.5
const SPINNING_M_S := 1.0
## How far something passes across when for_m is 0, and how far it grows in and shrinks away (m).
const ACROSS_M := 120.0
const EASE_M := 5.0
## How near the traveller comes before something starts following (m), how far it keeps beside them
## at most, and how far it follows when for_m is 0.
const FOLLOW_NEAR_M := 20.0
const FOLLOW_BESIDE_M := 6.0
const FOLLOW_M := 100.0
## Swinging: how far either way (degrees), and how fast (swings a second, more the faster it's said).
const SWING_DEG := 15.0
const SWING_HZ := 0.5
## Reacting: how near counts when near_m is 0 (m); scattering (how far, m, and how long, s); flying
## away (how far off and up, m, how long, s); looking (how long it looks, s); coming over (walking
## pace, m/s, and how near it stops, m).
const NOTICE_M := 12.0
const SCATTER_M := 8.0
const SCATTER_S := 1.5
const FLY_OFF_M := 40.0
const FLY_UP_M := 25.0
const FLY_S := 5.0
const LOOK_S := 4.0
const WALK_M_S := 1.5
const COME_M := 3.0

var ride: Node
## Seconds since it started: the clock every movement keeps time by.
var clock := 0.0
## What the traveller's looking at (the game's SceneInspect, its `held`), found when first needed.
var _inspect: Node = null


func _ready() -> void:
	var game := get_parent()
	if ride == null and game != null:
		ride = game.get("ride")


func _process(delta: float) -> void:
	step(delta)


## Moves every piece of every thing that moves, `delta` seconds on.
func step(delta: float) -> void:
	clock += delta
	if ride == null:
		return
	for scene in ride.scenes:
		var node := scene["node"] as Node3D
		var made := node.get_node_or_null("Made") if is_instance_valid(node) else null
		if made == null:
			continue
		var placed: Array = made.get_meta("placed", [])
		var things: Array = scene["answer"].get("things", [])
		if placed.size() != things.size():
			continue  # (drawn from another answer than this one: left be)
		for i in placed.size():
			if is_instance_valid(placed[i]) and things[i] is Dictionary:
				_move_thing(placed[i], things[i], node)


func _move_thing(group: Node3D, thing: Dictionary, scene_node: Node3D) -> void:
	var path: Dictionary = thing.get("path", {}) if thing.get("path", {}) is Dictionary else {}
	var kind := str(path.get("kind", "still"))
	var near: Dictionary = path.get("when_near", {}) if path.get("when_near", {}) is Dictionary else {}
	var reacts := str(near.get("does", "")) in [SCATTERS, FLIES_AWAY, LOOKS_UP, COMES_OVER]  # list-check: not content (the language's primitives: what anything does as the traveller comes)
	var moves := kind in [FLYING, PASSING, FOLLOWING, SPINNING, SWINGING]  # list-check: not content (the language's primitives: how anything moves)
	if not moves and not reacts:
		return
	var at: Dictionary = thing.get("at", {}) if thing.get("at", {}) is Dictionary else {}
	var way_heading := 0.0
	if kind == PASSING and scene_node.has_meta("way"):
		way_heading = float(SceneDrawer.place_of(at, scene_node.get_meta("way"))[1])
	var after := maxf(SceneDrawer._num(path.get("starts_after_s", 0.0)), 0.0)
	var k := 0
	for piece in group.get_children():
		if not piece is Node3D or piece is Label3D:
			continue
		if not piece.has_meta("home"):
			piece.set_meta("home", (piece as Node3D).transform)
			piece.set_meta("phase", _phase(thing, k))
			piece.set_meta("born", clock)
		k += 1
		if piece.has_meta("reacted_at"):
			(piece as Node3D).transform = reacted(str(near["does"]), piece.get_meta("from"), piece.get_meta("to"), clock - float(piece.get_meta("reacted_at")), thing)
			continue
		if reacts and _noticed(piece, SceneDrawer._num(near.get("near_m", 0.0))):
			piece.set_meta("reacted_at", clock)
			piece.set_meta("from", (piece as Node3D).transform)
			var traveller := group.to_local(ride.vehicle.global_position) if ride.get("vehicle") != null and ride.vehicle.is_inside_tree() else (piece as Node3D).position + Vector3.FORWARD
			piece.set_meta("to", Vector3(traveller.x - (piece as Node3D).position.x, 0.0, traveller.z - (piece as Node3D).position.z))
			continue
		var t := clock - float(piece.get_meta("born")) - after
		if not moves or t < 0.0:
			continue  # still, or not yet off
		if kind == FOLLOWING:
			_follow(piece, path)
		else:
			(piece as Node3D).transform = moved(kind, piece.get_meta("home"), thing, float(piece.get_meta("phase")), t, way_heading)


## Whether the traveller's noticed by this piece: come within near_m (NOTICE_M when 0), or looking at it.
func _noticed(piece: Node3D, near_m: float) -> bool:
	if _inspect == null:
		for child in get_parent().get_children() if get_parent() != null else []:
			if child != self and "held" in child:
				_inspect = child
	if _inspect != null and _inspect.get("held") == piece:
		return true
	var vehicle: Node3D = ride.get("vehicle")
	return vehicle != null and vehicle.is_inside_tree() and piece.global_position.distance_to(vehicle.global_position) <= (near_m if near_m > 0.0 else NOTICE_M)


## Where a piece is `since` seconds after it noticed the traveller (`to`: from it to them, level),
## from where it was then: scattering away, flying off and gone, turning to look a while and back, or
## coming over to them.
static func reacted(does: String, from: Transform3D, to: Vector3, since: float, thing: Dictionary) -> Transform3D:
	var scale := from.basis.get_scale()
	var toward := to.normalized() if to.length() > 0.01 else Vector3.FORWARD
	var size := SceneDrawer._vec(thing.get("size_m", []), Vector3.ONE)
	var facing := toward
	var origin := from.origin
	var k := 0.0
	if does == SCATTERS:
		k = clampf(since / SCATTER_S, 0.0, 1.0)
		facing = -toward
		origin += -toward * SCATTER_M * (1.0 - pow(1.0 - k, 2.0))
	elif does == FLIES_AWAY:
		k = since / FLY_S
		facing = -toward
		origin += -toward * FLY_OFF_M * k + Vector3.UP * FLY_UP_M * k * k
		var beat := since * FLAP_HZ / clampf(maxf(size.x, size.z), 0.3, 3.0)
		scale.y *= 1.0 + FLAP * sin(beat * TAU)
		if k >= 1.0:
			scale = Vector3.ONE * 0.001  # gone
	elif does == LOOKS_UP:
		if since > LOOK_S:
			return from  # back as it was
	elif does == COMES_OVER:
		origin += toward * minf(since * WALK_M_S, maxf(to.length() - COME_M, 0.0))
	return Transform3D(Basis(Vector3.UP, atan2(-facing.z, facing.x)) * Basis.from_scale(scale), origin)


## Where one piece is `t` seconds on, moving as `kind` says from where it was drawn (`home`): circling,
## passing across or spinning. `phase` (0 to 1) is its own, so a flock isn't in step.
static func moved(kind: String, home: Transform3D, thing: Dictionary, phase: float, t: float, way_heading := 0.0) -> Transform3D:
	var path: Dictionary = thing.get("path", {}) if thing.get("path", {}) is Dictionary else {}
	var speed := SceneDrawer._num(path.get("speed_m_s", 0.0))
	var scale := home.basis.get_scale()
	var size := SceneDrawer._vec(thing.get("size_m", []), Vector3.ONE)
	var at: Dictionary = thing.get("at", {}) if thing.get("at", {}) is Dictionary else {}
	var aloft := SceneDrawer._num(at.get("height_m", 0.0)) >= ALOFT_M
	if kind == SWINGING:
		# From its top: what hangs swings from where it hangs.
		var pivot := home.origin + Vector3.UP * size.z
		var axis := (home.basis * Vector3.RIGHT).normalized()
		var swing := Basis(axis, deg_to_rad(SWING_DEG) * sin(TAU * (t * clampf(SWING_HZ + speed * 0.25, 0.3, 2.5) + phase)))
		return Transform3D(swing * home.basis, pivot + swing * (home.origin - pivot))
	if kind == SPINNING:
		if str(path.get("what_spins", "")).strip_edges() != "":
			return home  # a part spins: can't be turned alone yet
		var turn := t * (speed if speed > 0.0 else SPINNING_M_S) / maxf(maxf(size.x, size.z) * 0.5, 0.5)
		return Transform3D(Basis(Vector3.UP, turn) * home.basis, home.origin)
	var origin := home.origin
	var heading := Vector3.RIGHT
	var shrink := 1.0
	var bank := 0.0
	if kind == FLYING:
		var extent := SceneDrawer._num(thing.get("extent_m", 0.0))
		var radius := clampf(extent * 0.5 if extent > 0.0 else maxf(size.x, size.z) * CIRCLE_BY_SIZE, LEAST_CIRCLE_M, MOST_CIRCLE_M)
		radius *= 0.7 + 0.6 * fposmod(phase * 7.31, 1.0)
		var angle := phase * TAU + t * (speed if speed > 0.0 else FLYING_M_S) / radius
		var out := Vector3(cos(angle), 0.0, sin(angle))
		origin = home.origin + out * radius
		heading = Vector3(-sin(angle), 0.0, cos(angle))
		bank = deg_to_rad(BANK_DEG)
		# Leaning in: the side its top tips to is the circle's middle.
		var side := Basis(Vector3.UP, atan2(-heading.z, heading.x)) * Vector3.BACK
		bank *= signf(side.dot(-out)) if side.dot(-out) != 0.0 else 1.0
	elif kind == PASSING:
		var across := SceneDrawer._num(path.get("for_m", 0.0))
		across = across if across > 0.0 else ACROSS_M
		var a := deg_to_rad(way_heading + SceneDrawer._num(path.get("heading_deg", 0.0)))
		heading = Vector3(cos(a), 0.0, sin(a))
		var gone := fposmod(t * (speed if speed > 0.0 else PASSING_M_S) + phase * across, across)
		origin = home.origin + heading * (gone - across * 0.5)
		shrink = clampf(minf(gone, across - gone) / EASE_M, 0.0, 1.0)
	if aloft:
		var beat := t * FLAP_HZ / clampf(maxf(size.x, size.z), 0.3, 3.0) + phase
		scale.y *= 1.0 + FLAP * sin(beat * TAU)
		origin.y += FLAP_BOB_M * sin(beat * TAU - 1.0)
	var basis := Basis(Vector3.UP, atan2(-heading.z, heading.x)) * Basis(Vector3.RIGHT, bank) * Basis.from_scale(scale * maxf(shrink, 0.001))
	return Transform3D(basis, origin)


## Following the traveller: once they come near, kept where it was beside them (no further than
## FOLLOW_BESIDE_M), facing as they do, till they've gone for_m; then it stays where it got to.
func _follow(piece: Node3D, path: Dictionary) -> void:
	var vehicle: Node3D = ride.get("vehicle")
	if vehicle == null or not vehicle.is_inside_tree():
		return
	if not piece.has_meta("following_from"):
		if piece.global_position.distance_to(vehicle.global_position) > FOLLOW_NEAR_M:
			return
		var beside := vehicle.to_local(piece.global_position)
		piece.set_meta("beside", beside.limit_length(FOLLOW_BESIDE_M))
		piece.set_meta("following_from", float(ride.along))
	var far := SceneDrawer._num(path.get("for_m", 0.0))
	if float(ride.along) - float(piece.get_meta("following_from")) > (far if far > 0.0 else FOLLOW_M):
		return
	var scale: Vector3 = (piece.get_meta("home") as Transform3D).basis.get_scale()
	piece.global_transform = Transform3D(Basis(vehicle.global_basis.get_rotation_quaternion()) * Basis.from_scale(scale), vehicle.to_global(piece.get_meta("beside")))


## Each one's own place in its movement (0 to 1), the same each time it's drawn.
static func _phase(thing: Dictionary, k: int) -> float:
	var own := RandomNumberGenerator.new()
	own.seed = hash("%s %d" % [str(thing.get("id", thing.get("what", ""))), k])  # (the hashes of "gulls 0" and "gulls 1" are close: a flock in step)
	return own.randf()
