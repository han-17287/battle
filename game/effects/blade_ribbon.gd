extends Node3D

const Style = preload("res://effects/ribbon_settings.gd")
const SHADER = preload("res://effects/blade_ribbon.gdshader")
@export var style: Style = preload("res://effects/blade_ribbon.tres")

var _samples: Array[Vector3] = []
var _tips: Array[Vector3] = []
var _times: Array[float] = []
var _core: MeshInstance3D
var _halo: MeshInstance3D
var _weapon: Node3D
var _width := 1.0
var _until := 0.0
var _clock := 0.0

func _ready() -> void:
	_core = _strip(false)
	_halo = _strip(true)

func _strip(glow: bool) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = ImmediateMesh.new()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("grain", style.noise)
	material.set_shader_parameter("halo", 1.0 if glow else 0.0)
	instance.material_override = material
	instance.hide()
	add_child(instance)
	return instance

func begin(weapon: Node3D, core: Color, edge: Color, width: float, strength: float, duration: float) -> void:
	clear()
	_weapon = weapon
	_until = _clock + duration
	_width = width
	for instance in [_core, _halo]:
		var material := instance.material_override as ShaderMaterial
		material.set_shader_parameter("inner_palette", core)
		material.set_shader_parameter("edge_palette", edge)
		material.set_shader_parameter("energy", style.brightness * strength)
		material.set_shader_parameter("opacity", style.opacity)
	_capture()

func tail_only() -> void:
	_weapon = null

func clear() -> void:
	_weapon = null
	_samples.clear()
	_tips.clear()
	_times.clear()
	_core.hide()
	_halo.hide()

func tick(delta: float, quality: int, simple: bool) -> void:
	_clock += delta
	if _clock > _until:
		tail_only()
	if is_instance_valid(_weapon):
		_capture()
	while not _times.is_empty() and (_clock - _times[0] > style.span or _times.size() > style.sample_limit):
		_times.pop_front()
		_samples.pop_front()
		_tips.pop_front()
	var drawable := _times.size() >= 2
	_core.visible = drawable
	_halo.visible = drawable and quality > 0 and not simple
	if drawable:
		_rebuild(_core, style.core_width * _width, style.subdivisions[quality], false)
	if _halo.visible:
		_rebuild(_halo, style.bloom_width * _width, style.subdivisions[quality], true)

func _capture() -> void:
	var base: Vector3 = _weapon.trail_base()
	var tip: Vector3 = _weapon.tip_position()
	if not _tips.is_empty() and tip.distance_to(_tips[-1]) < style.min_sample_distance and base.distance_to(_samples[-1]) < style.min_sample_distance:
		return
	_samples.append(base)
	_tips.append(tip)
	_times.append(_clock)

func _rebuild(instance: MeshInstance3D, width: float, subdivisions: int, glow: bool) -> void:
	var mesh := instance.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var last := _times.size() - 1
	for i in range(last + 1):
		var sections := subdivisions if i < last else 1
		for j in range(sections):
			var t := j / float(subdivisions)
			var b := _catmull(_samples, i, t)
			var tip := _catmull(_tips, i, t)
			var stamp := lerpf(_times[i], _times[mini(i + 1, last)], t)
			var life := clampf(1.0 - (_clock - stamp) / style.span, 0.0, 1.0)
			var normal := _normal(i, b, tip)
			var center := (b + tip) * 0.5
			var spread := (tip - b) * width * 0.5
			_vertex(mesh, center - spread, Vector2(life, 0.0), normal, life)
			_vertex(mesh, center + spread, Vector2(life, 1.0), normal, life)
	mesh.surface_end()
	if glow and last > 0:
		_smear(mesh, last, width)
	(instance.material_override as ShaderMaterial).set_shader_parameter("clock", _clock)

func _normal(i: int, base: Vector3, tip: Vector3) -> Vector3:
	var next_tip := _tips[mini(i + 1, _tips.size() - 1)]
	var prev_tip := _tips[maxi(i - 1, 0)]
	var normal := (tip - base).cross(next_tip - prev_tip).normalized()
	return Vector3.UP if normal.is_zero_approx() else normal

func _smear(mesh: ImmediateMesh, i: int, width: float) -> void:
	var spacing := _times[i] - _times[i - 1]
	if spacing <= 0.0 or _tips[i].distance_to(_tips[i - 1]) / spacing < style.smear_speed:
		return
	var fade := maxf(0.0, 1.0 - (_clock - _times[i]) / style.span) * style.smear_gain
	var motion := _tips[i] - _tips[i - 1]
	var stop := _tips[i] + motion * width
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_vertex(mesh, _samples[i], Vector2(0.25, 0.0), Vector3.UP, fade)
	_vertex(mesh, _tips[i - 1], Vector2(0.5, 0.7), Vector3.UP, fade)
	_vertex(mesh, stop, Vector2(1.0, 0.45), Vector3.UP, fade)
	mesh.surface_end()

func _catmull(points: Array[Vector3], i: int, t: float) -> Vector3:
	var end := points.size() - 1
	var p0 := points[maxi(0, i - 1)]
	var p1 := points[i]
	var p2 := points[mini(end, i + 1)]
	var p3 := points[mini(end, i + 2)]
	return 0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t)

func _vertex(mesh: ImmediateMesh, point: Vector3, uv: Vector2, normal: Vector3, alpha: float) -> void:
	mesh.surface_set_color(Color(1, 1, 1, alpha))
	mesh.surface_set_uv(uv)
	mesh.surface_set_normal(normal)
	mesh.surface_add_vertex(point)

func sample_count() -> int:
	return _samples.size()
