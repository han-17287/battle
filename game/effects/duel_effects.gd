extends Node3D

const Session = preload("res://network/duel_session.gd")
const Preset = preload("res://effects/effect_preset.gd")
const Settings = preload("res://effects/effect_settings.gd")
const Combat = preload("res://combat/fighter_combat.gd")
const GLOW = preload("res://effects/fx_glow.gdshader")
const SURFACE = preload("res://effects/fx_surface.gdshader")
const SCREEN = preload("res://effects/fx_screen.gdshader")
const RING = preload("res://effects/fx_ring.gdshader")
const SMOKE = preload("res://effects/fx_smoke.gdshader")
const Ribbon = preload("res://effects/blade_ribbon.gd")
const RibbonStyle = preload("res://effects/blade_ribbon.tres")
const Impact = preload("res://effects/impact_particles.gd")
const Config = preload("res://effects/fx_pipeline_settings.gd")
const Cue = preload("res://effects/fx_cue.gd")

signal sound_cue(event_id: StringName, point: Vector3, strength: int)

@export var settings: Settings = preload("res://effects/combat_effects.tres")
@export var greatsword_settings: Settings = preload("res://effects/greatsword_effects.tres")
@export var pipeline: Config = preload("res://effects/pipeline.tres")
@export var manual_step := false
@export var view_camera: Camera3D
@onready var duel: Session = $"../Session"

var quality := 2
var simplified := false
var _meshes: Dictionary = {}
var _catalog: Dictionary = {}
var _wave_profiles: Dictionary = {}
var _slots: Array[Dictionary] = []
var _charge: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _particles: Array[GPUParticles3D] = []
var _tone: AudioStreamPlayer
var _screen: ColorRect
var _screen_material: ShaderMaterial
var _trauma := 0.0
var _zoom := 0.0
var _blur := 0.0
var _flash := 0.0
var _flash_left := 0.0
var _flash_fresh := false
var _chill := 0.0
var _chill_left := 0.0
var _impact_point := Vector3.ZERO
var _light_point := Vector3.ZERO
var _light_left := 0.0
var _light_tint := Color.WHITE
var _base_fov := 52.0
var _cues: Dictionary = {}
var _phase_layers: Dictionary = {}
var _ribbons: Array[Ribbon] = []
var _ribbon_cursor := [0, 0]
var _ribbon_pending := [0.0, 0.0]
var _impact: Impact
var _time := 0.0
var _particle_cursor := 0
var _afterimage_left := [0.0, 0.0]
var _inflow: Array[MeshInstance3D] = []

func _ready() -> void:
	for shape in Preset.Shape.values():
		_meshes[shape] = _geometry(shape)
	for library in [settings, greatsword_settings]:
		for preset in library.presets:
			if not _catalog.has(preset.event):
				_catalog[preset.event] = []
			_catalog[preset.event].append(preset)
	for weapon in Combat.WEAPONS.values():
		for skill in weapon.skills:
			if skill.wave_speed > 0.0:
				_wave_profiles[skill.event] = skill
	for cue in pipeline.cues:
		_cues[cue.id] = cue
	for preset in pipeline.layers:
		if not _phase_layers.has(preset.event):
			_phase_layers[preset.event] = []
		_phase_layers[preset.event].append(preset)
	_impact = Impact.new()
	_impact.config = pipeline
	add_child(_impact)
	for i in range(4):
		var ribbon := Ribbon.new()
		add_child(ribbon)
		_ribbons.append(ribbon)
	if view_camera != null:
		_base_fov = view_camera.fov
	for i in range(settings.mesh_budget[-1]):
		var mesh := _make_mesh(GLOW)
		_slots.append({"mesh": mesh, "preset": null, "age": 0.0, "position": Vector3.ZERO})
	for i in range(2):
		var mesh := _make_mesh(GLOW)
		mesh.mesh = _meshes[Preset.Shape.SWIRL]
		_charge.append(mesh)
		var particles := _make_mesh(GLOW)
		particles.mesh = _meshes[Preset.Shape.SHARDS]
		_inflow.append(particles)
		_particles.append(_make_dust())
	for i in range(settings.light_budget[-1]):
		var light := OmniLight3D.new()
		light.omni_range = settings.stage_light_range
		light.shadow_enabled = false
		light.hide()
		add_child(light)
		_lights.append(light)
	_screen_material = ShaderMaterial.new()
	_screen_material.shader = SCREEN
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_screen = ColorRect.new()
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.material = _screen_material
	_screen.hide()
	layer.add_child(_screen)
	if DisplayServer.get_name() != "headless":
		_tone = AudioStreamPlayer.new()
		_tone.stream = _make_tone()
		_tone.volume_db = -18.0
		add_child(_tone)
	duel.visual.connect(_event)
	duel.first.footstep.connect(_footstep)
	duel.second.footstep.connect(_footstep)
	if manual_step:
		set_process(false)

