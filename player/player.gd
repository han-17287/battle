extends CharacterBody3D

const ActorAnimator = preload("res://characters/duelist_animator.gd")
const Motion = preload("res://characters/data/duelist_motion.tres")
const PlayerTuning = preload("res://player/player_tuning.gd")
const Combat = preload("res://combat/fighter_combat.gd")
const Command = Combat.Command
const State = Combat.State
const Phase = Combat.Phase
const ARENA_MASK := 1 << 0
const EDGE_LIMIT := 32
const SKILL_INPUTS := {
	&"skill_shoulder": Command.SHOULDER,
	&"skill_sweep": Command.SWEEP,
	&"skill_earth": Command.EARTH,
	&"skill_collapse": Command.COLLAPSE,
}

@export var tuning: PlayerTuning
@export var local_control := true
signal footstep(point: Vector3)

@export var banner_slot := 0
@export var costume := Color("#345d79")
@onready var model: Node3D = $Model
@onready var socket: Marker3D = $Model/WeaponSocket
@onready var armament: Node3D = $Model/WeaponSocket/IronSword
@onready var combat: Combat = $Combat
@onready var yaw: Node3D = $CameraYaw
@onready var pitch: Node3D = $CameraYaw/Pitch
@onready var spring_arm: SpringArm3D = $CameraYaw/Pitch/SpringArm3D
@onready var camera: Camera3D = $CameraYaw/Pitch/SpringArm3D/Camera3D

var simulated := true
var ui_open := false
var lock_target: Node3D
var last_local_edge := "-"
var view_impulse := Vector3.ZERO
var view_push := 0.0
var _visual_stop := 0.0
var _visual_slow := 1.0
var _held_pose: Transform3D
var _presentation_anchor := Vector3.ZERO
var _visual_attack_id := -1
var _visual_phase := -1
var _visual_progress := 0.0
var _visual_locked := false
var _actor_clock := 0.0
var _stride := 0.0
var _stride_beat := -1
var _intro_left := 0.0
var _victory_left := 0.0
var _death_clock := 0.0
var _weapon_dropped := false
var _drop_position := Vector3.ZERO
var _drop_velocity := Vector3.ZERO
var _drop_roll := 0.0
var _mouse_delta := Vector2.ZERO
var _free_pitch: float
var _edges: Array = []
var _attack_sources := {}
var _remote_edges: Array = []
var _remote_move := Vector2.ZERO
var _remote_yaw := 0.0
var _remote_lock := false
var _snapshot_position := Vector3.ZERO
var _snapshot_heading := 0.0
var _has_snapshot := false
var _planar_movement := Vector3.ZERO

func _ready() -> void:
	_free_pitch = deg_to_rad(tuning.initial_pitch_degrees)
	yaw.position.y = tuning.camera_height
	pitch.rotation.x = _free_pitch
	camera.fov = tuning.field_of_view
	spring_arm.spring_length = tuning.arm_length
	spring_arm.margin = tuning.wall_margin
	model.set_cloth(costume)
	model.mount_weapon(socket)
	if local_control:
		activate_camera()

func activate_camera() -> void:
	camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and local_control and is_node_ready():
		_release_mouse()

func _release_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mouse_delta = Vector2.ZERO
	_attack_sources.clear()
	_edges.clear()
	_queue_edge(Command.CANCEL)

func _input(event: InputEvent) -> void:
	if not local_control or ui_open:
		return
	if event.is_action_pressed(&"release_mouse"):
		_release_mouse()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_delta += event.relative
	if event.is_action(&"attack") and not event.is_echo():
		_capture_attack(event)
	elif event.is_action_pressed(&"dodge"):
		_queue_edge(Command.DODGE)
	elif event.is_action_pressed(&"guard"):
		_queue_edge(Command.GUARD_DOWN)
	elif event.is_action_released(&"guard"):
		_queue_edge(Command.GUARD_UP)
	elif event.is_action_pressed(&"parry"):
		_queue_edge(Command.PARRY)
	elif event.is_action_released(&"parry"):
		_queue_edge(Command.PARRY_UP)
	elif event.is_action_pressed(&"jump_attack"):
		_queue_edge(Command.JUMP)
	else:
		for action in SKILL_INPUTS:
			if event.is_action_pressed(action):
				_queue_edge(SKILL_INPUTS[action])
				break

