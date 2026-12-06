extends Node3D
# gdlint: disable=max-line-length
## The time of day and the weather, and everything they change: the sun (or the moon), the painted
## sky, the ambient light, fog and haze, the colour grade and bloom, rain, wind in the plants, wet
## surfaces, lamps and lit windows, lightning. Times: day, dusk, night. Weather: clear (a blue sky
## with a few small clouds, bright sun), cloudy (grey, no rain), rain, storm (dark, heavy rain, wind
## and lightning), fog.
##
## A look is a flat dictionary of numbers and colours (settings()), so any two can be blended, and
## set_state() moves smoothly from the look on screen to a new one. The time sets the light; the
## weather greys it (overcast), thickens the fog, dims the sun and brings rain and wind.
##
## Lights in the "lamps" group (lanterns, lit windows) are scaled by the look's "lamps", from their
## own meta "energy". Plants and glass get the wind, wetness and window glow through global shader
## uniforms (project.godot).

const SKY_SHADER := preload("res://shaders/painted_sky.gdshader")

const TIMES_OF_DAY := ["day", "dusk", "night"]
const WEATHERS := ["clear", "cloudy", "rain", "storm", "fog"]

## The light for each time of day, in clear weather.
const TIME_LOOKS := {
	"day": {
		"sun_pitch": -50.0, "sun_yaw": -60.0, "sun_color": Color(1.0, 0.95, 0.86), "sun_energy": 1.3,
		"ambient_color": Color(0.62, 0.7, 0.86), "ambient_energy": 0.7,
		"sky_top": Color(0.32, 0.52, 0.82), "sky_horizon": Color(0.78, 0.85, 0.9), "sky_ground": Color(0.42, 0.45, 0.4),
		"cloud_color": Color(1.0, 0.98, 0.95), "cloud_shade": Color(0.68, 0.72, 0.82), "sun_size": 0.02, "stars": 0.0,
		"fog_color": Color(0.74, 0.81, 0.9), "fog_density": 0.003,
		"lamps": 0.0, "window_glow": 0.0,
		"exposure": 1.0, "saturation": 1.0, "contrast": 1.04, "glow": 0.25,
		"lift": Color(0.02, 0.03, 0.06), "gain": Color(1.0, 0.98, 0.93),
	},
	"dusk": {
		"sun_pitch": -9.0, "sun_yaw": -60.0, "sun_color": Color(1.0, 0.66, 0.44), "sun_energy": 0.9,
		"ambient_color": Color(0.5, 0.5, 0.7), "ambient_energy": 0.62,
		"sky_top": Color(0.22, 0.28, 0.5), "sky_horizon": Color(0.9, 0.62, 0.46), "sky_ground": Color(0.3, 0.27, 0.3),
		"cloud_color": Color(0.98, 0.72, 0.56), "cloud_shade": Color(0.4, 0.36, 0.5), "sun_size": 0.035, "stars": 0.0,
		"fog_color": Color(0.6, 0.5, 0.56), "fog_density": 0.006,
		"lamps": 0.7, "window_glow": 0.65,
		"exposure": 0.95, "saturation": 1.0, "contrast": 1.06, "glow": 0.5,
		"lift": Color(0.05, 0.02, 0.07), "gain": Color(1.0, 0.92, 0.8),
	},
	"night": {
		"sun_pitch": -38.0, "sun_yaw": -110.0, "sun_color": Color(0.62, 0.72, 1.0), "sun_energy": 0.35,
		"ambient_color": Color(0.26, 0.32, 0.52), "ambient_energy": 0.45,
		"sky_top": Color(0.03, 0.05, 0.12), "sky_horizon": Color(0.12, 0.15, 0.27), "sky_ground": Color(0.05, 0.05, 0.07),
		"cloud_color": Color(0.27, 0.3, 0.4), "cloud_shade": Color(0.08, 0.09, 0.14), "sun_size": 0.012, "stars": 1.0,
		"fog_color": Color(0.12, 0.14, 0.22), "fog_density": 0.009,
		"lamps": 1.0, "window_glow": 1.0,
		"exposure": 1.2, "saturation": 0.9, "contrast": 1.05, "glow": 0.7,
		"lift": Color(0.01, 0.02, 0.06), "gain": Color(0.95, 0.96, 1.0),
	},
}