func _footstep(point: Vector3) -> void:
	sound_cue.emit(&"footstep", point, 1)
	if quality > 0 and not simplified and _on_screen(point):
		_dust(point, Vector3.ZERO, 0.35)

func _event(kind: StringName, point: Vector3, facing: Vector3, power: int, fighter: int, tier: int) -> void:
	var phase := str(kind).get_slice("/", 0)
	if phase == "pre" or phase == "impact" or phase == "after":
		_play_phase(StringName(str(kind).get_slice("/", 1)), phase, point, facing, power, fighter, tier)
		return
	sound_cue.emit(kind, point, power)
	if kind == &"parry_denied":
		if _local_index() == fighter:
			_trauma = maxf(_trauma, settings.denied_shake * 5.0)
			_play_tone(settings.denied_tone)
		return
	if kind == &"charge_step":
		if _local_index() == fighter:
			_play_tone(settings.charge_tone[clampi(power, 0, settings.charge_tone.size() - 1)])
		if power == 3:
			_play_phase(kind, "main", point, facing, power, fighter, tier)
		return
	if kind == &"heavy_charge_step":
		return
	if kind == &"evade":
		var enemy := duel.second if fighter == 0 else duel.first
		var skin := palette(fighter, tier)
		_layer(&"flurry_lines", enemy.global_position, facing, power, tier, skin, kind, 1.0)
		if fighter == _local_index():
			_chill_left = pipeline.flurry_screen_time
			_chill = 1.0
			_impact_point = enemy.global_position + Vector3.UP
	if kind == &"critical" and power >= 3:
		kind = &"jackpot"
	if _cues.has(kind):
		_play_phase(kind, "main", point, facing, power, fighter, tier)
		# Contacts for defensive and ground events occur at the authoritative event.
		if kind in [&"guard", &"parry", &"guard_break", &"landing", &"critical", &"jackpot"]:
			_play_phase(kind, "impact", point, facing, power, fighter, tier)
		elif kind in [&"dodge", &"evade"]:
			_play_phase(kind, "after", point, facing, power, fighter, tier)
		return
	if _phase_layers.has(kind):
		var skin := palette(fighter, tier)
		_layer(kind, point, facing, power, tier, skin, kind, 1.0)
		return
	for preset: Preset in _catalog.get(kind, []):
		if _eligible(preset):
			_spawn(preset, point, facing, power, tier, Color.WHITE, kind)

func play_preview_phase(id: StringName, stage: String, point: Vector3, facing: Vector3, power: int, fighter: int, tier: int) -> void:
	_play_phase(id, stage, point, facing, power, fighter, tier)

