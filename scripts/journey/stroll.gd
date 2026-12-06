extends RefCounted
# gdlint: disable=max-line-length
## Walking round a place on foot (M10): "go to the chapel" steps down from the carriage and walks
## there at eye height, round what's in the way, and stops facing it; leaving walks back to the
## carriage first. The journey (journey.gd) asks it where the eye is and what it's looking at while
## it's away from the carriage; a path is a line of points a metre apart (route()).
##
##   stroll.go(Stroll.route(from, to, obstacles, height), look_at)   # then step(delta) each frame

## Walking pace (brisk: a place is up to 80 m across), the eye above the ground, how far it takes
## to get going and to stop, and how much room it leaves round things.
const SPEED := 3.4
const EYE := 1.65
const EASE := 3.0
const CLEAR := 1.4
## Most detours round things in the way.
const MOST_DETOURS := 5

## "" (on the carriage), "out" (walking somewhere), "there" (standing at it), "back" (walking back).
var state := ""
## The id of the thing walked to ("" when walking back).
var target := ""
var _points: Array = []
var _at: Array = []
var _total := 0.0
var _along := 0.0
var _look := Vector3.ZERO
var _time := 0.0


func away() -> bool:
	return state != ""


func walking() -> bool:
	return state == "out" or state == "back"


## Starts walking along points (world, eye height) to look at `look` at the end. out: to something
## (state "there" at the end); else back to the carriage (state "" at the end).
func go(points: Array, look: Vector3, out := true, to := "") -> void:
	_points = points
	_at = [0.0]
	for i in range(1, points.size()):
		_at.append(float(_at[-1]) + (points[i] as Vector3).distance_to(points[i - 1]))
	_total = float(_at[-1])
	_along = 0.0
	_look = look
	state = "out" if out else "back"
	target = to


## A frame's walking. True when it's just got there (or back).
func step(delta: float) -> bool:
	if not walking():
		return false
	_time += delta
	var pace := SPEED * clampf(minf(_along + 0.5, _total - _along) / EASE, 0.3, 1.0)
	_along = minf(_along + pace * delta, _total)
	if _along >= _total - 0.01:
		state = "there" if state == "out" else ""
		if state == "":
			target = ""
		return true
	return false


## Metres walked, and still to go.
func walked() -> float:
	return _along


func left() -> float:
	return _total - _along


func eye() -> Vector3:
	var p := _point(_along)
	if walking():
		p.y += sin(_time * 7.0) * 0.025
	return p


## Where the walker looks: along the way, turning to what they're walking to over the last few
## metres; at it, once there.
func ahead() -> Vector3:
	if state == "there":
		return _look
	var along := _point(_along + 5.0)
	along.y = eye().y - 0.3
	if eye().distance_to(along) < 0.5:
		return _look
	return along.lerp(_look, 1.0 - smoothstep(0.0, 8.0, _total - _along)) if state == "out" else along


func _point(d: float) -> Vector3:
	if _points.is_empty():
		return Vector3.ZERO
	if d <= 0.0:
		return _points[0]
	for i in range(1, _points.size()):
		if d <= float(_at[i]):
			var t := (d - float(_at[i - 1])) / maxf(float(_at[i]) - float(_at[i - 1]), 0.0001)
			return (_points[i - 1] as Vector3).lerp(_points[i], t)
	return _points[-1]


## A walk from `from` to `to` (world points; their y is ignored after the first, which is where the
## eye starts), round obstacles ([{"c": Vector2 (x, z), "r": radius}]), at EYE above the ground
## (height: Callable(Vector2 x, z) -> ground y). Points a metre apart; the first few step down
## from the carriage's seat.
static func route(from: Vector3, to: Vector3, obstacles: Array, height: Callable) -> Array:
	var corners: Array = [Vector2(from.x, from.z), Vector2(to.x, to.z)]
	for detour in MOST_DETOURS:
		var added := false
		for i in corners.size() - 1:
			var a: Vector2 = corners[i]
			var b: Vector2 = corners[i + 1]
			var hit := _first_in_the_way(a, b, obstacles)
			if hit.is_empty():
				continue
			var c: Vector2 = hit["c"]
			var nearest := Geometry2D.get_closest_point_to_segment(c, a, b)
			var side := (nearest - c).normalized() if nearest.distance_to(c) > 0.05 else (b - a).normalized().orthogonal()
			corners.insert(i + 1, c + side * (float(hit["r"]) + CLEAR + 0.8))
			added = true
			break
		if not added:
			break
	var points := []
	for i in corners.size() - 1:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[i + 1]
		var steps := maxi(1, ceili(a.distance_to(b)))
		for k in steps:
			var p := a.lerp(b, float(k) / steps)
			points.append(Vector3(p.x, float(height.call(p)) + EYE, p.y))
	var end: Vector2 = corners[-1]
	points.append(Vector3(end.x, float(height.call(end)) + EYE, end.y))
	# Stepping down from the seat over the first two metres.
	for k in mini(3, points.size()):
		var p: Vector3 = points[k]
		points[k] = Vector3(p.x, lerpf(from.y, p.y, k / 2.0), p.z)
	return points


## The obstacle nearest a that the line a to b passes too close to ({} if none). One the walk starts
## or ends inside doesn't count.
static func _first_in_the_way(a: Vector2, b: Vector2, obstacles: Array) -> Dictionary:
	var best := {}
	var best_d := INF
	for each in obstacles:
		var c: Vector2 = each["c"]
		var r := float(each["r"]) + CLEAR
		if c.distance_to(a) < r or c.distance_to(b) < r:
			continue
		if c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)) < r and c.distance_to(a) < best_d:
			best = each
			best_d = c.distance_to(a)
	return best
