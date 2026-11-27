extends Node3D

const Meshes = preload("res://characters/duelist_meshes.gd")
const Palette = preload("res://characters/duelist_palette.gd")
const Kit = preload("res://characters/duelist_kit.gd")
const KITS = [preload("res://characters/data/knight.tres"), preload("res://characters/data/heavy.tres"),
	preload("res://characters/data/scout.tres")]
const PALETTES = [preload("res://characters/data/azure.tres"), preload("res://characters/data/garnet.tres")]
const WEAPONS = [&"sword", &"greatsword", &"spear"]
const Animator = preload("res://characters/duelist_animator.gd")
const Style = preload("res://characters/duelist_style.gd")
const TOON = preload("res://characters/duelist_toon.gdshader")
const OUTLINE = preload("res://characters/duelist_outline.gdshader")
const BLOB = preload("res://characters/blob_shadow.gdshader")
@export var settings: Style = preload("res://characters/data/duelist_style.tres")
var studio_ground := false

var outlines := true
var shadows := true
var secondary_motion := true
var _blob: MeshInstance3D
var _hit := 0.0
var _shown_hit := 0.0
var _line_tint := Color.TRANSPARENT
var _line_light := -1.0
var _charge := -1

var rig: Skeleton3D
var animator: Animator
var _spring_angle := 0.0
var _spring_velocity := 0.0
var _attachments: Dictionary = {}
var _indices: Dictionary = {}
var _parts: Array[MeshInstance3D] = []
var _outline_parts: Array[MeshInstance3D] = []
var _trim: Array[MeshInstance3D] = []
var _jewels: Array[MeshInstance3D] = []
var _materials: Dictionary = {}
var _overrides: Dictionary = {}
var _outline: ShaderMaterial
var _armored := false
var _weapon: StringName = &"sword"
var _team := 0
var _base := 0
var _rank := 0
var _enchant: StringName = &"none"

func _ready() -> void:
	_make_rig()
	_setup_surface()
	_rebuild()
	animator = Animator.new()
	animator.name = "Presentation"
	animator.rig = rig
	add_child(animator)

func _make_rig() -> void:
	rig = Skeleton3D.new()
	rig.name = "Rig"
	add_child(rig)
	_bone(&"hips", &"", Vector3(0, 0.86, 0))
	_bone(&"chest", &"hips", Vector3(0, 0.27, 0))
	_bone(&"head", &"chest", Vector3(0, 0.46, 0))
	_bone(&"cape", &"chest", Vector3(0, 0.23, 0.22))
	_bone(&"cape_tip", &"cape", Vector3(0, -0.43, 0.04))
	_bone(&"scarf", &"head", Vector3(-0.12, -0.08, 0.13))
	for direction in [-1, 1]:
		var suffix := "r" if direction > 0 else "l"
		_bone(StringName("upper_arm_" + suffix), &"chest", Vector3(direction * 0.36, 0.19, 0))
		_bone(StringName("forearm_" + suffix), StringName("upper_arm_" + suffix), Vector3(0, -0.25, -0.018))
		_bone(StringName("hand_" + suffix), StringName("forearm_" + suffix), Vector3(0, -0.20, -0.02))
		_bone(StringName("thigh_" + suffix), &"hips", Vector3(direction * 0.138, -0.055, 0))
		_bone(StringName("calf_" + suffix), StringName("thigh_" + suffix), Vector3(0, -0.366, 0))
		_bone(StringName("foot_" + suffix), StringName("calf_" + suffix), Vector3(0, -0.339, 0))
	rig.reset_bone_poses()

func _bone(label: StringName, parent: StringName, point: Vector3) -> void:
	var index := rig.get_bone_count()
	rig.add_bone(label)
	if not parent.is_empty():
		rig.set_bone_parent(index, _indices[parent])
	rig.set_bone_rest(index, Transform3D(Basis.IDENTITY, point))
	_indices[label] = index
	var socket := BoneAttachment3D.new()
	socket.name = "Socket_" + str(label)
	rig.add_child(socket)
	socket.bone_idx = index
	_attachments[label] = socket

func mount_weapon(socket: Node3D) -> void:
	socket.reparent(_attachments[&"hand_r"], false)
	socket.position = Vector3(0, -0.037, -0.045)

