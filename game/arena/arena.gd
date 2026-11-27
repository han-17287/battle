extends Node3D

const HALF_WIDTH := 12.0
const HALF_DEPTH := 10.0
const STONE := Color("#9d8270")
const CAPSTONE := Color("#c0a18a")
const PAVERS := [Color("#ae927a"), Color("#b79b80"), Color("#a38774"), Color("#bc9f85")]

@onready var geometry: Node3D = $Geometry
@export var server_only := false
var _paver_instances: Array[Dictionary] = []
var _structure_instances: Array[Dictionary] = []

func _enter_tree() -> void:
	if OS.has_feature("web") and not server_only:
		var effects := get_node_or_null("Effects")
		if effects != null:
			effects.quality = 0
			effects.simplified = true


func _ready() -> void:
	_build_floor()
	_build_walls()
	_build_gate()
	if server_only:
		return
	_commit_instances(_paver_instances, "Pavers", false)
	_commit_instances(_structure_instances, "Structures", true)
	_build_lighting()
	if OS.has_feature("web"):
		$Sun.shadow_enabled = false
		for pawn in [$Player, $Dummy]:
			pawn.model.set_cosmetic_quality(false, true, false)

func _build_floor() -> void:
	_block(Vector3(0, -0.24, 0), Vector3(24, 0.40, 20), Color("#6a564b"), true)
	for row in range(10):
		for column in range(12):
			var center := Vector3(-11.0 + 2.0 * column, -0.07, -9.0 + 2.0 * row)
			_block(center, Vector3(1.97, 0.14, 1.97), PAVERS[(row * 7 + column * 3 + row * column) % PAVERS.size()], false, true)

func _build_walls() -> void:
	for side in [-1.0, 1.0]:
		_block(Vector3(0, 1.5, side * HALF_DEPTH), Vector3(24, 3, 1), STONE, true)
		_block(Vector3(side * HALF_WIDTH, 1.5, 0), Vector3(1, 3, 20), STONE, true)
		_block(Vector3(0, 3.02, side * HALF_DEPTH), Vector3(24, 0.22, 1.18), CAPSTONE)
		_block(Vector3(side * HALF_WIDTH, 3.02, 0), Vector3(1.18, 0.22, 20), CAPSTONE)
		for x in range(-10, 11, 2):
			_block(Vector3(x, 3.43, side * HALF_DEPTH), Vector3(1.05, 0.72, 1), STONE)
		for z in range(-8, 9, 2):
			_block(Vector3(side * HALF_WIDTH, 3.43, z), Vector3(1, 0.72, 1.05), STONE)
		for end in [-1.0, 1.0]:
			var tower := Vector3(side * HALF_WIDTH, 2.3, end * HALF_DEPTH)
			_block(tower, Vector3(2.45, 4.6, 2.45), STONE.darkened(0.08), true)
			_block(tower + Vector3.UP * 2.36, Vector3(2.67, 0.28, 2.67), CAPSTONE)

func _build_gate() -> void:
	_block(Vector3(0, 1.18, -9.43), Vector3(2.9, 2.36, 0.12), Color("#523629"))
	for x in range(-3, 4):
		_block(Vector3(x * 0.41, 1.18, -9.35), Vector3(0.36, 2.28, 0.07), Color("#775039"))
	for side in [-1.0, 1.0]:
		_block(Vector3(side * 1.57, 1.23, -9.31), Vector3(0.35, 2.46, 0.38), CAPSTONE)
		_block(Vector3(side * 3.3, 2.25, -9.40), Vector3(0.88, 1.42, 0.06), Color("#93443d"))
		_block(Vector3(side * 3.3, 2.25, -9.36), Vector3(0.09, 1.12, 0.03), Color("#d4ac65"))
	_block(Vector3(0, 2.50, -9.31), Vector3(3.50, 0.32, 0.38), CAPSTONE)

func _build_lighting() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#628da9")
	sky_material.sky_horizon_color = Color("#f4c9a3")
	sky_material.ground_horizon_color = Color("#f4c9a3")
	sky_material.ground_bottom_color = Color("#776a72")
	var sky := Sky.new()
	if OS.has_feature("web"):
		sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#e6c7bb")
	environment.ambient_light_energy = 0.52
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.glow_enabled = not OS.has_feature("web")
	environment.glow_intensity = 0.76
	environment.glow_bloom = 0.14
	environment.glow_hdr_threshold = 0.85
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

func _block(center: Vector3, size: Vector3, color: Color, solid := false, paver := false) -> void:
	if not server_only:
		var batch := _paver_instances if paver else _structure_instances
		batch.append({"transform": Transform3D(Basis.from_scale(size), center), "color": color})
	if not solid:
		return
	var body := StaticBody3D.new()
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	geometry.add_child(body)

func _commit_instances(instances: Array[Dictionary], label: String, casts: bool) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = instances.size()
	for index in range(instances.size()):
		batch.set_instance_transform(index, instances[index].transform)
		batch.set_instance_color(index, instances[index].color)
	var visual := MultiMeshInstance3D.new()
	visual.name = label
	visual.multimesh = batch
	if not casts:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geometry.add_child(visual)
	instances.clear()