func _play_phase(id: StringName, stage: String, point: Vector3, facing: Vector3, power: int, fighter: int, tier: int) -> void:
	var cue: Cue = _cues.get(id)
	if cue == null:
		return
	var pawn := duel.first if fighter == 0 else duel.second
	var skin := palette(fighter, tier)
	sound_cue.emit(StringName(stage + "/" + str(id)), point, power)
	match stage:
		"pre":
			_layer(cue.anticipation, pawn.armament.tip_position(), facing, power, tier, skin, id, cue.weight)
		"main":
			_layer(cue.main, point, facing, power, tier, skin, id, cue.weight)
			if cue.ribbon:
				_begin_ribbon(cue, pawn, fighter, power, tier, skin)
			if id == &"flurry" or (manual_step and id == &"evade"):
				_chill = 1.0
				_chill_left = pipeline.flurry_screen_time
				_impact_point = duel.second.global_position + Vector3.UP if fighter == 0 else duel.first.global_position + Vector3.UP
		"impact":
			if cue.impact.is_empty() or not _on_screen(point):
				return
			match id:
				&"parry": skin = pipeline.parry_color
				&"guard", &"guard_break": skin = pipeline.guard_color
				&"landing", &"collapse": skin = pipeline.landing_color
			var contact := point
			if id not in [&"guard", &"parry", &"guard_break", &"landing", &"collapse"]:
				contact -= facing.normalized() * pipeline.contact_offset
			_impact_point = contact + Vector3.UP
			if id not in [&"guard", &"parry", &"guard_break", &"landing", &"critical", &"jackpot"]:
				var defender := duel.second if fighter == 0 else duel.first
				defender.model.hit_flash()
			_layer(cue.impact, contact, facing, power, tier, skin, id, cue.weight)
			_impact.emit_burst(_impact_point, skin, cue.weight, quality, simplified,
				cue.impact == &"hit_ground" or cue.weight >= 1.32)
			if not simplified and settings.light_budget[quality] > 0:
				_light_left = pipeline.light_time
				_light_point = _impact_point
				_light_tint = skin
			var enchant: StringName = duel.effect_loadout(fighter)[1]
			if tier >= pawn.combat.rules.enchant_tier and pipeline.enchant_colors.has(enchant) and not simplified:
				_layer(StringName("enchant_" + str(enchant)), point, facing, power, tier, skin, id, cue.weight)
			if not simplified and not manual_step:
				_layer(cue.aftermath, point, facing, power, tier, skin, id, cue.weight)
		"after":
			if not simplified:
				_layer(cue.aftermath, point, facing, power, tier, skin, id, cue.weight)

func _layer(name: StringName, point: Vector3, facing: Vector3, power: int, tier: int,
		skin: Color, event_id: StringName, weight: float) -> void:
	if name.is_empty() or not _on_screen(point):
		return
	for preset: Preset in _phase_layers.get(name, []):
		if not _eligible(preset):
			continue
		_spawn(preset, point, facing, power, tier, skin, event_id)
		if preset.dust and not preset.follows_wave and preset.delay <= 0.0:
			_dust(point, facing if preset.directional_dust else Vector3.ZERO)
		_trauma = minf(1.0, _trauma + preset.shake * (1.0 + (maxi(power, 1) - 1) * settings.combo_shake_gain) * 3.0)
		_zoom = maxf(_zoom, preset.zoom)
		_blur = maxf(_blur, preset.blur)
		_flash = maxf(_flash, preset.flash)
		if preset.flash > 0.0:
			_flash_left = pipeline.flash_time
			_flash_fresh = true
		if preset.hitstop > 0.0:
			duel.first.visual_hitstop(preset.hitstop * weight, pipeline.impact_slow_rate)
			duel.second.visual_hitstop(preset.hitstop * weight, pipeline.impact_slow_rate)

func _eligible(preset: Preset) -> bool:
	return quality >= preset.minimum_quality and (not simplified or not preset.extra_layer)

func _on_screen(point: Vector3) -> bool:
	var cam := camera()
	var near := point + Vector3.UP
	if cam.global_position.distance_squared_to(near) > pow(pipeline.cull_distance, 2.0) or cam.is_position_behind(near):
		return false
	var visible_size := cam.get_viewport().get_visible_rect().size
	if visible_size.x <= 0.0 or visible_size.y <= 0.0:
		return true
	var uv := cam.unproject_position(near) / visible_size
	var margin := pipeline.view_margin
	return Rect2(Vector2.ONE * -margin, Vector2.ONE * (1.0 + margin * 2.0)).has_point(uv)

func palette(fighter: int, tier: int) -> Color:
	var pawn := duel.first if fighter == 0 else duel.second
	var fight := pawn.combat
	var gear := duel.effect_loadout(fighter)
	if tier >= fight.rules.enchant_tier and pipeline.enchant_colors.has(gear[1]):
		return pipeline.enchant_colors[gear[1]]
	return pipeline.weapon_colors.get(gear[0], Color("#64b6ff"))

func _begin_ribbon(cue: Cue, pawn: Node3D, index: int, power: int, tier: int, skin: Color) -> void:
	_ribbon_cursor[index] = 1 - _ribbon_cursor[index]
	var ribbon := _ribbons[index * 2 + _ribbon_cursor[index]]
	var recent := _ribbons[index * 2 + 1 - _ribbon_cursor[index]]
	recent.tail_only()
	var amp := 1.0 + tier * pipeline.tier_energy + (maxi(power, 1) - 1) * 0.11
	var width := cue.width * (1.0 + tier * pipeline.tier_scale + (maxi(power, 1) - 1) * 0.068)
	ribbon.begin(pawn.armament, Color.WHITE, skin, width,
		minf(amp, pipeline.brightness_cap / RibbonStyle.brightness), cue.active + 0.035)
	_ribbon_pending[index] = 0.10

