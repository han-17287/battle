extends Node3D

const HALF_WIDTH := 12.0
const HALF_DEPTH := 10.0
const STONE := Color("#818898")
const CAPSTONE := Color("#b9a991")
const PAVERS := [Color("#867d74"), Color("#918579"), Color("#76818a"), Color("#9c8d7d")]
const STONEWORK = preload("res://arena/stonework.gdshader")
const PENNANT = preload("res://arena/pennant.gdshader")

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
	_build_medallion()
	_build_horizon()
	_build_pennants()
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
	_block(Vector3(0, 1.18, -9.43), Vector3(2.9, 2.36, 0.12), Color("#3c302c"))
	for x in range(-3, 4):
		_block(Vector3(x * 0.41, 1.18, -9.35), Vector3(0.36, 2.28, 0.07), Color("#775039"))
	for side in [-1.0, 1.0]:
		_block(Vector3(side * 1.57, 1.23, -9.31), Vector3(0.35, 2.46, 0.38), CAPSTONE)
		for pier in [3.6, 7.0, 10.4]:
			var x: float = side * pier
			_block(Vector3(x, 1.28, -9.30), Vector3(0.58, 2.56, 0.36), STONE.lightened(0.09))
			_block(Vector3(x, 0.19, -9.23), Vector3(0.82, 0.38, 0.51), CAPSTONE)
			_block(Vector3(x, 2.57, -9.23), Vector3(0.81, 0.24, 0.51), CAPSTONE)
		for row in [0.83, 1.66, 2.49]:
			_block(Vector3(side * 6.64, row, -9.50), Vector3(9.95, 0.035, 0.04), STONE.darkened(0.27))
		_block(Vector3(side * 1.22, 2.7, -9.34), Vector3(1.15, 0.18, 0.28), CAPSTONE)
	_block(Vector3(0, 2.50, -9.31), Vector3(3.50, 0.32, 0.38), CAPSTONE)

func _build_lighting() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#254768")
	sky_material.sky_horizon_color = Color("#cca188")
	sky_material.ground_horizon_color = Color("#cca188")
	sky_material.ground_bottom_color = Color("#455065")
	var sky := Sky.new()
	if OS.has_feature("web"):
		sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#bed2ec")
	environment.ambient_light_energy = 0.65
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
	var surface := ShaderMaterial.new()
	surface.shader = STONEWORK
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = surface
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


func _build_medallion() -> void:
	var mark := SurfaceTool.new()
	mark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gold := Color("#c6a66d")
	for turn in range(64):
		var from := TAU * turn / 64.0
		var to := TAU * (turn + 1) / 64.0
		for radii in [Vector2(3.23, 3.29), Vector2(2.91, 2.95)]:
			_inlay(mark, _on_floor(from, radii.x), _on_floor(from, radii.y), _on_floor(to, radii.y), gold)
			_inlay(mark, _on_floor(from, radii.x), _on_floor(to, radii.y), _on_floor(to, radii.x), gold)
	for point in range(8):
		var angle := TAU * point / 8.0
		var tip := _on_floor(angle, 2.75 if point % 2 == 0 else 1.81)
		var left := _on_floor(angle - PI / 8.0, 0.79)
		var right := _on_floor(angle + PI / 8.0, 0.79)
		_inlay(mark, _on_floor(0.0, 0.0), tip, left, gold)
		_inlay(mark, _on_floor(0.0, 0.0), right, tip, Color("#5b7582"))
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.86
	mark.set_material(material)
	var visual := MeshInstance3D.new()
	visual.name = "CourtInlay"
	visual.mesh = mark.commit()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geometry.add_child(visual)

func _on_floor(angle: float, radius: float) -> Vector3:
	return Vector3(cos(angle) * radius, 0.009, sin(angle) * radius + 1.0)

func _inlay(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	for point in [a, b, c]:
		mesh.set_color(color)
		mesh.set_normal(Vector3.UP)
		mesh.add_vertex(point)

func _build_horizon() -> void:
	var relief := CylinderMesh.new()
	relief.top_radius = 0.0
	relief.bottom_radius = 1.0
	relief.height = 1.0
	relief.radial_segments = 5
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	relief.material = material
	var crests := MultiMesh.new()
	crests.transform_format = MultiMesh.TRANSFORM_3D
	crests.use_colors = true
	crests.mesh = relief
	crests.instance_count = 24
	for i in range(crests.instance_count):
		var ring := 0 if i < 12 else 1
		var angle := TAU * float(i % 12) / 12.0 + 0.17 * ring
		var radius := 33.0 + 16.0 * ring
		var height := 9.0 + float((i * 7) % 11) + 4.0 * ring
		var center := Vector3(cos(angle) * radius, height * 0.36, sin(angle) * radius)
		crests.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(13.0, height, 11.0)), center))
		crests.set_instance_color(i, Color("#566e85") if ring == 0 else Color("#708398"))
	var visible_crests := MultiMeshInstance3D.new()
	visible_crests.name = "DistantRidge"
	visible_crests.multimesh = crests
	visible_crests.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geometry.add_child(visible_crests)

func _build_pennants() -> void:
	var cloth := PlaneMesh.new()
	cloth.size = Vector2(1.12, 2.08)
	cloth.subdivide_width = 3
	cloth.subdivide_depth = 6
	for side in [-1, 1]:
		var flag := MeshInstance3D.new()
		flag.mesh = cloth
		flag.position = Vector3(side * 5.25, 2.26, -9.16)
		flag.rotation.x = PI / 2.0
		flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := ShaderMaterial.new()
		material.shader = PENNANT
		material.set_shader_parameter("cloth_color", Color("#314f75") if side < 0 else Color("#743a45"))
		material.set_shader_parameter("phase", float(side))
		flag.material_override = material
		geometry.add_child(flag)
