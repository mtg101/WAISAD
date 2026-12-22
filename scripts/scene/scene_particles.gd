extends RefCounted
## Particles moving (the world going on, Russell 22 Dec; till then a still picture): little specks
## through the air, or rising or falling from the top of the thing they come from, as fast as the
## answer's fall_m_s says (less than 0 rises), as thick as its per_m3. Rising from a thing (smoke from
## a chimney), they drift downwind (the shader global wind_direction), spread and fade as they go up;
## falling from one (leaves off a tree), they drop to the ground; from no thing drawn, they move
## through the scene round its middle (what's everywhere is the weather's: SceneWeather, round the
## traveller). The drawer reads the answer; this only lays them out and lets them go.

## How high what rises from a thing goes (m), and how wide it spreads by the top (times as wide).
const RISE_M := 25.0
const SPREAD := 4.0
## How hard the wind pushes what rises (m/s each second), and how fast what's said not to fall drifts.
const WIND_PUSH := 0.35
const DRIFT_M_S := 0.3
## The box what comes from no thing drawn moves through (m), round the scene's middle.
const EVERYWHERE := Vector3(120.0, 30.0, 120.0)


## The specks: from a thing's top (source; Vector3.INF for none, round middle), as many as per_m3
## says over the space they move through (at most `most`), already moving when shown.
static func moving(colour: Color, fall: float, per_m3: float, source: Vector3, middle: Vector3, most: int, _rng: RandomNumberGenerator) -> Node3D:
	var specks := CPUParticles3D.new()
	specks.name = "Particles"
	specks.gravity = Vector3.ZERO
	specks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var speed := absf(fall)
	var space := EVERYWHERE if source == Vector3.INF else Vector3(8.0, RISE_M, 8.0)
	specks.amount = clampi(int(per_m3 * space.x * space.y * space.z), 1, most)
	if source == Vector3.INF:
		specks.position = middle + Vector3.UP * EVERYWHERE.y * 0.5
		specks.emission_box_extents = EVERYWHERE * 0.5
		specks.lifetime = 20.0 if speed < DRIFT_M_S else EVERYWHERE.y / speed
		specks.direction = Vector3.DOWN if fall > 0.0 else (Vector3.UP if fall < 0.0 else Vector3.RIGHT)
		specks.spread = 180.0 if speed < DRIFT_M_S else 6.0
	else:
		specks.position = source
		specks.emission_box_extents = Vector3(0.6, 0.3, 0.6)
		var how_far := RISE_M if fall < 0.0 else maxf(source.y, 2.0)
		specks.lifetime = clampf(how_far / maxf(speed, DRIFT_M_S), 1.0, 30.0)
		specks.direction = Vector3.UP if fall <= 0.0 else Vector3.DOWN
		specks.spread = 12.0
		if fall <= 0.0:
			var wind: Vector2 = ProjectSettings.get_setting("shader_globals/wind_direction", {}).get("value", Vector2(0.9, 0.35))
			specks.gravity = Vector3(wind.x, 0.0, wind.y).normalized() * WIND_PUSH  # bent downwind as it rises
			var wider := Curve.new()
			wider.add_point(Vector2(0.0, 1.0))
			wider.add_point(Vector2(1.0, SPREAD))
			wider.max_value = SPREAD
			specks.scale_amount_curve = wider
	specks.initial_velocity_min = maxf(speed, DRIFT_M_S) * 0.8
	specks.initial_velocity_max = maxf(speed, DRIFT_M_S) * 1.2
	specks.preprocess = specks.lifetime  # already going when it's shown
	var fading := Gradient.new()
	fading.set_color(0, colour)
	fading.set_color(1, Color(colour, 0.0 if source != Vector3.INF and fall <= 0.0 else colour.a))
	specks.color_ramp = fading
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.06, clampf(0.06 + speed * 0.06, 0.06, 0.8), 0.06) if source == Vector3.INF or fall > 0.0 else Vector3(0.25, 0.25, 0.25)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = paint
	specks.mesh = mesh
	return specks