## What the weather does to that light: greys it (overcast), darkens the sky and fog (gloom), dims
## the sun, thickens the fog (and low mist), and brings rain, wet surfaces, wind and lightning.
## Clear was a third clouded until M8 ("we're in Manchester: there are always clouds"): a few small
## ones now.
const WEATHER_LOOKS := {
	"clear": {"gloom": 0.0, "overcast": 0.0, "cloud_cover": 0.1, "sun_dim": 1.0, "fog_add": 0.0, "fog_sky": 0.0, "mist": 0.0, "stars_seen": 1.0, "rain": 0.0, "wetness": 0.0, "wind": 0.3, "lightning": 0.0},
	"cloudy": {"gloom": 0.14, "overcast": 0.5, "cloud_cover": 0.85, "sun_dim": 0.3, "fog_add": 0.004, "fog_sky": 0.1, "mist": 0.0, "stars_seen": 0.15, "rain": 0.0, "wetness": 0.0, "wind": 0.55, "lightning": 0.0},
	"rain": {"gloom": 0.35, "overcast": 0.6, "cloud_cover": 0.95, "sun_dim": 0.35, "fog_add": 0.018, "fog_sky": 0.3, "mist": 0.0, "stars_seen": 0.0, "rain": 1.0, "wetness": 1.0, "wind": 0.9, "lightning": 0.0},
	"storm": {"gloom": 0.55, "overcast": 0.7, "cloud_cover": 1.0, "sun_dim": 0.2, "fog_add": 0.024, "fog_sky": 0.4, "mist": 0.0, "stars_seen": 0.0, "rain": 1.0, "wetness": 1.0, "wind": 1.0, "lightning": 1.0},
	"fog": {"gloom": 0.1, "overcast": 0.55, "cloud_cover": 0.75, "sun_dim": 0.45, "fog_add": 0.045, "fog_sky": 0.85, "mist": 0.12, "stars_seen": 0.0, "rain": 0.0, "wetness": 0.3, "wind": 0.1, "lightning": 0.0},
}
## Moods (sky_sights.gd's MOODS) as changes to the look: eerie is grey-green, dim and misty;
## cheerful warm, bright and clear; bleak drained and grey. Multiplied in, so night stays night.
const MOOD_LOOKS := {
	"eerie": {"saturation": 0.6, "contrast": 1.1, "sun": 0.7, "fog": 2.2, "mist": 0.18, "tint": Color(0.82, 0.95, 0.88)},
	"cheerful": {"saturation": 1.22, "contrast": 1.03, "sun": 1.15, "fog": 0.6, "mist": 0.0, "tint": Color(1.06, 1.0, 0.88)},
	"bleak": {"saturation": 0.5, "contrast": 0.97, "sun": 0.75, "fog": 1.5, "mist": 0.05, "tint": Color(0.9, 0.93, 0.98)},
}
## Lightning in a storm: a flash every so often (seconds, least and most), bright for a moment.
const LIGHTNING_EVERY := [4.0, 12.0]
const LIGHTNING_SECONDS := 0.35

const OVERCAST_GREY := Color(0.62, 0.65, 0.7)
## How thick a fog bank's fog is, at its thickest (on top of the weather's).
const FOG_BANK := 0.06
const GREYED := ["sky_top", "sky_horizon", "sky_ground", "cloud_color", "cloud_shade", "fog_color", "ambient_color"]