func _play_tone(tone: float) -> void:
	if _tone != null:
		_tone.pitch_scale = tone
		_tone.play()

func _local_index() -> int:
	return 1 if duel.local == duel.second else 0

func _spawn(preset: Preset, point: Vector3, facing: Vector3, power: int, tier: int, skin: Color, event_id: StringName) -> void:
	for i in range(settings.mesh_budget[quality]):
		var slot := _slots[i]
		var draw: MeshInstance3D = slot.mesh
		if slot.preset != null:
			continue
		var shader := GLOW
		if preset.shape == Preset.Shape.CRACK:
			shader = SURFACE
		elif preset.shape == Preset.Shape.RING:
			shader = RING
		elif preset.shape == Preset.Shape.SMOKE:
			shader = SMOKE
		var material := draw.material_override as ShaderMaterial
		material.shader = shader
		if shader != SURFACE:
			material.set_shader_parameter("grain", RibbonStyle.noise)
		var inner := preset.color
		inner.a = minf(inner.a, settings.alpha_limit)
		material.set_shader_parameter("inner_color", inner)
		material.set_shader_parameter("visibility", 1.0)
		var boost := 1.0
		if shader != SURFACE:
			var outer := preset.accent.lerp(skin, 0.62)
			outer.a = preset.accent.a
			outer.a = minf(outer.a, settings.alpha_limit)
			material.set_shader_parameter("outer_color", outer)
			material.set_shader_parameter("energy", minf(pipeline.brightness_cap, preset.energy + tier * settings.tier_energy_gain))
		if shader == RING:
			material.set_shader_parameter("thickness", preset.ring_width)
		if preset.shape == Preset.Shape.RIBBON:
			boost += tier * settings.tier_width_gain + maxf(0.0, power - 1) * 0.06
		slot.preset = preset
		slot.age = -preset.delay
		slot.fresh = preset.delay <= 0.0 and preset.duration <= pipeline.flash_time + 0.001
		slot.point = point
		slot.boost = boost
		draw.mesh = _meshes[preset.shape]
		var height := point.y if preset.shape != Preset.Shape.CRACK else -0.04
		draw.rotation = Vector3(preset.tilt, 0, 0)
		draw.rotation.y = atan2(-facing.x, -facing.z) + preset.yaw_offset
		draw.position = Vector3(point.x, height, point.z) + Basis(Vector3.UP, draw.rotation.y) * preset.offset
		slot.origin = draw.position
		slot.heading = facing
		slot.travel = 0.0
		slot.last_dust = 0.0
		if preset.follows_wave and _wave_profiles.has(event_id):
			var attack = _wave_profiles[event_id]
			slot.travel = attack.reach
			slot.speed = attack.wave_speed
			var probe := point + Vector3.UP * 0.46
			var ray := PhysicsRayQueryParameters3D.create(probe, probe + facing * attack.reach, 1)
			var boundary := get_world_3d().direct_space_state.intersect_ray(ray)
			if not boundary.is_empty():
				slot.travel = maxf(0.0, probe.distance_to(boundary.position) - attack.wave_depth * 0.5)
		if preset.event == &"jump_slash":
			draw.rotation.z = 0.88
		draw.scale = preset.stretch * preset.size * boost
		draw.visible = preset.delay <= 0.0
		return

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	_time += delta
	var fade := exp(-settings.camera_decay * delta)
	_trauma = maxf(0.0, _trauma - pipeline.camera_trauma_decay * delta)
	_zoom *= fade
	_blur *= fade
	if _flash_fresh:
		_flash_fresh = false
	else:
		_flash_left = maxf(0.0, _flash_left - delta)
	if _flash_left <= 0.0:
		_flash = 0.0
	_chill_left = maxf(0.0, _chill_left - delta)
	if _chill_left <= 0.0:
		_chill *= fade
	_light_left = maxf(0.0, _light_left - delta)

	for i in range(_slots.size()):
		var slot := _slots[i]
		var draw: MeshInstance3D = slot.mesh
		var preset: Preset = slot.preset
		if preset == null:
			continue
		if slot.fresh:
			slot.fresh = false
		else:
			slot.age += delta
		if slot.age < 0.0:
			continue
		var life: float = clampf(slot.age / preset.duration, 0.0, 1.0)
		if life >= 1.0 or i >= settings.mesh_budget[quality] or not _eligible(preset):
			draw.hide()
			slot.preset = null
			continue
		if not draw.visible and preset.dust and not preset.follows_wave:
			_dust(slot.point, slot.heading if preset.directional_dust else Vector3.ZERO)
		draw.show()
		var material := draw.material_override as ShaderMaterial
		material.set_shader_parameter("visibility", pow(1.0 - life, 1.12))
		if preset.shape != Preset.Shape.CRACK:
			material.set_shader_parameter("clock", _time)
		draw.scale = preset.stretch * lerpf(preset.size, preset.end_size, life) * slot.boost
		if preset.follows_wave:
			var distance := minf(slot.travel, slot.age * slot.speed)
			draw.position = slot.origin + slot.heading * distance
			if preset.dust and distance < slot.travel and slot.age - slot.last_dust >= settings.wave_dust_interval:
				_dust(draw.global_position, slot.heading if preset.directional_dust else Vector3.ZERO)
				slot.last_dust = slot.age
		elif not preset.drift.is_zero_approx():
			draw.position = slot.origin + preset.drift * life
		if preset.shape in [Preset.Shape.STAR, Preset.Shape.RAYS, Preset.Shape.SHARDS, Preset.Shape.SMOKE]:
			var eye := camera().global_position
			if draw.global_position.distance_squared_to(eye) > 0.001:
				draw.look_at(eye)
				if preset.event == &"stun_star":
					draw.rotate_object_local(Vector3.BACK, life * TAU)
					draw.position = slot.origin + Vector3(cos(life * TAU), 0.22 * sin(life * TAU), sin(life * TAU)) * 0.20

	if not manual_step:
		var fighters := [duel.first, duel.second]
		for i in range(fighters.size()):
			_ribbon_pending[i] = maxf(0.0, float(_ribbon_pending[i]) - delta)
			if _ribbon_pending[i] <= 0.0 and fighters[i].combat.phase != Combat.Phase.ACTIVE:
				_ribbons[i * 2 + _ribbon_cursor[i]].tail_only()
	for ribbon in _ribbons:
		ribbon.tick(delta, quality, simplified)
	_impact.advance(delta)
	_update_weapon_glow(delta)
	_update_afterimages(delta)
	_apply_camera()

