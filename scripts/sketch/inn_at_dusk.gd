extends Node3D
# gdlint: disable=max-line-length
## M2's first look at the kit: the inn narration's place ("As night approached the carriage pulled
## into an inn, just as the rain started to fall"), built by hand from the Quaternius pieces and
## seen from the road at dusk, with rough light and fog (not the M3 painterly look yet).
##
## Run with  -- --shot=<file.png>  to save a screenshot and quit (tools/shot.py does this).

const House = preload("res://scripts/build/house.gd")
const VILLAGE := "res://assets/kit/quaternius/medieval_village/"
const PROPS := "res://assets/kit/quaternius/fantasy_props/"
const NATURE := "res://assets/kit/quaternius/stylized_nature/"

const INN := {"name": "Inn", "size": [3, 4], "storeys": 2, "walls": "brick", "upper": "woodgrid", "door": 1,
	"windows": true, "roof": "Roof_RoundTiles_6x8", "gable": "Roof_Front_Brick6", "chimney": true}
const STABLE := {"name": "Stable", "size": [2, 3], "storeys": 1, "walls": "woodgrid", "door": 0,
	"windows": false, "roof": "Roof_RoundTiles_4x6", "gable": "Roof_Front_Brick4", "chimney": false}

var shot_path := ""
var frames := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot_path = arg.trim_prefix("--shot=")
	_sky_and_light()
	_ground()
	var inn := House.build(INN)
	add_child(inn)
	var stable := House.build(STABLE)
	stable.position = Vector3(9.5, 0, -1)
	add_child(stable)
	_yard()
	_props()
	_trees()
	_window_glow(inn)
	var camera := Camera3D.new()
	camera.fov = 55
	add_child(camera)
	camera.look_at_from_position(Vector3(-12, 1.7, 19), Vector3(4, 2.6, 0))


func _process(_delta: float) -> void:
	if shot_path == "":
		return
	frames += 1
	if frames == 45:
		var image := get_viewport().get_texture().get_image()
		DirAccess.make_dir_recursive_absolute(shot_path.get_base_dir())
		image.save_png(shot_path)
		print("Saved %s" % shot_path)
		get_tree().quit()


func _put(path: String, at: Vector3, turn_degrees := 0.0, size := 1.0) -> Node3D:
	var node: Node3D = (load(path) as PackedScene).instantiate()
	node.position = at
	node.rotation_degrees.y = turn_degrees
	node.scale = Vector3.ONE * size
	add_child(node)
	return node


func _sky_and_light() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.16, 0.2, 0.38)
	sky_material.sky_horizon_color = Color(0.85, 0.52, 0.36)
	sky_material.ground_horizon_color = Color(0.35, 0.3, 0.32)
	sky_material.ground_bottom_color = Color(0.12, 0.12, 0.15)
	sky_material.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.45, 0.42, 0.55)
	environment.fog_density = 0.02
	environment.fog_aerial_perspective = 0.4
	environment.glow_enabled = true
	environment.glow_bloom = 0.15
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.62, 0.4)
	sun.light_energy = 0.7
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-12, -60, 0)
	add_child(sun)


func _ground() -> void:
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.3, 0.38, 0.2)
	grass.roughness = 1.0
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(600, 600)
	ground.mesh = plane
	ground.material_override = grass
	add_child(ground)
	var dirt := StandardMaterial3D.new()
	dirt.albedo_color = Color(0.4, 0.33, 0.24)
	dirt.roughness = 1.0
	var road := MeshInstance3D.new()
	var strip := PlaneMesh.new()
	strip.size = Vector2(300, 4.5)
	road.mesh = strip
	road.material_override = dirt
	road.position = Vector3(0, 0.02, 8.5)
	add_child(road)


func _yard() -> void:
	for x in [5.0, 7.0]:
		for z in [-3.0, -1.0, 1.0, 3.0, 5.0]:
			_put(VILLAGE + "Floor_UnevenBrick.gltf", Vector3(x, 0.03, z))
	for z in [3.0, 5.0]:
		for x in [9.0, 11.0]:
			_put(VILLAGE + "Floor_UnevenBrick.gltf", Vector3(x, 0.03, z))


func _props() -> void:
	_put(VILLAGE + "Prop_Wagon.gltf", Vector3(6.2, 0, 3.0), -20)
	_put(PROPS + "Barrel.gltf", Vector3(1.9, 0, 4.7))
	_put(PROPS + "Barrel_Apples.gltf", Vector3(2.8, 0, 4.9))
	_put(PROPS + "FarmCrate_Empty.gltf", Vector3(-2.6, 0, 4.8), 15)
	_put(PROPS + "Bench.gltf", Vector3(-1.8, 0, 5.0))
	for x in [-1.6, 1.6]:
		var lantern := _put(PROPS + "Lantern_Wall.gltf", Vector3(x, 2.4, 4.15))
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.7, 0.4)
		light.light_energy = 2.0
		light.omni_range = 6.0
		light.position = Vector3(0, 0, 0.4)
		lantern.add_child(light)
	for x in [-10.0, -8.0, -6.0, -4.0]:
		_put(VILLAGE + "Prop_WoodenFence_Single.gltf", Vector3(x, 0, 6.2))
	for x in [13.0, 15.0, 17.0]:
		_put(VILLAGE + "Prop_WoodenFence_Single.gltf", Vector3(x, 0, 6.2))


func _trees() -> void:
	var trees := [
		["CommonTree_1", Vector3(-6, 0, -7), 0.0], ["CommonTree_3", Vector3(2, 0, -11), 40.0],
		["CommonTree_2", Vector3(15, 0, -6), 10.0], ["Pine_2", Vector3(-12, 0, -3), 0.0],
		["Pine_4", Vector3(20, 0, -12), 0.0], ["CommonTree_4", Vector3(-17, 0, 16), 70.0],
		["CommonTree_5", Vector3(-26, 0, 3), 0.0], ["Pine_1", Vector3(9, 0, -14), 0.0],
	]
	for tree in trees:
		_put(NATURE + tree[0] + ".gltf", tree[1], tree[2])
	for at in [Vector3(-4.5, 0, 5.5), Vector3(-9, 0, 4), Vector3(13, 0, 4.5), Vector3(-17, 0, 6.5)]:
		_put(NATURE + "Bush_Common.gltf", at)
	for at in [Vector3(-12, 0, 11), Vector3(-7, 0, 12), Vector3(4, 0, 12), Vector3(-18, 0, 10)]:
		_put(NATURE + "Grass_Common_Tall.gltf", at)


func _window_glow(inn: Node3D) -> void:
	for storey in [1.4, 4.4]:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.65, 0.35)
		light.light_energy = 3.0
		light.omni_range = 7.0
		light.position = Vector3(0, storey, 1.0)
		inn.add_child(light)