var time_of_day := "dusk"
var weather := "clear"
## Sights in the sky (sky_sights.gd: rainbow, aurora, shooting_stars, full_moon, red_sky), shown
## when the time and weather let them be seen.
var sights: Array = []
## Which way the rainbow is (level, in the world): set in front of the traveller as it appears.
var rainbow_toward := Vector3(0, 0, -1)
## The look on screen now.
var current := {}
## Fog of the place's own on top of the weather's (0 to 1): a fog bank on the way (journey.gd).
var extra_fog := 0.0:
	set(value):
		if absf(value - extra_fog) < 0.001:
			return
		extra_fog = value
		if environment != null and not current.is_empty():
			_apply(current)
var environment: Environment
var sun: DirectionalLight3D
var sky_material: ShaderMaterial
var rain: GPUParticles3D
var _rain_material: StandardMaterial3D
var _grade: Gradient
var _from := {}
var _to := {}
var _seconds := 0.0
var _elapsed := 0.0
## Lightning: seconds to the next flash, and how far through one (1 down to 0).
var _next_flash := 6.0
var _flash := 0.0


func _ready() -> void:
	_build()
	current = settings(time_of_day, weather, sights)
	_apply(current)


## Moves to a new time and weather over some seconds (0: at once). Unknown names keep the old one.
func set_state(time: String, sky: String, seconds := 4.0, seen: Array = []) -> void:
	time_of_day = time if TIMES_OF_DAY.has(time) else time_of_day
	weather = sky if WEATHERS.has(sky) else weather
	sights = seen.duplicate()
	if not is_node_ready():
		return
	_to = settings(time_of_day, weather, sights)
	if seconds <= 0.0:
		_elapsed = 0.0
		_seconds = 0.0
		current = _to
		_apply(current)
		return
	_from = current.duplicate()
	_seconds = seconds
	_elapsed = 0.0


## True while a change of look is still under way.
func changing() -> bool:
	return _elapsed < _seconds


func _process(delta: float) -> void:
	if changing():
		_elapsed = minf(_elapsed + delta, _seconds)
		current = blend(_from, _to, smoothstep(0.0, 1.0, _elapsed / _seconds))
		_apply(current)
	_lightning(delta)
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null and rain != null:
		var ahead := -camera.global_transform.basis.z
		rain.global_position = camera.global_position + Vector3(ahead.x, 0.0, ahead.z) * 8.0 + Vector3(0, 9, 0)


## The look for a time of day and a weather (unknown names: dusk, clear), with any sights in the sky
## that can be seen then.
static func settings(time: String, sky: String, seen: Array = []) -> Dictionary:
	var light: Dictionary = TIME_LOOKS.get(time, TIME_LOOKS["dusk"])
	var air: Dictionary = WEATHER_LOOKS.get(sky, WEATHER_LOOKS["clear"])
	var out := light.duplicate()
	var grey: float = air["overcast"]
	var dark := 1.0 - float(air["gloom"])
	for key in GREYED:
		out[key] = _overcast(light[key], grey) * dark
	out["sun_color"] = _overcast(light["sun_color"], grey * 0.5)
	out["sun_energy"] = float(light["sun_energy"]) * float(air["sun_dim"])
	out["ambient_energy"] = float(light["ambient_energy"]) * (1.0 + 0.3 * grey)
	out["saturation"] = float(light["saturation"]) * (1.0 - 0.2 * grey)
	out["stars"] = float(light["stars"]) * float(air["stars_seen"])
	out["fog_density"] = float(light["fog_density"]) + float(air["fog_add"])
	for key in ["cloud_cover", "fog_sky", "mist", "rain", "wetness", "wind", "lightning"]:
		out[key] = air[key]
	var night := time == "night"
	var open_sky := 1.0 - 0.8 * float(air["cloud_cover"])
	out["rainbow"] = 1.0 if seen.has("rainbow") and not night and not ["fog", "storm"].has(sky) else 0.0
	out["aurora"] = open_sky if seen.has("aurora") and night and sky != "fog" else 0.0
	out["shooting"] = open_sky if seen.has("shooting_stars") and night and sky != "fog" else 0.0
	out["red_sky"] = (1.0 if time == "dusk" else 0.6) if seen.has("red_sky") and not night and sky != "fog" else 0.0
	out["sun_size"] = float(out["sun_size"]) * (2.4 if seen.has("full_moon") and night else 1.0)
	if seen.has("full_moon") and night:
		out["stars"] = float(out["stars"]) * 0.7
	out["cloud_color"] = (out["cloud_color"] as Color).lerp(Color(1.0, 0.5, 0.32), 0.6 * float(out["red_sky"]))
	for mood in MOOD_LOOKS:
		if seen.has(mood):
			_moody(out, MOOD_LOOKS[mood])
	return out