func _capture_attack(event: InputEvent) -> void:
	var code := 0
	if event is InputEventKey:
		code = event.physical_keycode
	elif event is InputEventJoypadButton:
		code = event.button_index
	var source := "%s/%s/%s" % [event.get_class(), event.device, code]
	var was_held := not _attack_sources.is_empty()
	if event.is_pressed():
		_attack_sources[source] = true
	else:
		_attack_sources.erase(source)
	var held := not _attack_sources.is_empty()
	if held != was_held:
		_queue_edge(Command.ATTACK_DOWN if held else Command.ATTACK_UP)

func _queue_edge(command: int) -> void:
	last_local_edge = Combat.Command.keys()[command]
	# Keep the move and free-look direction observed at this very edge.
	var edge_yaw := yaw.rotation.y
	if not is_instance_valid(lock_target):
		edge_yaw -= _mouse_delta.x * tuning.mouse_sensitivity
	if _edges.size() >= EDGE_LIMIT:
		_edges.clear()
		_edges.append([Command.CANCEL, Vector2.ZERO, edge_yaw, false])
		return
	_edges.append([command, _read_move(), edge_yaw, is_instance_valid(lock_target)])

func drain_edges() -> Array:
	var pending := _edges
	_edges = []
	return pending

func input_levels() -> Array:
	return [_read_move(), yaw.rotation.y, is_instance_valid(lock_target)]

func receive_levels(move: Vector2, heading: float, lock_requested: bool, commands: Array) -> void:
	_remote_move = move
	_remote_yaw = heading
	_remote_lock = lock_requested
	for edge in commands:
		if _remote_edges.size() >= EDGE_LIMIT:
			_remote_edges = [[Command.CANCEL, Vector2.ZERO, heading, false]]
			break
		_remote_edges.append(edge)

func _read_move() -> Vector2:
	if ui_open:
		return Vector2.ZERO
	return Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")

func _physics_process(delta: float) -> void:
	if local_control and not ui_open:
		_update_view(delta)
	if not simulated:
		return
	var levels := input_levels() if local_control else [_remote_move, _remote_yaw, _remote_lock]
	_visual_locked = levels[2]
	var move: Vector2 = levels[0]
	var movement := _world_move(move, levels[1], levels[2])
	var pending := drain_edges() if local_control else _remote_edges.duplicate()
	_remote_edges.clear()
	var commands: Array = []
	for edge in pending:
		var enemy := _target_heading(edge[3])
		var free_forward := Basis(Vector3.UP, edge[2]) * Vector3.FORWARD
		var input_move := _world_move(edge[1], edge[2], edge[3])
		var aim := enemy
		if edge[0] == Command.DODGE or aim.is_zero_approx():
			aim = input_move.normalized()
		if aim.is_zero_approx():
			aim = free_forward
		commands.append([edge[0], edge[1], aim])
	combat.tick(commands, movement, is_on_floor())

	var speed := tuning.strafe_speed if levels[2] else tuning.move_speed
	var scale: float = 1.0 if combat.state == State.CHARGE else combat.weapon.movement_scale
	var desired := movement * speed * combat.movement_scale * scale
	var planar := _planar_movement
	if combat.dash_velocity.is_zero_approx():
		planar = planar.move_toward(desired, tuning.acceleration * delta)
	else:
		planar = combat.dash_velocity
	_planar_movement = planar
	velocity.x = planar.x + combat.knockback.x
	velocity.z = planar.z + combat.knockback.z
	if combat.launch_speed > 0.0:
		velocity.y = combat.launch_speed
	elif not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
	combat.after_move(is_on_floor())
	if combat.state == State.IDLE or combat.state == State.MOVE:
		var heading := _target_heading(levels[2])
		if heading.is_zero_approx():
			heading = movement
		if not heading.is_zero_approx():
			combat.facing = heading.normalized()

func _process(delta: float) -> void:
	if not simulated and _has_snapshot:
		global_position = global_position.lerp(_snapshot_position, 1.0 - exp(-21.0 * delta))
	model.set_cosmetics(combat.weapon.id, banner_slot, 0, combat.tier, combat.enchant)
	model.update_surface(delta, combat.charge_level if combat.state == State.CHARGE else -1)
	advance_presentation(delta)

func visual_hitstop(seconds: float, slow: float) -> void:
	if _visual_stop <= 0.0:
		_held_pose = model.global_transform
	_visual_stop = maxf(_visual_stop, seconds)
	_visual_slow = slow