func set_cloth(color: Color) -> void:
	set_cosmetics(_weapon, 1 if color.r > color.b else 0, 0, _rank, _enchant)

func set_cosmetics(weapon_id: StringName, team: int, equipment: int, tier: int, enchant_id: StringName) -> void:
	var base := clampi(equipment - 1 if equipment > 0 else WEAPONS.find(weapon_id), 0, KITS.size() - 1)
	team = clampi(team, 0, PALETTES.size() - 1)
	var rebuild := base != _base or team != _team or weapon_id != _weapon
	_base = base
	_team = team
	_weapon = weapon_id
	var upgrade_changed := tier != _rank or enchant_id != _enchant
	_rank = tier
	_enchant = enchant_id
	if rebuild:
		_rebuild()
	elif upgrade_changed:
		_update_upgrade_parts()

func preview_part(slot: int, variant: int) -> void:
	if int(_overrides.get(slot, 0)) == variant:
		return
	if variant == 0:
		_overrides.erase(slot)
	else:
		_overrides[slot] = variant
	_rebuild()

func preview_part_variant(slot: int) -> int:
	return _overrides.get(slot, 0)

func _kit(slot: int) -> Kit:
	var variant := preview_part_variant(slot)
	return KITS[_base if variant == 0 or variant == 4 else variant - 1]

func _visible_slot(slot: int) -> bool:
	return _overrides.get(slot, 0) != 4

func _rebuild() -> void:
	for part in _parts:
		part.get_parent().remove_child(part)
		part.queue_free()
	_parts.clear()
	_outline_parts.clear()
	_trim.clear()
	_jewels.clear()
	_materials.clear()
	_build_materials(PALETTES[_team])
	if _visible_slot(0):
		_body(_kit(0))
	if _visible_slot(1):
		_helmet(_kit(1))
	if _visible_slot(2):
		_shoulders(_kit(2))
	if _visible_slot(3):
		_chest_plate(_kit(3))
	if _visible_slot(4):
		_bracers(_kit(4))
	if _visible_slot(5):
		_greaves(_kit(5))
	if _visible_slot(6):
		_cape(_kit(6))
	if _visible_slot(7):
		_belt(_kit(7))
	if _weapon == &"sword":
		_shield()
	_update_upgrade_parts()
	_shown_hit = -1.0

func _setup_surface() -> void:
	_outline = ShaderMaterial.new()
	_outline.shader = OUTLINE
	_outline.set_shader_parameter("thickness", settings.line_width)
	_blob = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = settings.shadow_size
	_blob.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = BLOB
	material.set_shader_parameter("opacity", settings.shadow_opacity)
	_blob.material_override = material
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blob)
	_blob.top_level = true

func _build_materials(palette: Palette) -> void:
	for key in [&"cloth", &"cloth_shadow", &"metal", &"edge", &"leather", &"lining", &"skin", &"emblem", &"enamel", &"ink"]:
		var material := ShaderMaterial.new()
		material.shader = TOON
		material.set_shader_parameter("base_tint", palette.get(key))
		material.set_shader_parameter("rim_tint", settings.rim_color)
		material.set_shader_parameter("rim_power", settings.rim_strength)
		material.set_shader_parameter("low_band", settings.low_band)
		material.set_shader_parameter("high_band", settings.high_band)
		material.set_shader_parameter("softness", settings.softness)
		material.set_shader_parameter("shadow_value", settings.shadow_value)
		material.set_shader_parameter("metal_grade", 0.86 if key in [&"metal", &"edge"] else (0.30 if key == &"enamel" else 0.08))
		material.set_shader_parameter("metal_gloss", settings.metal_gloss)
		_materials[key] = material