## A mood on top of the time and weather: the colour graded toward its tint, the light and colour
## scaled, and mist added.
static func _moody(out: Dictionary, look: Dictionary) -> void:
	out["saturation"] = float(out["saturation"]) * float(look["saturation"])
	out["contrast"] = float(out["contrast"]) * float(look["contrast"])
	out["sun_energy"] = float(out["sun_energy"]) * float(look["sun"])
	out["fog_density"] = float(out["fog_density"]) * float(look["fog"])
	out["mist"] = maxf(float(out["mist"]), float(look["mist"]))
	out["gain"] = (out["gain"] as Color) * (look["tint"] as Color)
	for key in ["fog_color", "sky_horizon", "cloud_shade", "ambient_color"]:
		out[key] = (out[key] as Color).lerp(out[key] * (look["tint"] as Color), 0.7)


## Part way (t from 0 to 1) from one look to another: numbers and colours blend.
static func blend(from: Dictionary, to: Dictionary, t: float) -> Dictionary:
	var out := {}
	for key in to:
		var target = to[key]
		var start = from.get(key, target)
		if target is Color:
			out[key] = (start as Color).lerp(target, t)
		else:
			out[key] = lerpf(float(start), float(target), t)
	return out


## A storm's lightning: now and then the sky and everything under it flash bright, twice, quickly.
func _lightning(delta: float) -> void:
	if environment == null or current.is_empty():
		return
	var storm := float(current.get("lightning", 0.0))
	if storm < 0.5 and _flash <= 0.0:
		return
	if _flash <= 0.0:
		_next_flash -= delta
		if _next_flash > 0.0:
			return
		_next_flash = randf_range(LIGHTNING_EVERY[0], LIGHTNING_EVERY[1])
		_flash = 1.0
	_flash = maxf(_flash - delta / LIGHTNING_SECONDS, 0.0)
	# Two flickers as it fades.
	var bright := _flash * (0.6 + 0.4 * absf(sin(_flash * 14.0))) * storm
	environment.ambient_light_energy = float(current["ambient_energy"]) * (1.0 + 5.0 * bright)
	environment.background_energy_multiplier = 1.0 + 2.5 * bright


static func _overcast(colour: Color, amount: float) -> Color:
	var grey := OVERCAST_GREY * (colour.get_luminance() / OVERCAST_GREY.get_luminance())
	grey.a = 1.0
	return colour.lerp(grey, amount)