func advance_presentation(delta: float) -> void:
	var rate := visual_rate(delta)
	if rate < 1.0:
		_presentation_anchor = _presentation_anchor.lerp(_held_pose.origin - global_position, 1.0 - exp(-80.0 * delta))
	else:
		_presentation_anchor = _presentation_anchor.lerp(Vector3.ZERO, 1.0 - exp(-45.0 * delta))
	model.position = _presentation_anchor
	model.rotation.y = lerp_angle(model.rotation.y, _heading(combat.facing),
		1.0 - exp(-tuning.turn_response * delta * rate)) if simulated else lerp_angle(model.rotation.y,
		_snapshot_heading, 1.0 - exp(-tuning.turn_response * delta * rate))
	var progress := combat.visual_phase_fraction()
	if combat.attack_id != _visual_attack_id or combat.phase != _visual_phase:
		_visual_attack_id = combat.attack_id
		_visual_phase = combat.phase
		if rate >= 1.0:
			_visual_progress = progress
	_visual_progress = lerpf(_visual_progress, progress, 1.0 - exp(-Motion.pose_blend * delta * rate))
	_drive_actor(delta * rate)
	if rate >= 1.0 or combat.phase == Combat.Phase.ACTIVE:
		_update_pose(_visual_progress)
	if combat.state == State.DEAD:
		_advance_drop(delta * Motion.death_visual_rate)
	elif _weapon_dropped:
		_reset_drop()

func visual_rate(delta: float) -> float:
	var rate := _visual_slow if _visual_stop > 0.0 else 1.0
	_visual_stop = maxf(0.0, _visual_stop - delta)
	return rate

func _drive_actor(delta: float) -> void:
	_actor_clock += delta
	_intro_left = maxf(_intro_left - delta, 0.0)
	_victory_left = maxf(_victory_left - delta, 0.0)
	var state := combat.state
	if state not in [State.IDLE, State.MOVE]:
		_intro_left = 0.0
	var clip: StringName
	var t: float
	var stride_gain := 0.0
	match state:
		State.IDLE:
			if _victory_left > 0.0:
				clip = &"Victory"
				t = 1.0 - _victory_left / Motion.result_length
			elif _intro_left > 0.0:
				clip = &"Draw"
				t = 1.0 - _intro_left / Motion.intro_length
			else:
				clip = &"Idle"
				t = fposmod(_actor_clock / Motion.draw_lengths[&"Idle"], 1.0)
				_stride = 0.0
				_stride_beat = -1
		State.MOVE:
			clip = &"Strafe" if _visual_locked else &"Move"
			_stride += delta * Motion.stride_hz * combat.weapon.movement_scale
			t = fposmod(_stride, 1.0)
			stride_gain = 0.76
			var beat := floori(_stride * 2.0)
			if beat > _stride_beat:
				_stride_beat = beat
				footstep.emit(global_position)
		State.CHARGE:
			clip = &"Charge"
			t = fposmod(_actor_clock / Motion.draw_lengths[&"Charge"], 1.0)
		State.DODGE:
			clip = &"Dodge"
			t = clampf(combat.elapsed / combat.rules.dodge_duration, 0.0, 1.0)
			stride_gain = 1.0
		State.GUARD:
			clip = &"Guard"
			t = fposmod(_actor_clock / Motion.draw_lengths[&"Guard"], 1.0)
		State.PARRY:
			clip = &"Parry"
			t = clampf(combat.elapsed / (combat.rules.parry_window + combat.rules.parry_recovery), 0.0, 1.0)
		State.STUN:
			clip = &"Stun"
			t = clampf(combat.elapsed / combat.rules.stun_duration, 0.0, 1.0)
		State.HITSTUN:
			clip = &"Hitstun"
			t = clampf(combat.elapsed / combat.rules.hitstun_duration, 0.0, 1.0)
		State.GUARD_BREAK:
			clip = &"GuardBreak"
			t = clampf(combat.elapsed / combat.rules.guard_break_duration, 0.0, 1.0)
		State.DEAD:
			clip = &"Dead"
			_death_clock += delta * Motion.death_visual_rate
			t = minf(_death_clock / Motion.draw_lengths[&"Dead"], 1.0)
		_:
			clip = ActorAnimator.cue_clip(combat.presentation_cue())
			if state == State.LIGHT_ATTACK and combat.combo == 1 and combat.weapon.id != &"spear":
				clip = &"Light2"
			t = presentation_clip_position(combat.phase, _visual_progress)
			stride_gain = 0.60 if state == State.RUSH_ATTACK else 0.28
	model.pose_animation(clip, t, delta, stride_gain, _actor_clock)