func _body(kit: Kit) -> void:
	_round(&"chest", Vector3(0, 0.02, 0), kit.torso_scale, &"cloth")
	_round(&"chest", Vector3(0, 0.29, 0), Vector3(0.31, 0.15, 0.29), &"cloth_shadow")
	_round(&"hips", Vector3(0, 0.027, 0), Vector3(kit.belt_width, 0.28, 0.33), &"cloth_shadow")
	var skirt := Vector3(kit.tabard_width, 0.38, 0.074)
	_plate(&"hips", Vector3(0, -0.147, -0.16), skirt, &"cloth", &"chest")
	_part(&"hips", Meshes.cube(), Vector3(0, -0.23, -0.205), Vector3(kit.tabard_width * 0.74, 0.045, 0.012), &"emblem")
	for suffix in ["l", "r"]:
		_round(StringName("upper_arm_" + suffix), Vector3(0, -0.12, 0), Vector3(0.20, 0.34, 0.22), &"cloth_shadow")
		_round(StringName("forearm_" + suffix), Vector3(0, -0.085, 0), Vector3(0.16, 0.27, 0.17), &"leather")
		_round(StringName("hand_" + suffix), Vector3(0, -0.038, -0.028), Vector3(0.155, 0.17, 0.148), &"leather")
		_round(StringName("thigh_" + suffix), Vector3(0, -0.16, 0.01), Vector3(0.235, 0.44, 0.27), &"cloth_shadow")
		_round(StringName("calf_" + suffix), Vector3(0, -0.13, 0.014), Vector3(0.16, 0.39, 0.21), &"leather")
		_round(StringName("foot_" + suffix), Vector3(0, 0.004, -0.087), Vector3(0.196, 0.143, 0.34), &"leather")
		_round(StringName("foot_" + suffix), Vector3(0, -0.019, -0.159), Vector3(0.19, 0.10, 0.21), &"metal")

func _helmet(kit: Kit) -> void:
	var kind := kit.helmet_variant
	var scale := Vector3(0.38, 0.41, 0.37) if kind == 0 else (Vector3(0.44, 0.45, 0.41) if kind == 1 else Vector3(0.37, 0.40, 0.36))
	_round(&"head", Vector3(0, 0.048, 0.018), scale, &"cloth_shadow" if kind == 2 else &"metal")
	if kind == 2:
		_round(&"head", Vector3(0, 0.027, -0.148), Vector3(0.247, 0.251, 0.127), &"skin")
		_round(&"head", Vector3(0, -0.10, -0.082), Vector3(0.316, 0.15, 0.285), &"cloth")
		for direction in [-1, 1]:
			_round(&"head", Vector3(direction * 0.058, 0.056, -0.205), Vector3(0.041, 0.036, 0.022), &"ink")
		_part(&"scarf", Meshes.cloth_piece(false), Vector3.ZERO, Vector3(0.26, 0.34, 0.25), &"cloth")
		_round(&"head", Vector3(0.035, 0.183, 0.057), Vector3(0.31, 0.15, 0.27), &"cloth")
	else:
		_plate(&"head", Vector3(0, 0.04, -0.157), Vector3(scale.x * 0.85, 0.30, 0.12), &"ink", &"chest")
		_plate(&"head", Vector3(0, -0.028, -0.186), Vector3(scale.x * 0.75, 0.173, 0.11), &"metal", &"chest")
		_round(&"head", Vector3(0, 0.111, -0.16), Vector3(scale.x * 0.88, 0.092, 0.15), &"edge")
		for direction in [-1, 1]:
			_round(&"head", Vector3(direction * scale.x * 0.47, 0.006, -0.015), Vector3(0.074, 0.20, 0.198), &"metal",
				Vector3(0, direction * 0.13, direction * 0.25))
		if kind == 1:
			_plate(&"head", Vector3(0, 0.139, 0.021), Vector3(0.09, 0.25, 0.32), &"cloth", &"diamond")
		else:
			_round(&"head", Vector3(0, 0.217, 0.05), Vector3(0.089, 0.094, 0.16), &"edge")
		_jewels.append(_plate(&"head", Vector3(0, 0.113, -0.239), Vector3(0.059, 0.085, 0.052), &"enamel", &"diamond"))