func _build() -> void:
	environment = Environment.new()
	sky_material = ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	# No aerial perspective: it takes the fog's colour from the sky's lighting, which lags behind a
	# quick change of look (pale fog at night). The fog's own colour follows the look instead.
	environment.fog_aerial_perspective = 0.0
	environment.fog_height = 2.5
	environment.glow_enabled = true
	environment.glow_bloom = 0.12
	environment.glow_hdr_threshold = 0.9
	environment.ssao_enabled = true
	environment.ssao_intensity = 1.4
	environment.ssao_light_affect = 0.1
	environment.adjustment_enabled = true
	_grade = Gradient.new()
	var grade_texture := GradientTexture1D.new()
	grade_texture.gradient = _grade
	environment.adjustment_color_correction = grade_texture
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

	rain = GPUParticles3D.new()
	rain.amount = 6000
	rain.lifetime = 1.1
	rain.preprocess = 1.2
	rain.local_coords = false
	rain.visibility_aabb = AABB(Vector3(-25, -25, -25), Vector3(50, 40, 50))
	var fall := ParticleProcessMaterial.new()
	fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(16, 1, 16)
	fall.direction = Vector3(0.12, -1.0, 0.05)
	fall.spread = 2.0
	fall.initial_velocity_min = 15.0
	fall.initial_velocity_max = 19.0
	fall.gravity = Vector3(0, -2, 0)
	rain.process_material = fall
	var streak := QuadMesh.new()
	streak.size = Vector2(0.012, 0.4)
	_rain_material = StandardMaterial3D.new()
	_rain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rain_material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	_rain_material.billboard_keep_scale = true
	# Drops right by the camera would be long white bars: fade them out up close.
	_rain_material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	_rain_material.distance_fade_min_distance = 1.0
	_rain_material.distance_fade_max_distance = 4.0
	streak.material = _rain_material
	rain.draw_pass_1 = streak
	add_child(rain)


func _apply(look: Dictionary) -> void:
	sun.light_color = look["sun_color"]
	sun.light_energy = look["sun_energy"]
	sun.rotation_degrees = Vector3(look["sun_pitch"], look["sun_yaw"], 0.0)
	environment.ambient_light_color = look["ambient_color"]
	environment.ambient_light_energy = look["ambient_energy"]
	environment.fog_light_color = look["fog_color"]
	environment.fog_density = float(look["fog_density"]) + FOG_BANK * extra_fog
	environment.fog_sky_affect = lerpf(float(look["fog_sky"]), 1.0, extra_fog)
	environment.fog_height_density = look["mist"]
	environment.tonemap_exposure = look["exposure"]
	environment.adjustment_saturation = look["saturation"]
	environment.adjustment_contrast = look["contrast"]
	environment.glow_intensity = look["glow"]
	_grade.set_color(0, look["lift"])
	_grade.set_color(1, look["gain"])
	sky_material.set_shader_parameter("top_color", look["sky_top"])
	sky_material.set_shader_parameter("horizon_color", look["sky_horizon"])
	sky_material.set_shader_parameter("ground_color", look["sky_ground"])
	sky_material.set_shader_parameter("cloud_color", look["cloud_color"])
	sky_material.set_shader_parameter("cloud_shade", look["cloud_shade"])
	sky_material.set_shader_parameter("cloud_cover", look["cloud_cover"])
	sky_material.set_shader_parameter("stars", look["stars"])
	sky_material.set_shader_parameter("sun_size", look["sun_size"])
	for key in ["rainbow", "aurora", "shooting", "red_sky"]:
		sky_material.set_shader_parameter(key, look.get(key, 0.0))
	sky_material.set_shader_parameter("rainbow_centre", (Vector3(rainbow_toward.x, 0.0, rainbow_toward.z).normalized() if Vector2(rainbow_toward.x, rainbow_toward.z).length() > 0.01 else Vector3(0, 0, -1)) + Vector3(0, -0.22, 0))
	rain.amount_ratio = clampf(look["rain"], 0.0, 1.0)
	rain.emitting = look["rain"] > 0.01
	rain.visible = rain.emitting
	var drop: Color = (look["fog_color"] as Color).lerp(Color(0.8, 0.85, 0.95), 0.3)
	drop.a = 0.18
	_rain_material.albedo_color = drop
	RenderingServer.global_shader_parameter_set("wind_strength", look["wind"])
	RenderingServer.global_shader_parameter_set("wetness", look["wetness"])
	RenderingServer.global_shader_parameter_set("window_glow", look["window_glow"])
	if is_inside_tree():
		for lamp in get_tree().get_nodes_in_group("lamps"):
			if lamp is Light3D:
				lamp.light_energy = float(lamp.get_meta("energy", 1.0)) * float(look["lamps"])
				lamp.visible = float(look["lamps"]) > 0.01