func presentation_clip_position(phase: int, progress: float) -> float:
	if phase == Phase.STARTUP:
		return lerpf(0.0, Motion.startup_end, progress)
	if phase == Phase.ACTIVE:
		return lerpf(Motion.startup_end, Motion.active_end, progress)
	if phase == Phase.RECOVERY:
		return lerpf(Motion.active_end, 1.0, progress)
	return Motion.startup_end

func preview_weapon_pose(clip: StringName, t: float) -> void:
	var progress := clampf(inverse_lerp(Motion.startup_end, Motion.active_end, t), 0.0, 1.0)
	if clip in ActorAnimator.VERTICAL:
		socket.rotation = Vector3(lerpf(-0.8, 1.78, progress), 0.0, -0.26)
	elif clip in ActorAnimator.POINTS:
		socket.rotation = Vector3(lerpf(-0.36, -1.62, progress), 0.0, -0.14)
	elif clip in ActorAnimator.STRIKES:
		socket.rotation = Vector3(0.33, 0.18 + progress * 2.52, -0.86)
	elif clip == &"Charge":
		socket.rotation = Vector3(0.26, -0.61, -0.78)
	elif clip == &"Draw":
		socket.rotation = Vector3(0.23, 0.75 * sin(PI * t), -1.48)
	else:
		socket.rotation_degrees = combat.weapon.rest_rotation_degrees
	if clip == &"Dead" and t > 0.31:
		armament.global_position = global_position + Vector3(0.55, 0.065, -0.19)
		armament.global_rotation = Vector3(1.28, 0.62, 0.0)
	else:
		armament.position = Vector3.ZERO
		armament.rotation = Vector3.ZERO

func begin_round_presentation() -> void:
	_intro_left = Motion.intro_length
	_victory_left = 0.0

func show_victory() -> void:
	_victory_left = Motion.result_length

func _advance_drop(delta: float) -> void:
	if not _weapon_dropped:
		_weapon_dropped = true
		model.rig.force_update_all_bone_transforms()
		_drop_position = armament.global_position
		_drop_velocity = model.global_basis * Motion.drop_velocity
		_drop_roll = 0.35
	_drop_velocity.y -= 9.81 * delta
	_drop_position += _drop_velocity * delta
	var floor: float = model.settings.ground_y + 0.072
	if _drop_position.y <= floor:
		_drop_position.y = floor
		_drop_velocity.y = absf(_drop_velocity.y) * Motion.drop_bounce
		_drop_velocity.x *= 0.47
		_drop_velocity.z *= 0.47
	_drop_roll = move_toward(_drop_roll, 1.54, delta * 6.2)
	armament.global_position = _drop_position
	armament.global_rotation = Vector3(1.47, _heading(combat.facing), _drop_roll)

func _reset_drop() -> void:
	_weapon_dropped = false
	_death_clock = 0.0
	armament.position = Vector3.ZERO
	armament.rotation = Vector3.ZERO

func _update_pose(shown_progress: float) -> void:
	var pose: Vector3 = combat.weapon.rest_rotation_degrees * (PI / 180.0)
	model.rotation.x = 0.0
	var state := combat.state
	var phase := combat.phase
	var progress := shown_progress
	if state == State.CHARGE:
		pose = Vector3(0.3, -0.60, -0.80)
	elif state == State.JUMP_ATTACK and phase == Phase.STARTUP:
		pose = Vector3(-0.35, 0.0, -0.16)
	elif phase == Phase.STARTUP:
		pose = Vector3(0.25, -1.22, -0.82)
	elif phase == Phase.ACTIVE:
		var vertical := state == State.JUMP_ATTACK or combat.back_variant or combat.action_event() == &"earth"
		var sweep := TAU if state == State.CHARGE_ATTACK and combat.tier >= combat.rules.directional_charge_tier and not vertical else 2.65
		if combat.action_event() == &"sweep":
			model.rotation.y = _heading(combat.facing) + TAU * progress
		pose = Vector3(lerpf(-0.8, 2.28, progress), 0.0, -0.32) if vertical else Vector3(
			0.49, 0.26 + sweep * progress, -0.87)
		if not vertical and (combat.weapon.id == &"spear" or state == State.RUSH_ATTACK):
			pose = Vector3(lerpf(-0.4, -1.67, sin(progress * PI * 0.5)), 0.0, -0.09)
	elif state == State.GUARD or state == State.PARRY:
		pose = Vector3(0.55, -0.65, -0.90)
	if combat.action_event() == &"shoulder" and phase != Phase.RECOVERY:
		model.rotation.x = -0.24
		pose = Vector3(0.55, -0.4, -0.9)
	socket.rotation = pose