func _shoulders(kit: Kit) -> void:
	for direction in [-1, 1]:
		var arm := &"upper_arm_r" if direction > 0 else &"upper_arm_l"
		var point := Vector3(direction * 0.028, 0.01, 0.01)
		_round(arm, point, kit.shoulder_scale, &"metal", Vector3(0, 0, direction * 0.25))
		var rim := kit.shoulder_scale * Vector3(1.02, 0.31, 0.96)
		_round(arm, point + Vector3(direction * 0.019, -0.069, -0.015), rim, &"edge", Vector3(0, 0, direction * 0.26))
		if kit.chest_layers >= 2:
			_round(arm, point + Vector3(direction * 0.014, -0.12, 0.014),
				kit.shoulder_scale * Vector3(0.82, 0.55, 0.85), &"metal", Vector3(0, 0, direction * 0.15))
		_trim.append(_plate(arm, point + Vector3(direction * 0.028, 0.017, -kit.shoulder_scale.z * 0.51),
			Vector3(0.076, 0.086, 0.035), &"edge", &"diamond"))

func _chest_plate(kit: Kit) -> void:
	var size := kit.torso_scale * Vector3(0.88, 0.91, 0.58)
	var z := -kit.torso_scale.z * 0.37
	_plate(&"chest", Vector3(0, 0.025, z), size, &"edge", &"chest")
	_plate(&"chest", Vector3(0, 0.030, z - 0.025), size * Vector3(0.91, 0.91, 0.91), &"metal", &"chest")
	for i in range(kit.chest_layers - 1):
		_plate(&"chest", Vector3(0, -0.144 - i * 0.052, z - 0.026),
			Vector3(size.x * (0.80 - i * 0.09), 0.135, 0.088), &"metal", &"chest")
	_emblem(&"chest", Vector3(0, 0.055, z - size.z * 0.52 - 0.039), 0.155)
	_jewels.append(_plate(&"chest", Vector3(0, 0.172, z - size.z * 0.45 - 0.025),
		Vector3(0.052, 0.065, 0.045), &"enamel", &"diamond"))

func _bracers(kit: Kit) -> void:
	for arm in [&"forearm_l", &"forearm_r"]:
		_round(arm, Vector3(0, -0.121, -0.036), kit.bracer_scale, &"metal")
		_round(arm, Vector3(0, -0.188, -0.036), kit.bracer_scale * Vector3(1.04, 0.23, 1.04), &"edge")
		_trim.append(_plate(arm, Vector3(0, -0.11, -0.145), Vector3(0.078, 0.107, 0.029), &"edge", &"diamond"))

func _greaves(kit: Kit) -> void:
	for leg in [&"calf_l", &"calf_r"]:
		_round(leg, Vector3(0, -0.128, -0.076), kit.greave_scale, &"metal")
		_plate(leg, Vector3(0, -0.012, -0.145), Vector3(kit.greave_scale.x * 0.94, 0.15, 0.063), &"edge", &"chest")

func _cape(kit: Kit) -> void:
	if not kit.has_cape:
		return
	_part(&"cape", Meshes.cloth_piece(false), Vector3(0, 0, 0), Vector3(kit.cape_span, 0.43, 0.42), &"cloth_shadow")
	_part(&"cape_tip", Meshes.cloth_piece(true), Vector3(0, 0.005, -0.038),
		Vector3(kit.cape_span, 0.51 if kit.wide_cape else 0.43, 0.42), &"cloth")
	for direction in [-1, 1]:
		_round(&"chest", Vector3(direction * 0.21, 0.22, -0.106), Vector3(0.079, 0.082, 0.071), &"edge")

func _belt(kit: Kit) -> void:
	_round(&"hips", Vector3(0, 0.012, 0), Vector3(kit.belt_width + 0.031, 0.116, 0.389), &"leather")
	_plate(&"hips", Vector3(0, 0.012, -0.201), Vector3(0.17, 0.126, 0.08), &"edge", &"chest")
	_plate(&"hips", Vector3(0, 0.007, -0.241), Vector3(0.087, 0.068, 0.033), &"cloth_shadow", &"diamond")
	_round(&"hips", Vector3(-kit.belt_width * 0.45, -0.09, 0.075), Vector3(0.178, 0.21, 0.15), &"leather")

func _shield() -> void:
	_plate(&"forearm_l", Vector3(-0.062, -0.081, -0.20), Vector3(0.49, 0.72, 0.18), &"edge", &"shield")
	_plate(&"forearm_l", Vector3(-0.062, -0.076, -0.242), Vector3(0.433, 0.63, 0.15), &"cloth", &"shield")
	_emblem(&"forearm_l", Vector3(-0.062, -0.079, -0.328), 0.255)
	_jewels.append(_plate(&"forearm_l", Vector3(-0.06, 0.145, -0.297), Vector3(0.072, 0.084, 0.04), &"enamel", &"diamond"))

