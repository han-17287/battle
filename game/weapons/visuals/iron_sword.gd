extends Node3D

const Weapon = preload("res://weapons/weapon_data.gd")
const GlowData = preload("res://weapons/visuals/glow_data.gd")
const EDGE := Color("#a6aab0")
const FACE := Color("#777d84")
const FITTINGS := Color("#62666d")
const LEATHER := Color("#4b302a")
@export var settings: GlowData = preload("res://weapons/visuals/default_glow.tres")

var light_tint := Color.WHITE
var light_energy := 0.0
var _sword: Node3D
var _spear: Node3D
var _active: Node3D
var _weapon_id: StringName
var _blade: StandardMaterial3D
var _fuller: StandardMaterial3D
var _gem: StandardMaterial3D
var _fittings: StandardMaterial3D
var _tip_height := 0.98
var _wide_glow := 0.0
var _energy := 1.0

func _ready() -> void:
	_blade = _material(Color.WHITE, 0.45, 0.70)
	_blade.vertex_color_use_as_albedo = true
	_fuller = _material(Color("#29374c"), 0.48, 0.51)
	_gem = _material(Color("#385d80"), 0.13, 0.24)
	_fittings = _material(FITTINGS, 0.38, 0.78)
	var grip := _material(LEATHER, 0.0, 0.93)
	_sword = Node3D.new()
	_spear = Node3D.new()
	add_child(_sword)
	add_child(_spear)
	_make_blade(_sword, _ring(0.12, 0.064, 0.021), _ring(0.77, 0.049, 0.015), _ring(0.98, 0, 0))
	_box(_sword, Vector3(0.075, 0.22, 0.066), Vector3(0, -0.022, 0), grip)
	_box(_sword, Vector3(0.29, 0.048, 0.082), Vector3(0, 0.107, 0), _fittings)
	_box(_sword, Vector3(0.104, 0.061, 0.092), Vector3(0, -0.147, 0), _fittings)
	var shaft := CylinderMesh.new()
	shaft.height = 1.39
	shaft.top_radius = 0.028
	shaft.bottom_radius = 0.030
	shaft.radial_segments = 9
	_add_mesh(_spear, shaft, grip, Vector3(0, 0.44, 0))
	_make_blade(_spear, _ring(1.08, 0.032, 0.014), _ring(1.26, 0.083, 0.026), _ring(1.56, 0, 0))
	_box(_spear, Vector3(0.083, 0.085, 0.081), Vector3(0, 1.105, 0), _fittings)
	for side in [-1.0, 1.0]:
		_box(_sword, Vector3(0.018, 0.54, 0.010), Vector3(0, 0.405, 0.021 * side), _fuller)
		_box(_spear, Vector3(0.021, 0.16, 0.009), Vector3(0, 1.25, 0.020 * side), _fuller)
		_add_gem(_sword, Vector3(0, 0.108, 0.046 * side))
		_add_gem(_spear, Vector3(0, 1.105, 0.046 * side))
	_spear.hide()
	_active = _sword

func show_weapon(weapon: Weapon) -> void:
	if weapon.id == _weapon_id:
		return
	_weapon_id = weapon.id
	var spear := weapon.id == &"spear"
	_sword.visible = not spear
	_spear.visible = spear
	_active = _spear if spear else _sword
	_active.scale = weapon.blade_scale
	_tip_height = 1.56 if spear else 0.98

func tip_position() -> Vector3:
	return _active.to_global(Vector3(0, _tip_height, 0))

func update_glow(weapon: Weapon, tier: int, enchant: StringName, enchanted: bool,
		charge_stage: int, striking: bool, armored: bool, time: float, delta: float, simple: bool) -> void:
	show_weapon(weapon)
	var level := clampi(tier, 0, settings.tier_energy.size() - 1)
	var gray := Color(weapon.glow_color.get_luminance(), weapon.glow_color.get_luminance(),
		weapon.glow_color.get_luminance())
	var tint := gray.lerp(weapon.glow_color, settings.tier_saturation[level])
	var power := settings.tier_energy[level] + sin(time * settings.pulse_frequency) * settings.idle_pulse
	var widen := 1.0 if striking or charge_stage >= 3 else 0.0
	if charge_stage >= 0:
		tint = settings.charge_colors[charge_stage]
		power = settings.charge_energy[charge_stage]
	if striking:
		power = settings.strike_energy
	if enchanted:
		if enchant == &"light":
			tint = settings.light_override
		elif enchant == &"dark":
			tint = settings.dark_override
	var blend := 1.0 - exp(-settings.response * delta)
	_wide_glow = lerpf(_wide_glow, widen, blend)
	_energy = lerpf(_energy, power, blend)
	var reduced := settings.simplified_gain if simple else 1.0
	_emit(_blade, tint * lerpf(settings.idle_blade_mix, 1.0, _wide_glow) * reduced, _energy)
	_emit(_fuller, tint * lerpf(settings.idle_fuller_mix, 1.0, _wide_glow) * reduced, _energy)
	_emit(_gem, tint * reduced, _energy)
	_emit(_fittings, settings.fitting_color * reduced if armored else Color.BLACK, settings.fitting_energy)
	light_tint = tint
	light_energy = clampf(_energy * settings.light_intensity * reduced, 0.0, settings.light_max)

func _emit(material: StandardMaterial3D, color: Color, energy: float) -> void:
	material.emission = color
	material.emission_energy_multiplier = maxf(1.0, energy)

func _material(color: Color, metal: float, rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal
	material.roughness = rough
	material.emission_enabled = true
	material.emission = Color.BLACK
	return material

func _make_blade(parent: Node3D, low: PackedVector3Array, mid: PackedVector3Array, tip: PackedVector3Array) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	_join(surface, low, mid)
	_join(surface, mid, tip)
	surface.generate_normals()
	_add_mesh(parent, surface.commit(), _blade, Vector3.ZERO)

func _add_gem(parent: Node3D, point: Vector3) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.036
	mesh.height = 0.075
	mesh.radial_segments = 6
	mesh.rings = 3
	_add_mesh(parent, mesh, _gem, point)

func _ring(y: float, width: float, depth: float) -> PackedVector3Array:
	var shoulder := width * 0.60
	return PackedVector3Array([
		Vector3(-width, y, 0), Vector3(-shoulder, y, depth),
		Vector3(shoulder, y, depth), Vector3(width, y, 0),
		Vector3(shoulder, y, -depth), Vector3(-shoulder, y, -depth)
	])

func _join(mesh: SurfaceTool, lower: PackedVector3Array, upper: PackedVector3Array) -> void:
	var pointed := upper[0].is_equal_approx(upper[1])
	for i in range(lower.size()):
		var next := (i + 1) % lower.size()
		mesh.set_color(FACE if i % 3 == 1 else EDGE)
		# Godot mesh faces use clockwise winding when viewed from outside.
		mesh.add_vertex(lower[i])
		mesh.add_vertex(upper[i])
		mesh.add_vertex(lower[next])
		if not pointed:
			mesh.add_vertex(lower[next])
			mesh.add_vertex(upper[i])
			mesh.add_vertex(upper[next])

func _box(parent: Node3D, size: Vector3, point: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add_mesh(parent, mesh, material, point)

func _add_mesh(parent: Node3D, mesh: Mesh, material: Material, point: Vector3) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.position = point
	parent.add_child(piece)

func trail_base() -> Vector3:
	return _active.to_global(Vector3(0, 1.09 if _weapon_id == &"spear" else 0.15, 0))