func _update_view(delta: float) -> void:
	_update_lock()
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	var look := _mouse_delta * tuning.mouse_sensitivity + stick * tuning.stick_speed * delta
	_mouse_delta = Vector2.ZERO
	var heading := _target_heading(is_instance_valid(lock_target))
	var target_pitch := _free_pitch
	var weight := 1.0 - exp(-tuning.turn_response * delta)
	if heading.is_zero_approx():
		yaw.rotation.y = wrapf(yaw.rotation.y - look.x, -PI, PI)
		_free_pitch = clampf(_free_pitch - look.y,
			deg_to_rad(tuning.min_pitch_degrees), deg_to_rad(tuning.max_pitch_degrees))
		target_pitch = _free_pitch
	else:
		yaw.rotation.y = lerp_angle(yaw.rotation.y, _heading(heading), weight)
		var distance_weight := clampf(global_position.distance_to(lock_target.global_position) / tuning.far_pitch_distance, 0.0, 1.0)
		target_pitch = deg_to_rad(lerpf(tuning.close_pitch_degrees, tuning.far_pitch_degrees, distance_weight))
	pitch.rotation.x = lerpf(pitch.rotation.x, target_pitch, weight)
	var intro := _intro_left / Motion.intro_length
	camera.h_offset = view_impulse.x + intro * intro * 0.52
	camera.v_offset = view_impulse.y + intro * 0.10
	camera.fov = tuning.field_of_view - view_impulse.z + Motion.intro_fov * intro
	spring_arm.spring_length = tuning.arm_length + view_push

func _target_heading(lock_requested: bool) -> Vector3:
	var target := lock_target if local_control else combat.opponent
	if not lock_requested or not is_instance_valid(target):
		return Vector3.ZERO
	var offset := target.global_position - global_position
	offset.y = 0.0
	return offset.normalized() if offset.length() <= tuning.release_range else Vector3.ZERO

func _world_move(move: Vector2, free_yaw: float, lock_requested: bool) -> Vector3:
	var direction := _target_heading(lock_requested)
	var angle := free_yaw if direction.is_zero_approx() else _heading(direction)
	return Basis(Vector3.UP, angle) * Vector3(move.x, 0, move.y)

func _update_lock() -> void:
	if Input.is_action_just_pressed(&"toggle_lock"):
		lock_target = null if is_instance_valid(lock_target) else _find_target()
	elif is_instance_valid(lock_target) and (global_position.distance_to(lock_target.global_position) > tuning.release_range
			or lock_target.combat.state == State.DEAD):
		lock_target = null

func _heading(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)

func _find_target() -> Node3D:
	var closest: Node3D
	var best_distance := tuning.acquire_range
	for candidate in get_tree().get_nodes_in_group(&"lock_targets"):
		var target := candidate as Node3D
		if target == null or target == self or target.combat.state == State.DEAD:
			continue
		var distance := global_position.distance_to(target.global_position)
		var aim := target.global_position + Vector3.UP * tuning.aim_height
		if distance > best_distance or not camera.is_position_in_frustum(aim):
			continue
		var query := PhysicsRayQueryParameters3D.create(camera.global_position, aim, ARENA_MASK)
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			continue
		best_distance = distance
		closest = target
	return closest

func snapshot() -> Array:
	# Presentation fields follow the authoritative movement and combat snapshot.
	return [global_position, _heading(combat.facing), combat.snapshot(), banner_slot, _visual_locked]

func observe(data: Array) -> void:
	_snapshot_position = data[0]
	_snapshot_heading = data[1]
	combat.observe(data[2])
	banner_slot = data[3]
	_visual_locked = data[4]
	if not _has_snapshot:
		global_position = _snapshot_position
		_has_snapshot = true

func reset_at(point: Vector3, heading: Vector3) -> void:
	global_position = point
	_visual_stop = 0.0
	_presentation_anchor = Vector3.ZERO
	model.position = Vector3.ZERO
	_reset_drop()
	_visual_locked = false
	velocity = Vector3.ZERO
	_planar_movement = Vector3.ZERO
	_remote_move = Vector2.ZERO
	_remote_edges.clear()
	_edges.clear()
	_attack_sources.clear()
	lock_target = null
	combat.reset_fighter(heading)
