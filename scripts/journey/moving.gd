extends Node3D
## A thing seen on the way that moves (M11, scenery.gd): it holds the built thing and moves it,
## so nothing passed is a statue.
## - "circle": a bird wheels round where it was put, rising and dipping a little, facing the way
##   it flies; a flock's birds each on their own circle, so they swirl.
## - "graze": a creature by the way turns its head this way and that and wanders a step or two.
## Each starts somewhere along its own cycle (from where it stands), so a herd doesn't move as one.

## "circle" or "graze".
@export var how := "circle"
## How far it goes from where it was put (metres).
@export var reach := 8.0

var _centre := Vector3.ZERO
var _turn := 0.0
var _clock := 0.0
## Radians a second round the circle (negative: the other way round).
var _speed := 0.5


func _ready() -> void:
	_centre = position
	_turn = rotation.y
	var seed_from := absf(position.x * 12.9898 + position.z * 78.233)
	_clock = fmod(seed_from, 60.0)
	_speed = (0.35 + fmod(seed_from, 0.3)) * (1.0 if int(seed_from) % 2 == 0 else -1.0)
	_step(0.0)


func _process(delta: float) -> void:
	_step(delta)


func _step(delta: float) -> void:
	_clock += delta
	if how == "circle":
		var angle := _clock * _speed
		position = _centre + Vector3(cos(angle) * reach, sin(_clock * 0.7) * 0.8, sin(angle) * reach)
		# Facing the way it's going (things face +z): along the circle's tangent.
		var ahead := Vector3(-sin(angle), 0, cos(angle)) * signf(_speed)
		rotation.y = atan2(ahead.x, ahead.z)
	else:
		position = _centre + Vector3(sin(_clock * 0.13) * reach, 0, cos(_clock * 0.11) * reach * 0.6)
		rotation.y = _turn + sin(_clock * 0.4) * 0.6
