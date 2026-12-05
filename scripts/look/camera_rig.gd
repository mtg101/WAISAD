extends Camera3D
## The traveller's eye: stands still and turns slowly from side to side across the place, as if
## looking round on arrival (the PoC has no walking). aim() sets where it stands, what it looks at
## (the middle of the turn) and how far it turns either way.

## Seconds for one turn there and back.
const PERIOD := 48.0

var stand := Vector3.ZERO
var middle := Vector3.FORWARD
var sweep := 20.0
## Seconds into the turn (it starts looking at the middle).
var time := 0.0


func aim(at: Vector3, look: Vector3, sweep_degrees: float) -> void:
	stand = at
	middle = look
	sweep = sweep_degrees
	time = 0.0
	_turn()


func _process(delta: float) -> void:
	time += delta
	_turn()


func _turn() -> void:
	if not is_inside_tree():
		return
	var ahead := (middle - stand)
	var yaw := deg_to_rad(sweep) * sin(TAU * time / PERIOD)
	look_at_from_position(stand, stand + ahead.rotated(Vector3.UP, yaw))