func _apply_camera() -> void:
	var quality_gain := 0.32 if simplified else 1.0
	var shake := _trauma * _trauma * quality_gain
	var impulse := Vector3(
		sin(_time * 113.0) * pipeline.camera_shake.x * shake,
		cos(_time * 91.0) * pipeline.camera_shake.y * shake,
		_zoom * quality_gain)
	var cam := camera()
	if manual_step:
		cam.h_offset = impulse.x
		cam.v_offset = impulse.y
		cam.fov = _base_fov - impulse.z
	else:
		duel.local.view_impulse = impulse
		duel.local.view_push = pipeline.camera_push * shake
	var amount := maxf(_flash, maxf(_blur, maxf(shake, _chill)))
	_screen.visible = not simplified and amount * quality_gain > 0.010
	if _screen.visible:
		var size := cam.get_viewport().get_visible_rect().size
		var center := Vector2(0.5, 0.5)
		if not cam.is_position_behind(_impact_point) and size.x > 0.0 and size.y > 0.0:
			center = (cam.unproject_position(_impact_point) / size).clamp(Vector2.ZERO, Vector2.ONE)
		_screen_material.set_shader_parameter("center_uv", center)
		_screen_material.set_shader_parameter("flash", minf(settings.max_flash, _flash * quality_gain))
		_screen_material.set_shader_parameter("blur", minf(settings.max_blur, (_blur + _chill * 0.041) * quality_gain))
		_screen_material.set_shader_parameter("chroma", shake * 0.19)
		_screen_material.set_shader_parameter("vignette", clampf(shake * 0.19 + _chill * 0.09, 0.0, 0.26))
		_screen_material.set_shader_parameter("punch", shake * 0.53)
		_screen_material.set_shader_parameter("chill", _chill * quality_gain)

