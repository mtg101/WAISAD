extends Node3D
## The weather, falling round the traveller (from draft 39): the answer's weather in its own words
## ("a fine drizzle", "snow falling thickly") and what falls everywhere in its particles, drawn as
## specks falling round the camera wherever it goes, not a still box over one scene. It keeps
## falling till the weather's words change: a narration that doesn't speak of the rain leaves it
## raining. What it is stays the model's words; its colour, how thick and how fast are its numbers.
##
##   weather.show_for(answer)    # the answer's weather and its particles everywhere
##   weather.position = eye      # the ride keeps it round the camera

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## The box round the camera it falls through (width, height, depth), and the most specks in it.
const BOX := Vector3(60.0, 24.0, 60.0)
const MOST := 3000
## Slower than this (dust hanging, motes) it drifts through the whole box, not from its top.
const DRIFT := 0.3

var words := ""
## What falls now: the answer's particles everywhere (rain, and leaves blowing with it), [] for nothing.
var falling: Array = []


## Shown for this answer: when its weather's words are new, or it says something new falls everywhere
## (leaves drifting down on a clear day), all that falls everywhere in it; an answer silent on it
## with the same weather leaves it falling.
func show_for(answer: Dictionary) -> void:
	var said := str(answer.get("weather", "")).strip_edges()
	var now := []
	for p in answer.get("particles", []) if answer.get("particles", []) is Array else []:
		if p is Dictionary and str(p.get("where", "")).strip_edges() == "everywhere":
			now.append(p)
	var new_words := said != "" and said != words
	if not new_words and (now.is_empty() or now == falling):
		return
	if new_words:
		words = said
	falling = now
	for child in get_children():
		remove_child(child)
		child.free()
	for k in falling.size():
		var specks := _specks(falling[k])
		if k > 0:
			specks.name = "Falling%d" % (k + 1)
		add_child(specks)
	RunLog.write("weather", {"words": words, "falling": falling.map(func(f: Dictionary) -> String: return str(f.get("what", "")))})


## The specks: as thick as per_m3 says over the box (at most MOST), streaked as fast as they fall,
## coming in at the box's top (or drifting through it), staying where they are in the world as the
## camera moves on.
static func _specks(p: Dictionary) -> CPUParticles3D:
	var fall := float(p.get("fall_m_s", 0.0)) if p.get("fall_m_s", 0.0) is float or p.get("fall_m_s", 0.0) is int else 0.0
	var per := float(p.get("per_m3", 0.0)) if p.get("per_m3", 0.0) is float or p.get("per_m3", 0.0) is int else 0.0
	var specks := CPUParticles3D.new()
	specks.name = "Falling"
	specks.amount = clampi(int(per * BOX.x * BOX.y * BOX.z), 1, MOST)
	specks.local_coords = false
	specks.gravity = Vector3.ZERO
	specks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var speed := absf(fall)
	if speed < DRIFT:
		specks.emission_box_extents = BOX * 0.5
		specks.lifetime = 20.0
		specks.direction = Vector3(1.0, 0.0, 0.0)
		specks.spread = 180.0
		specks.initial_velocity_min = 0.2
		specks.initial_velocity_max = 0.5
	else:
		specks.emission_box_extents = Vector3(BOX.x * 0.5, 0.5, BOX.z * 0.5)
		specks.position = Vector3.UP * BOX.y * (0.5 if fall > 0.0 else -0.5)
		specks.lifetime = BOX.y / speed
		specks.direction = Vector3.DOWN if fall > 0.0 else Vector3.UP
		specks.spread = 4.0
		specks.initial_velocity_min = speed
		specks.initial_velocity_max = speed
	specks.preprocess = specks.lifetime  # falling already when it's shown
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.04, clampf(0.04 + speed * 0.05, 0.04, 0.8), 0.04)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = SceneDrawer._colour(p.get("colour", ""), SceneDrawer.UNSAID)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = paint
	specks.mesh = mesh
	return specks