func _emblem(parent: StringName, position: Vector3, size: float) -> void:
	var diamond: bool = PALETTES[_team].emblem_shape == 1
	var kind := &"diamond" if diamond else &"chevron"
	_plate(parent, position, Vector3(size, size * 0.64, 0.018), &"emblem", kind)
	if not diamond:
		_plate(parent, position + Vector3(0, -size * 0.27, 0.003),
			Vector3(size, size * 0.64, 0.018), &"emblem", kind)

func _update_upgrade_parts() -> void:
	for part in _trim:
		part.visible = _rank >= settings.upgrade_trim
	for part in _jewels:
		part.visible = _rank >= settings.upgrade_jewel
	var enchanted := _rank >= settings.enchant_rank and _enchant in [&"light", &"dark"]
	var tint := settings.light_color if _enchant == &"light" else settings.dark_color
	for key in [&"enamel", &"emblem"]:
		var material := _materials[key] as ShaderMaterial
		material.set_shader_parameter("crest_glow", tint if enchanted else Color.BLACK)
		material.set_shader_parameter("crest_energy",
			(settings.ornament_energy if key == &"enamel" else settings.ornament_energy * 0.31) if enchanted else 0.0)
	_update_line_color()

func _round(parent: StringName, position: Vector3, scale: Vector3, color: StringName, turn := Vector3.ZERO) -> MeshInstance3D:
	return _part(parent, Meshes.rounded(), position, scale, color, turn)

func _plate(parent: StringName, position: Vector3, scale: Vector3, color: StringName, kind: StringName) -> MeshInstance3D:
	return _part(parent, Meshes.plate(kind), position, scale, color)