func camera() -> Camera3D:
	return view_camera if is_instance_valid(view_camera) else duel.local.camera

func debug_counts() -> Vector2i:
	var count := Vector2i(_impact.particle_count(), 0)
	for particles in _particles:
		if particles.emitting and particles.visible:
			count.x += particles.amount
	for light in _lights:
		if light.visible:
			count.y += 1
	return count

func preview_particle_speed(speed: float) -> void:
	_impact.playback_speed(speed)
	for particles in _particles:
		particles.speed_scale = speed

func pulse_particles(seconds: float) -> void:
	_impact.pulse(seconds)
	for particles in _particles:
		particles.request_particles_process(seconds)

func preview_events() -> Array:
	return _cues.keys()

func preview_cue(id: StringName) -> Cue:
	return _cues.get(id)

func preview_clear() -> void:
	for slot in _slots:
		slot.mesh.hide()
		slot.preset = null
	for ribbon in _ribbons:
		ribbon.clear()
	for particles in _particles:
		particles.emitting = false
		particles.hide()
	_impact.clear()
	_trauma = 0.0
	_zoom = 0.0
	_blur = 0.0
	_flash = 0.0
	_chill = 0.0
	_light_left = 0.0

func preview_pick_surface(color: Color) -> void:
	_impact.surface_color = color

func ribbon_sample_count() -> int:
	var total := 0
	for ribbon in _ribbons:
		total += ribbon.sample_count()
	return total

func preview_event(kind: StringName, actor := 0, power := 2) -> void:
	var fighter := duel.first if actor == 0 else duel.second
	_event(kind, fighter.global_position, fighter.combat.facing, power, actor, fighter.combat.tier)

func _update_weapon_glow(delta: float) -> void:
	var fighters := [duel.first, duel.second]
	var brightest := -1
	var brightest_energy := -1.0
	for i in range(fighters.size()):
		var fighter = fighters[i]
		var fight = fighter.combat
		var weapon = fighter.armament
		var glow = weapon.settings
		var charge_rank: int = fight.charge_level if fight.state == Combat.State.CHARGE else -1
		var striking: bool = fight.phase == Combat.Phase.ACTIVE
		var armored: bool = fight.armor_active()
		weapon.update_glow(fight.weapon, fight.tier, fight.enchant, fight.tier >= fight.rules.enchant_tier,
			charge_rank, striking, armored, _time + i, delta, simplified)
		fighter.model.set_armor_outline(armored, glow, simplified)
		if manual_step:
			fighter.model.update_surface(delta, charge_rank)

		var draw := _charge[i]
		draw.visible = charge_rank >= 0
		var inflow := _inflow[i]
		inflow.visible = draw.visible and not simplified and quality > 0
		if draw.visible:
			draw.global_position = weapon.tip_position()
			draw.rotation = Vector3(_time * 2.8, _time * 6.5, i * PI)
			draw.scale = Vector3.ONE * settings.charge_size[charge_rank] * (0.78 if simplified else 1.0)
			var material := draw.material_override as ShaderMaterial
			material.set_shader_parameter("inner_color", Color.WHITE)
			material.set_shader_parameter("outer_color", weapon.light_tint)
			material.set_shader_parameter("energy", glow.charge_energy[charge_rank])
			material.set_shader_parameter("visibility", 0.70)
			material.set_shader_parameter("clock", _time)
			if inflow.visible:
				var contraction := 1.0 - fposmod(_time * pipeline.charge_inflow_speed, 1.0)
				inflow.global_position = draw.global_position
				inflow.rotation = Vector3(_time * 4.0, _time * 7.1, -_time * 3.1)
				inflow.scale = Vector3.ONE * (0.06 + contraction * pipeline.charge_inflow_radius)
				var motes := inflow.material_override as ShaderMaterial
				motes.set_shader_parameter("inner_color", Color.WHITE)
				motes.set_shader_parameter("outer_color", weapon.light_tint)
				motes.set_shader_parameter("energy", glow.charge_energy[charge_rank])
				motes.set_shader_parameter("visibility", 0.36)
				motes.set_shader_parameter("clock", _time)
		if weapon.light_energy > brightest_energy:
			brightest = i
			brightest_energy = weapon.light_energy

	for index in range(_lights.size()):
		var light := _lights[index]
		var enabled := index < settings.light_budget[quality] and not simplified and brightest >= 0
		light.visible = enabled
		if enabled and index == 0 and _light_left > 0.0:
			light.global_position = _light_point
			light.light_color = _light_tint
			light.omni_range = pipeline.light_range
			light.light_energy = pipeline.light_energy * _light_left / pipeline.light_time
		elif enabled:
			var weapon = fighters[brightest].armament
			light.omni_range = settings.stage_light_range
			var fighter = fighters[brightest]
			var full: bool = fighter.combat.state == Combat.State.CHARGE and fighter.combat.charge_level >= 3
			light.global_position = fighter.global_position + Vector3.UP if full else weapon.tip_position().lerp(fighter.socket.global_position, 0.45)
			light.light_color = weapon.light_tint
			light.light_energy = minf(1.12, weapon.light_energy * 1.48) if full else weapon.light_energy
			brightest = 1 - brightest

