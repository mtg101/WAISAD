extends Node3D
# gdlint: disable=max-line-length
## A scene the storyteller designed (Designer: M11, "make anything"), built from simple shapes: the
## ground in its colour, water if there's some, a road for scale, and each kind of thing
## (PartBuilder) as many times as it says, arranged as it says, round MIDDLE. Or only the first
## thing, alone. Used by the rig (scripts/rig/rig.gd) and the try-out's pictures (compose.gd).
##
##   var view := MadeScene.new(); add_child(view)
##   var framed := view.show_made(made, false)   # {"middle": Vector3, "reach": float}: where to look, and how far

const PartBuilder = preload("res://scripts/make/part_builder.gd")

const MIDDLE := Vector3(0, 0, -40)
const MOST := 40
const GROUNDS := {"grass": Color(0.36, 0.44, 0.22), "mud": Color(0.3, 0.25, 0.16), "swamp": Color(0.27, 0.3, 0.18), "sand": Color(0.8, 0.72, 0.5),
	"snow": Color(0.92, 0.93, 0.96), "ice": Color(0.78, 0.86, 0.92), "stone": Color(0.5, 0.5, 0.48), "dirt": Color(0.45, 0.35, 0.22), "water": Color(0.2, 0.35, 0.45)}

var _water_size := 0.0
var _rng := RandomNumberGenerator.new()


func show_made(made: Dictionary, alone: bool) -> Dictionary:
	for child in get_children():
		child.queue_free()
	_rng.seed = 1
	_water_size = 0.0
	var scene: Dictionary = made.get("scene", {})
	_ground(scene)
	var reach := 8.0
	var kinds: Array = scene.get("things", [])
	if alone:
		kinds = kinds.slice(0, 1)
	for kind in kinds:
		var design: Dictionary = made.get("things", {}).get(kind.get("name", ""), {})
		if design.is_empty():
			continue
		var size := clampf(float(kind.get("size_m", 3.0)), 0.3, 120.0)
		var one := PartBuilder.build(design, size)
		var spots := [MIDDLE] if alone else _spots(str(kind.get("arrangement", "one")), clampi(int(kind.get("count", 1)), 1, MOST), size)
		for spot in spots:
			var copy: Node3D = one.duplicate()
			copy.position = spot
			copy.rotation.y = _rng.randf_range(-PI, PI) if spots.size() > 1 else -0.6
			add_child(copy)
			reach = size * 0.75 if alone else maxf(reach, (spot - MIDDLE).length() + size)
		one.free()
	return {"middle": MIDDLE + Vector3(0, reach * (0.35 if alone else 0.1), 0), "reach": reach}


func _spots(arrangement: String, count: int, size: float) -> Array:
	var out := []
	var gap := size * 1.4
	for i in count:
		var at := MIDDLE
		match arrangement:
			"row":
				at += Vector3((i - (count - 1) / 2.0) * gap, 0, 0)
			"ring":
				var angle := TAU * i / count
				var radius := maxf(gap * count / TAU, size)
				at += Vector3(cos(angle), 0, sin(angle)) * radius
			"grid":
				var side := ceili(sqrt(count))
				at += Vector3((i % side - (side - 1) / 2.0) * gap, 0, (int(i / float(side)) - (side - 1) / 2.0) * gap)
			"cluster":
				at += Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * gap * sqrt(count)
			"along_the_road":
				at = Vector3((6.0 + size * 0.5) * (1 if i % 2 == 0 else -1), 0, -10.0 - int(i / 2.0) * gap * 1.5)
			"in_the_water":
				var radius := _water_size * 0.45
				at += Vector3(_rng.randf_range(-radius, radius), -size * 0.25, _rng.randf_range(-radius, radius))
			"in_the_air":
				at += Vector3((i - (count - 1) / 2.0) * gap, 12.0 + size * 0.3, 0)
			"one":
				at += Vector3((i - (count - 1) / 2.0) * gap, 0, 0)
			_:
				at += Vector3(_rng.randf_range(-35, 35), 0, _rng.randf_range(-30, 25))
		out.append(at)
	return out


func _ground(scene: Dictionary) -> void:
	var kind := str(scene.get("ground", "grass"))
	_plane(Vector2(600, 600), Vector3.ZERO, PartBuilder.tempered(str(scene.get("ground_colour", "")), GROUNDS.get(kind, GROUNDS["grass"])), 0.95)
	_plane(Vector2(5, 600), Vector3(0, 0.02, 0), Color(0.42, 0.33, 0.22), 0.95)
	var water := clampf(float(scene.get("water", 0.0)), 0.0, 1.0)
	if kind == "water":
		water = 1.0
	if water > 0.02:
		_water_size = sqrt(water) * 110.0
		_plane(Vector2(_water_size, _water_size), MIDDLE + Vector3(0, 0.05, 0), PartBuilder.tempered(str(scene.get("water_colour", "")), Color(0.2, 0.35, 0.4)), 0.15)


func _plane(size: Vector2, at: Vector3, colour: Color, rough: float) -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	ground.mesh = plane
	var paint := StandardMaterial3D.new()
	paint.albedo_color = colour
	paint.roughness = rough
	ground.material_override = paint
	ground.position = at
	add_child(ground)