func _part(parent: StringName, mesh: Mesh, position: Vector3, scale: Vector3, color: StringName, turn := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _materials[color]
	node.position = position
	node.scale = scale
	node.rotation = turn
	if color not in [&"emblem", &"ink", &"enamel"] and mesh != Meshes.cloth_piece(true) and mesh != Meshes.cloth_piece(false):
		_outline_parts.append(node)
		if outlines:
			node.material_overlay = _outline
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_attachments[parent].add_child(node)
	_parts.append(node)
	return node

func set_armor_outline(active: bool, _previous_settings, _simplified: bool) -> void:
	if _armored != active:
		_armored = active
		_update_line_color()

func set_cosmetic_quality(show_outline: bool, show_shadow: bool, show_secondary: bool) -> void:
	secondary_motion = show_secondary
	if shadows != show_shadow:
		shadows = show_shadow
		_blob.visible = shadows
		for part in _parts:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if outlines != show_outline:
		outlines = show_outline
		for part in _outline_parts:
			part.material_overlay = _outline if outlines else null

func hit_flash() -> void:
	_hit = settings.hit_strength
	_update_line_color()

func update_surface(delta: float, charge: int) -> void:
	_charge = charge
	_hit *= exp(-settings.hit_decay * delta)
	if _hit < 0.002:
		_hit = 0.0
	if not is_equal_approx(_shown_hit, _hit):
		_shown_hit = _hit
		for material: ShaderMaterial in _materials.values():
			material.set_shader_parameter("hit_flash", _hit)
	_update_line_color()
	if shadows:
		var ground := 0.001 if studio_ground else settings.ground_y
		var floor_distance := maxf(0.0, global_position.y - ground)
		_blob.global_position = Vector3(global_position.x, ground, global_position.z)
		_blob.scale = Vector3(1.0 + floor_distance * 0.65, 1.0, 1.0 + floor_distance * 0.65)
		(_blob.material_override as ShaderMaterial).set_shader_parameter("opacity",
			settings.shadow_opacity / (1.0 + floor_distance * 3.5))

func _update_line_color() -> void:
	var tint := settings.line_ink
	if _rank >= settings.enchant_rank and _enchant in [&"light", &"dark"]:
		tint = tint.lerp(settings.light_color if _enchant == &"light" else settings.dark_color, 0.53)
	if _charge >= 0:
		tint = tint.lerp(settings.charge_colors[clampi(_charge, 0, settings.charge_colors.size() - 1)], 0.76)
	if _armored:
		tint = tint.lerp(settings.armor_tint, 0.46)
	tint = tint.lerp(Color.WHITE, _hit)
	if not tint.is_equal_approx(_line_tint):
		_line_tint = tint
		_outline.set_shader_parameter("line_color", tint)
	var light := 0.40 if _charge >= 0 or _armored else 0.0
	if not is_equal_approx(light, _line_light):
		_line_light = light
		_outline.set_shader_parameter("outline_light", light)


func preview_animation(clip: StringName, time: float, delta: float) -> void:
	animator.preview(clip, time)
	_apply_stance(clip)
	_animate_secondary(delta, 0.56 if clip in [&"Move", &"Strafe", &"Dodge", &"Rush"] else 0.0, time)
	_ground_feet(clip in [&"Idle", &"Move", &"Strafe", &"Guard"])
	if get_parent().has_method("preview_weapon_pose"):
		get_parent().preview_weapon_pose(clip, animator.phase_marker)

func pose_animation(clip: StringName, position: float, delta: float, speed: float, clock: float) -> void:
	animator.sample(clip, position)
	_apply_stance(clip)
	_animate_secondary(delta, speed, clock)
	_ground_feet(clip in [&"Idle", &"Move", &"Strafe", &"Guard", &"Charge"])

func _apply_stance(clip: StringName) -> void:
	if clip not in [&"Idle", &"Move", &"Strafe"]:
		return
	if _weapon == &"sword":
		_add_bone_rotation(&"upper_arm_l", Vector3(0.44, 0.10, -0.12))
	elif _weapon == &"greatsword":
		_add_bone_rotation(&"upper_arm_r", Vector3(0.27, -0.22, 0.24))
		_add_bone_rotation(&"forearm_r", Vector3(0.43, -0.12, 0.09))
	else:
		_add_bone_rotation(&"upper_arm_r", Vector3(0.50, 0.21, 0.09))
		_add_bone_rotation(&"upper_arm_l", Vector3(0.62, -0.30, -0.04))

func _add_bone_rotation(bone: StringName, angles: Vector3) -> void:
	var index: int = _indices[bone]
	rig.set_bone_pose_rotation(index, rig.get_bone_pose_rotation(index) * Quaternion.from_euler(angles))

func _animate_secondary(delta: float, motion: float, clock: float) -> void:
	if not secondary_motion:
		_spring_angle = 0.0
		_spring_velocity = 0.0
		return
	var dt := clampf(delta, 0.0, 1.0 / 24.0)
	var target := sin(clock * 5.1) * (0.048 + motion * 0.10) - motion * 0.37
	_spring_velocity += ((target - _spring_angle) * settings.spring_strength - _spring_velocity * settings.spring_damping) * dt
	_spring_angle += _spring_velocity * dt
	_add_bone_rotation(&"cape", Vector3(_spring_angle, 0, sin(clock * 4.7) * 0.048))
	_add_bone_rotation(&"cape_tip", Vector3(_spring_angle * 0.62, 0, sin(clock * 5.5) * 0.09))
	_add_bone_rotation(&"scarf", Vector3(_spring_angle * 0.67, 0, sin(clock * 6.3) * 0.11))

func _ground_feet(enabled: bool) -> void:
	for bone in [&"foot_l", &"foot_r"]:
		var index: int = _indices[bone]
		rig.set_bone_pose_position(index, rig.get_bone_rest(index).origin)
	if not enabled:
		return
	rig.force_update_all_bone_transforms()
	for bone in [&"foot_l", &"foot_r"]:
		var index: int = _indices[bone]
		var foot := rig.get_bone_global_pose(index)
		var height := rig.to_global(foot.origin).y
		var desired := maxf(global_position.y, settings.ground_y) + 0.062
		var adjust := desired - height
		if absf(adjust) > settings.foot_limit:
			continue
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(index))
		var rig_offset := rig.global_basis.inverse() * Vector3.UP * adjust
		var pos := rig.get_bone_rest(index).origin + parent.basis.inverse() * rig_offset
		rig.set_bone_pose_position(index, pos)