func _update_afterimages(delta: float) -> void:
	var fighters := [duel.first, duel.second]
	for i in range(fighters.size()):
		var fighter = fighters[i]
		if fighter.combat.state != Combat.State.JUMP_ATTACK or fighter.combat.phase != Combat.Phase.STARTUP:
			_afterimage_left[i] = 0.0
			continue
		if fighter.global_position.y <= 0.18:
			continue
		_afterimage_left[i] -= delta
		if _afterimage_left[i] <= 0.0:
			_afterimage_left[i] = settings.afterimage_interval
			_event(&"jump_afterimage", fighter.global_position, fighter.combat.facing, 1, i, fighter.combat.tier)

func _make_mesh(shader: Shader) -> MeshInstance3D:
	var draw := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("grain", RibbonStyle.noise)
	draw.material_override = material
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw.hide()
	add_child(draw)
	return draw

func _make_dust() -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.emitting = false
	particles.one_shot = true
	particles.lifetime = settings.dust_lifetime
	particles.explosiveness = 1.0
	var physics := ParticleProcessMaterial.new()
	physics.direction = Vector3.UP
	physics.spread = settings.dust_spread
	physics.initial_velocity_min = settings.dust_speed.x
	physics.initial_velocity_max = settings.dust_speed.y
	physics.gravity = Vector3.DOWN * settings.dust_gravity
	particles.process_material = physics
	var piece := BoxMesh.new()
	piece.size = Vector3(0.06, 0.045, 0.055)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(0.38, 0.26, 0.16, 0.58)
	material.emission_enabled = true
	material.emission = Color("#a17746")
	material.emission_energy_multiplier = 1.2
	piece.material = material
	particles.draw_pass_1 = piece
	add_child(particles)
	return particles

func _dust(point: Vector3, direction := Vector3.ZERO, gain := 1.0) -> void:
	if simplified or settings.dust_budget[quality] == 0:
		return
	var particles := _particles[_particle_cursor]
	_particle_cursor = (_particle_cursor + 1) % _particles.size()
	particles.amount = maxi(1, roundi(settings.dust_budget[quality] * gain))
	var motion := particles.process_material as ParticleProcessMaterial
	motion.direction = (Vector3.UP + direction).normalized()
	particles.global_position = point + Vector3.UP * 0.06
	particles.show()
	particles.restart()
	particles.emitting = true

