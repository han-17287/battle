extends Node3D

const Configuration = preload("res://effects/fx_pipeline_settings.gd")
const SPARK = preload("res://effects/impact_sparks.gdshader")
const FLOOR := -0.035

var config: Configuration
var surface_color: Color
var _emitters: Array[Dictionary] = []
var _rocks: Array[Dictionary] = []
var _random := RandomNumberGenerator.new()
var _speed := 1.0

func _ready() -> void:
	surface_color = config.stone_tint
	_random.seed = 1027
	for i in range(config.impact_emitter_limit):
		_add_emitter()
	var poly := PrismMesh.new()
	poly.size = Vector3(0.095, 0.088, 0.077)
	for i in range(config.rock_limit):
		var mesh := MeshInstance3D.new()
		mesh.mesh = poly
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.roughness = 0.89
		mesh.material_override = material
		mesh.hide()
		add_child(mesh)
		_rocks.append({"node": mesh, "left": 0.0})

func _add_emitter() -> void:
	var particles := GPUParticles3D.new()
	particles.emitting = false
	particles.one_shot = true
	particles.lifetime = config.spark_lifetime
	particles.explosiveness = 0.98
	particles.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 4, 6))
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 150.0
	process.initial_velocity_min = config.spark_velocity.x
	process.initial_velocity_max = config.spark_velocity.y
	process.gravity = Vector3.DOWN * config.spark_gravity
	process.damping_min = config.spark_drag
	process.damping_max = config.spark_drag
	process.particle_flag_align_y = true
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	var fade := GradientTexture1D.new()
	fade.gradient = gradient
	process.color_ramp = fade
	particles.process_material = process
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.058, 0.28)
	var material := ShaderMaterial.new()
	material.shader = SPARK
	mesh.material = material
	particles.draw_pass_1 = mesh
	add_child(particles)
	_emitters.append({"node": particles, "material": material, "left": 0.0})

func emit_burst(point: Vector3, palette: Color, weight: float, quality: int, simple: bool, debris: bool) -> void:
	var small := simple or quality == 0
	var budget := 1 if small else _emitters.size()
	for index in range(budget):
		var slot := _emitters[index]
		if slot.left > 0.0:
			continue
		var particles: GPUParticles3D = slot.node
		particles.position = point
		particles.amount = config.impact_particle_counts[0 if small else quality]
		particles.speed_scale = _speed
		slot.material.set_shader_parameter("spark_color", palette)
		slot.material.set_shader_parameter("energy", minf(config.brightness_cap, 1.65 * weight))
		slot.left = config.spark_lifetime
		particles.show()
		particles.restart()
		particles.emitting = true
		break
	if debris and not small:
		_scatter_rocks(point, quality)

func _scatter_rocks(point: Vector3, quality: int) -> void:
	var left := config.rock_counts[quality]
	for slot in _rocks:
		if left <= 0:
			break
		if slot.left > 0.0:
			continue
		left -= 1
		var mesh: MeshInstance3D = slot.node
		var angle := _random.randf() * TAU
		slot.velocity = Vector3(cos(angle) * 1.65, _random.randf_range(1.5, 3.0), sin(angle) * 1.65)
		slot.roll = Vector3(4.7, 6.8, 1.2) * _random.randf_range(0.6, 1.5)
		slot.left = config.rock_lifetime
		mesh.position = Vector3(point.x, FLOOR + 0.045, point.z)
		mesh.scale = Vector3.ONE * _random.randf_range(0.59, 1.26)
		(mesh.material_override as StandardMaterial3D).albedo_color = surface_color.darkened(_random.randf_range(0.0, 0.28))
		mesh.show()

func advance(delta: float) -> void:
	for slot in _emitters:
		slot.left = maxf(0.0, slot.left - delta)
	for slot in _rocks:
		if slot.left <= 0.0:
			continue
		slot.left -= delta
		var mesh: MeshInstance3D = slot.node
		if slot.left <= 0.0:
			mesh.hide()
			continue
		slot.velocity.y -= config.rock_gravity * delta
		mesh.position += slot.velocity * delta
		if mesh.position.y < FLOOR + 0.025:
			mesh.position.y = FLOOR + 0.025
			slot.velocity = Vector3(slot.velocity.x * 0.63, absf(slot.velocity.y) * 0.38, slot.velocity.z * 0.63)
		mesh.rotation += slot.roll * delta
		var material := mesh.material_override as StandardMaterial3D
		material.albedo_color.a = clampf(slot.left / (config.rock_lifetime * 0.36), 0.0, 1.0)

func particle_count() -> int:
	var total := 0
	for slot in _emitters:
		if slot.left > 0.0:
			total += slot.node.amount
	return total

func playback_speed(speed: float) -> void:
	_speed = speed
	for slot in _emitters:
		slot.node.speed_scale = speed

func pulse(seconds: float) -> void:
	for slot in _emitters:
		if slot.left > 0.0:
			slot.node.request_particles_process(seconds)

func clear() -> void:
	for slot in _emitters:
		slot.left = 0.0
		slot.node.emitting = false
		slot.node.hide()
	for slot in _rocks:
		slot.left = 0.0
		slot.node.hide()