func _geometry(shape: int) -> Mesh:
	if shape == Preset.Shape.RING:
		var disc := QuadMesh.new()
		disc.orientation = PlaneMesh.FACE_Y
		disc.size = Vector2(2.0, 2.0)
		return disc
	if shape == Preset.Shape.SMOKE:
		var cloud := QuadMesh.new()
		cloud.size = Vector2(1.35, 1.43)
		return cloud
	if shape == Preset.Shape.AFTERIMAGE:
		return _ghost_geometry()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match shape:
		Preset.Shape.LINE:
			for side in [-1.0, 1.0]:
				_vertex(surface, Vector3.ZERO, 0.0, 0.9)
				_vertex(surface, Vector3(side * 0.51, 0, -0.26), 1.0, 0.0)
				_vertex(surface, Vector3(0, 0, -1.0), 0.0, 0.33)
		Preset.Shape.RIBBON, Preset.Shape.RING, Preset.Shape.SWIRL:
			var ribbon := shape == Preset.Shape.RIBBON
			var swirl := shape == Preset.Shape.SWIRL
			var arc := 3.7 if ribbon else TAU
			var repeats := 3 if swirl else 1
			for layer in range(repeats):
				for i in range(40):
					var a := float(i) / 40.0
					var b := float(i + 1) / 40.0
					var fade_a := maxf(0.0, sin(a * PI)) if ribbon else 1.0
					var fade_b := maxf(0.0, sin(b * PI)) if ribbon else 1.0
					var width := 0.34 if ribbon else 0.085
					var radius := 0.93 if not swirl else 0.65 + layer * 0.12
					var y := (layer - 1) * 0.35 if swirl else 0.0
					var oa := _polar(a * arc - arc * 0.5, radius, y)
					var ob := _polar(b * arc - arc * 0.5, radius, y)
					var ia := _polar(a * arc - arc * 0.5, radius - width * fade_a, y)
					var ib := _polar(b * arc - arc * 0.5, radius - width * fade_b, y)
					_vertex(surface, oa, 1.0, fade_a * 0.40)
					_vertex(surface, ia, 0.0, fade_a * 0.88)
					_vertex(surface, ob, 1.0, fade_b * 0.40)
					_vertex(surface, ob, 1.0, fade_b * 0.40)
					_vertex(surface, ia, 0.0, fade_a * 0.88)
					_vertex(surface, ib, 0.0, fade_b * 0.88)
		_:
			var count := 4 if shape == Preset.Shape.STAR else 14
			for i in range(count):
				var angle := TAU * i / float(count)
				var axis := Vector2.from_angle(angle)
				var tangent := Vector2(-axis.y, axis.x)
				var radius := 0.65 + 0.35 * sin(i * 2.4) if count > 4 else 1.0
				var ground := shape == Preset.Shape.CRACK
				var width := 0.12 if shape == Preset.Shape.STAR else 0.035
				var start := 0.12 if shape != Preset.Shape.SHARDS else 0.32
				_vertex(surface, _plane(axis * start + tangent * width, ground), 0.0, 0.92)
				_vertex(surface, _plane(axis * start - tangent * width, ground), 0.0, 0.92)
				_vertex(surface, _plane(axis * radius + tangent * 0.075, ground), 1.0, 0.34 if ground else 0.0)
	surface.generate_normals()
	return surface.commit()

func _ghost_geometry() -> ArrayMesh:
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frame := [
		[Vector3(0.50, 0.61, 0.31), Vector3(0, 0.14, 0)],
		[Vector3(0.34, 0.32, 0.32), Vector3(0, 0.64, 0)],
		[Vector3(0.17, 0.45, 0.25), Vector3(-0.34, 0.05, 0)],
		[Vector3(0.17, 0.45, 0.25), Vector3(0.34, 0.05, 0)],
		[Vector3(0.19, 0.62, 0.26), Vector3(-0.15, -0.48, 0)],
		[Vector3(0.19, 0.62, 0.26), Vector3(0.15, -0.48, 0)],
	]
	for piece in frame:
		var box := BoxMesh.new()
		box.size = piece[0]
		shape.append_from(box, 0, Transform3D(Basis.IDENTITY, piece[1]))
	return shape.commit()

func _polar(angle: float, radius: float, y: float) -> Vector3:
	return Vector3(sin(angle) * radius, y, -cos(angle) * radius)

func _plane(point: Vector2, ground: bool) -> Vector3:
	return Vector3(point.x, 0, point.y) if ground else Vector3(point.x, point.y, 0)

func _vertex(surface: SurfaceTool, point: Vector3, edge: float, alpha: float) -> void:
	surface.set_color(Color(edge, 0, 0, alpha))
	surface.set_uv(Vector2(point.x, point.y + point.z) * 0.5 + Vector2(0.5, 0.5))
	surface.add_vertex(point)

func _make_tone() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var samples := PackedByteArray()
	samples.resize(0.21 * wav.mix_rate * 2)
	for i in range(samples.size() / 2):
		var sample_time := i / float(wav.mix_rate)
		var envelope := minf(1.0, sample_time * 350.0) * exp(-sample_time * 25.0)
		var value := sin(sample_time * TAU * 770) + 0.22 * sin(sample_time * TAU * 1230)
		samples.encode_s16(i * 2, int(value * envelope * 12800.0))
	wav.data = samples
	return wav
