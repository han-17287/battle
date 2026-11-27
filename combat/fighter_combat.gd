extends Node3D

const Rules = preload("res://combat/fight_rules.gd")
const Attack = preload("res://combat/attack_data.gd")
const Damage = preload("res://combat/damage.gd")
const Weapon = preload("res://weapons/weapon_data.gd")
const WEAPONS := {
	&"sword": preload("res://weapons/data/sword.tres"),
	&"greatsword": preload("res://weapons/data/greatsword.tres"),
	&"spear": preload("res://weapons/data/spear.tres"),
}
enum State {IDLE, MOVE, CHARGE, LIGHT_ATTACK, CHARGE_ATTACK, JUMP_ATTACK, DODGE,
	RUSH_ATTACK, GUARD, PARRY, STUN, HITSTUN, GUARD_BREAK, DEAD, WEAPON_SKILL}
enum Phase {NONE, STARTUP, ACTIVE, RECOVERY}
enum Command {ATTACK_DOWN, ATTACK_UP, DODGE, GUARD_DOWN, GUARD_UP, PARRY, PARRY_UP, JUMP, CANCEL, SHOULDER, SWEEP, EARTH, COLLAPSE}

signal effect(kind: StringName, position: Vector3, heading: Vector3, power: int)
@export var rules: Rules = preload("res://combat/default_rules.tres")
@onready var body := get_parent() as CharacterBody3D

var opponent: Node3D
var weapon: Weapon = WEAPONS[&"sword"]
var skill_cooldowns := PackedFloat32Array()
var knockback := Vector3.ZERO
var _replica := false
var _replicated_armor := false
var _replicated_action: StringName
var _replicated_cue: StringName = &"trail"
var _replicated_phase_fraction := 0.0
var _wave_origin := Vector3.ZERO
var _wave_distance := 0.0
var _block_recovery := 0.0
var tier := 0
var enchant: StringName = &"none"
var state := State.IDLE
var phase := Phase.NONE
var hp: float
var stamina: float
var shield: float
var facing := Vector3.FORWARD
var hold := 0.0
var release_hold := 0.0
var charge_level := 0
var used_level := 0
var elapsed := 0.0
var phase_time := 0.0
var combo := 0
var back_variant := false
var last_input := "-"
var trace := false
var movement_scale := 1.0
var dash_velocity := Vector3.ZERO
var launch_speed := 0.0
var attack_id := 0
var parry_cooldown := 0.0
var parry_cooldown_total := 0.0
var flurry_left := 0.0
var _flurry_rush := false

var _attack: Attack
var _area: Area3D
var _box := BoxShape3D.new()
var _circle := CylinderShape3D.new()
var _collider: CollisionShape3D
var _touched: Dictionary = {}
var _guard_held := false
var _parry_held := false
var _next_combo := false
var _jump_launched := false
var _airborne := false
var _jump_swung := false
var _land_after_hit := false
var _rush_left := 0.0
var _pending_rush := false
var _parry_success := false
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	hp = rules.max_hp
	stamina = rules.max_stamina
	shield = rules.max_shield
	_rng.randomize()
	_area = Area3D.new()
	_area.name = "ActiveHitbox"
	_area.collision_layer = 0
	_area.collision_mask = 2
	_area.monitoring = false
	_area.monitorable = false
	_collider = CollisionShape3D.new()
	_collider.shape = _box
	_area.add_child(_collider)
	add_child(_area)

func tick(commands: Array, intent: Vector3, grounded: bool) -> void:
	var dt := 1.0 / Engine.physics_ticks_per_second
	for i in range(skill_cooldowns.size()):
		skill_cooldowns[i] = maxf(0.0, skill_cooldowns[i] - dt)
	knockback = knockback.move_toward(Vector3.ZERO, rules.knockback_deceleration * dt)
	launch_speed = 0.0
	dash_velocity = Vector3.ZERO
	_rush_left = maxf(_rush_left - dt, 0.0)
	flurry_left = maxf(flurry_left - dt, 0.0)
	parry_cooldown = maxf(parry_cooldown - dt, 0.0)
	elapsed += dt
	phase_time += dt
	for edge in commands:
		_apply(edge[0], edge[1], edge[2], grounded)
	if state == State.CHARGE:
		hold = minf(hold + dt, rules.charge_thresholds[-1])
		var next_level := _level_for(hold)
		if next_level != charge_level:
			charge_level = next_level
			_emit(&"charge_step", charge_level)
			if not weapon.charge_event.is_empty():
				_emit(&"heavy_charge_step", charge_level)
			_print("threshold")
	elif _attack != null:
		_advance_attack()
	elif state == State.DODGE and elapsed >= rules.dodge_duration:
		_rush_left = maxf(rules.rush_window, flurry_left)
		var rush := _pending_rush and stamina >= rush_profile().stamina_cost
		_enter(State.IDLE)
		if rush:
			_rush_left = 0.0
			_start(State.RUSH_ATTACK, rush_profile(), _toward(facing))
	elif state == State.PARRY and elapsed >= rules.parry_window + rules.parry_recovery:
		_enter(State.GUARD if _guard_held and can_guard() else State.IDLE)
	elif (state == State.STUN and elapsed >= rules.stun_duration
			or state == State.HITSTUN and elapsed >= rules.hitstun_duration
			or state == State.GUARD_BREAK and elapsed >= rules.guard_break_duration):
		_enter(State.GUARD if _guard_held and can_guard() else State.IDLE)
	elif _neutral():
		if _guard_held and grounded and can_guard():
			_enter(State.GUARD)
		else:
			state = State.IDLE if intent.is_zero_approx() else State.MOVE
			stamina = minf(stamina + rules.stamina_regen * dt, rules.max_stamina)

	movement_scale = 0.0
	if _neutral():
		movement_scale = 1.0
	elif state == State.CHARGE:
		movement_scale = rules.charge_move_scale
	elif state == State.GUARD:
		movement_scale = rules.guard_move_scale
	elif state == State.DODGE:
		dash_velocity = facing * rules.dodge_speed
	elif _attack != null and (phase == Phase.ACTIVE or state == State.JUMP_ATTACK and _jump_launched and phase == Phase.STARTUP):
		var lunge := _attack.lunge * (rules.flurry_rush_speed_scale if _flurry_rush else 1.0)
		if state == State.JUMP_ATTACK and is_instance_valid(opponent):
			var separation := opponent.global_position - body.global_position
			separation.y = 0.0
			var along := facing.dot(separation)
			var side := separation - facing * along
			if along >= 0.0 and side.length() <= _attack.width * 0.5:
				lunge = minf(lunge, maxf(0.0, along - rules.jump_stop_distance) / dt)
		dash_velocity = facing * lunge

func after_move(grounded: bool) -> void:
	if state == State.JUMP_ATTACK and _jump_launched and phase != Phase.RECOVERY:
		if not grounded:
			_airborne = true
			if not _attack.landing_only and body.velocity.y <= -rules.jump_speed * 0.65 and not _jump_swung:
				_jump_swung = true
				_set_phase(Phase.ACTIVE)
		elif _airborne:
			_set_phase(Phase.ACTIVE)
			_land_after_hit = true
			_emit(_attack.event if _attack.landing_only else &"landing", 3)

func resolve_hits() -> void:
	if phase != Phase.ACTIVE or _attack == null:
		return
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _collider.shape
	query.transform = _area.global_transform
	query.collision_mask = 2
	query.exclude = [body.get_rid()]
	for result in space.intersect_shape(query):
		var victim := result.collider as Node3D
		if victim == null or _touched.has(victim.get_instance_id()) or not victim.has_node("Combat"):
			continue
		var start := _wave_origin if _attack.geometry == Attack.Geometry.WAVE else body.global_position + Vector3.UP
		var line := PhysicsRayQueryParameters3D.create(start, victim.global_position + Vector3.UP, 1)
		if not space.intersect_ray(line).is_empty():
			continue
		_touched[victim.get_instance_id()] = true
		victim.get_node("Combat").receive(self)
		if phase != Phase.ACTIVE:
			break
	if _land_after_hit:
		_land_after_hit = false
		_set_phase(Phase.RECOVERY)

func receive(attacker: Node3D) -> void:
	if state == State.DEAD:
		return
	var source: Attack = attacker._attack
	if source == null:
		return
	if state == State.DODGE and elapsed <= rules.dodge_invulnerable:
		flurry_left = rules.flurry_window
		_emit(&"evade", 1)
		return
	if source.parryable and state == State.PARRY and elapsed <= rules.parry_window and not _parry_success:
		_parry_success = true
		parry_cooldown_total = rules.parry_success_cooldown
		parry_cooldown = maxf(0.0, parry_cooldown_total - elapsed)
		_emit(&"parry", 3)
		attacker.hp = maxf(0.0, attacker.hp - weapon.parry_counter_damage)
		attacker._enter(State.DEAD if attacker.hp <= 0.0 else State.STUN)
		attacker._emit(&"stun", 2)
		_enter(State.GUARD if _guard_held and can_guard() else State.IDLE)
		return
	var to_attacker: Vector3 = attacker.body.global_position - body.global_position
	to_attacker.y = 0.0
	var forward := to_attacker.normalized()
	var block := state == State.GUARD and facing.dot(forward) >= rules.guard_front_dot
	stamina = maxf(0.0, stamina - source.stamina_damage)
	if block:
		_block_attack(attacker, source, forward)
		return

	var result := Damage.resolve(rules, source.damage, attacker.attack_scale(),
		attacker.state == State.JUMP_ATTACK, attacker.tier, attacker.enchant,
		attacker.hp, hp, _rng.randf())
	hp -= result.x
	attacker.hp = minf(rules.max_hp, attacker.hp + result.y)
	var armored: bool = armor_active() and source.light_impact and not attacker.pierces_armor()
	if hp <= 0.0:
		_enter(State.DEAD)
	elif not armored:
		_enter(State.HITSTUN)
		knockback = -forward * source.knockback_speed
	var cue: StringName = attacker.presentation_cue()
	attacker.effect.emit(StringName("impact/" + str(cue)), body.global_position, -forward, attacker.presentation_power())
	if result.z > 1.0:
		_emit(&"critical", 3 if result.z >= rules.jackpot_multiplier else 2)

func _block_attack(attacker: Node3D, source: Attack, forward: Vector3) -> void:
	_emit(&"guard", 1)
	if source.shove_through_guard:
		knockback = -forward * source.knockback_speed
		attacker.effect.emit(source.event, body.global_position, -forward, 1)
		return
	var raw := Damage.weapon_damage(rules, source.damage, attacker.attack_scale(),
		attacker.state == State.JUMP_ATTACK, attacker.tier)
	stamina = maxf(0.0, stamina - raw * rules.guard_stamina_scale)
	if weapon.has_shield:
		shield = maxf(0.0, shield - raw * rules.shield_damage_scale)
	if (source.force_guard_break or (source.guard_break_with_shield and weapon.has_shield)
			or stamina <= 0.0 or (weapon.has_shield and shield <= 0.0)):
		_enter(State.GUARD_BREAK)
		_emit(&"guard_break", 3)
	if attacker.state == State.RUSH_ATTACK:
		attacker._block_recovery = maxf(source.block_recovery, rules.rush_block_recovery)
		attacker._set_phase(Phase.RECOVERY)
	elif source.block_recovery > 0.0:
		attacker._block_recovery = source.block_recovery
		attacker._set_phase(Phase.RECOVERY)

func pierces_armor() -> bool:
	return (_attack.breaks_armor or _attack.force_guard_break
		or _attack.guard_break_with_shield
		or (_attack.armor_break_charge_level > 0 and used_level >= _attack.armor_break_charge_level)
		or (_flurry_rush and rules.flurry_breaks_armor))

func armor_active() -> bool:
	if _replica:
		return _replicated_armor
	if state == State.CHARGE:
		return _within_window(weapon.charge_armor, hold)
	return _attack != null and phase == Phase.STARTUP and not _jump_launched and _within_window(_attack.startup_armor, phase_time)

func _within_window(windows: PackedVector2Array, time: float) -> bool:
	for window in windows:
		if time >= window.x and time < window.y:
			return true
	return false

func equip(id: StringName) -> bool:
	if not WEAPONS.has(id):
		return false
	weapon = WEAPONS[id]
	skill_cooldowns = PackedFloat32Array()
	skill_cooldowns.resize(weapon.skills.size())
	shield = rules.max_shield if weapon.has_shield else 0.0
	return true

func can_guard() -> bool:
	return weapon.guard_unlock >= 0 and tier >= weapon.guard_unlock and stamina > 0.0 and (not weapon.has_shield or shield > 0.0)

func _light_profiles() -> Array[Attack]:
	return rules.light_attacks if weapon.light_attacks.is_empty() else weapon.light_attacks

func rush_profile() -> Attack:
	return rules.rush if weapon.rush == null else weapon.rush

func action_event() -> StringName:
	if _replica:
		return _replicated_action
	return _attack.event if _attack != null else &""

func _start_skill(index: int, aim: Vector3, grounded: bool) -> void:
	if not grounded or not _neutral() or index >= weapon.skills.size():
		return
	var skill := weapon.skills[index]
	if tier < skill.unlock_tier or skill_cooldowns[index] > 0.00001 or stamina < skill.stamina_cost:
		return
	_start(State.JUMP_ATTACK if skill.landing_only else State.WEAPON_SKILL, skill, aim)
	skill_cooldowns[index] = skill.cooldown

func attack_scale() -> float:
	return rules.charge_damage_scale[used_level - 1] if used_level > 0 else 1.0

func _apply(command: int, move: Vector2, aim: Vector3, grounded: bool) -> void:
	last_input = Command.keys()[command]
	_print("input")
	match command:
		Command.CANCEL:
			_guard_held = false
			_parry_held = false
			if state == State.CHARGE or state == State.GUARD:
				_enter(State.IDLE)
		Command.ATTACK_DOWN:
			if state == State.DODGE:
				_pending_rush = true
			elif _neutral() and grounded:
				if _rush_left > 0.0 and stamina >= rush_profile().stamina_cost:
					_rush_left = 0.0
					_start(State.RUSH_ATTACK, rush_profile(), _toward(aim))
				else:
					_enter(State.CHARGE)
					facing = aim
			elif state == State.LIGHT_ATTACK and phase >= Phase.ACTIVE:
				_next_combo = true
		Command.ATTACK_UP:
			if state == State.CHARGE:
				var held := hold
				var level := _level_for(held)
				var back := tier >= rules.directional_charge_tier and move.y >= rules.back_input_threshold
				if level == 0:
					combo = 0
					_start(State.LIGHT_ATTACK, _light_profiles()[combo], aim)
				else:
					var custom := weapon.charge_back if back else weapon.charge_forward
					var standard := rules.charge_back if back else rules.charge_forward
					_start(State.CHARGE_ATTACK, standard if custom == null else custom, aim, level, back)
				release_hold = held
				_print("release")
		Command.DODGE:
			if (state == State.CHARGE or _neutral() or state == State.GUARD or state == State.PARRY) and grounded and stamina >= rules.dodge_cost:
				_enter(State.DODGE)
				facing = aim
				stamina -= rules.dodge_cost
				_emit(&"dodge", 1)
		Command.GUARD_DOWN:
			_guard_held = true
			if (_neutral() or state == State.CHARGE or state == State.PARRY) and grounded and can_guard():
				_enter(State.GUARD)
				facing = aim
		Command.GUARD_UP:
			_guard_held = false
			if state == State.GUARD:
				_enter(State.IDLE)
		Command.PARRY:
			if _parry_held:
				return
			_parry_held = true
			if parry_cooldown > 0.00001:
				_emit(&"parry_denied", 0)
			elif (_neutral() or state == State.CHARGE or state == State.GUARD) and grounded and weapon.parry_unlock >= 0 and tier >= weapon.parry_unlock:
				_enter(State.PARRY)
				facing = aim
				parry_cooldown_total = rules.parry_miss_cooldown
				parry_cooldown = parry_cooldown_total
				_emit(&"pre/parry", 1)
		Command.PARRY_UP:
			_parry_held = false
		Command.JUMP:
			var profile := rules.jump if weapon.jump == null else weapon.jump
			if (_neutral() or state == State.CHARGE) and grounded and stamina >= profile.stamina_cost:
				_start(State.JUMP_ATTACK, profile, aim)
		Command.SHOULDER, Command.SWEEP, Command.EARTH, Command.COLLAPSE:
			_start_skill(command - Command.SHOULDER, aim, grounded)

func _advance_attack() -> void:
	if state == State.JUMP_ATTACK:
		if phase == Phase.STARTUP and not _jump_launched and phase_time >= _attack.startup:
			_jump_launched = true
			launch_speed = rules.jump_speed
			_emit(&"jump_rise", 1)
		elif phase == Phase.ACTIVE and phase_time >= _attack.active:
			_set_phase(Phase.NONE)
		elif phase == Phase.RECOVERY and phase_time >= (_attack.recovery if _attack.recovery > 0.0 else rules.jump_landing_recovery):
			_enter(State.IDLE)
		return
	if phase == Phase.STARTUP and phase_time >= _attack.startup:
		_set_phase(Phase.ACTIVE)
	elif phase == Phase.ACTIVE:
		if phase_time >= _attack.active:
			_set_phase(Phase.RECOVERY)
		elif _attack.geometry == Attack.Geometry.WAVE:
			_advance_wave()
	elif phase == Phase.RECOVERY:
		if phase_time >= maxf(_attack.recovery, _block_recovery):
			if state == State.LIGHT_ATTACK and _next_combo and weapon.combo_available(combo + 1, tier):
				combo += 1
				_start(State.LIGHT_ATTACK, _light_profiles()[combo], facing)
			else:
				_enter(State.IDLE)

func _advance_wave() -> void:
	var step := minf(_attack.reach - _wave_distance, _attack.wave_speed / Engine.physics_ticks_per_second)
	if step <= 0.0:
		_set_phase(Phase.RECOVERY)
		return
	var from := _wave_origin + facing * _wave_distance
	var to := from + facing * (step + _attack.wave_depth * 0.5)
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		_set_phase(Phase.RECOVERY)
		return
	_wave_distance += step
	_area.global_position = _wave_origin + facing * _wave_distance

func _start(next: State, profile: Attack, aim: Vector3, level := 0, back := false) -> void:
	if stamina < profile.stamina_cost:
		return
	_enter(next)
	if next != State.LIGHT_ATTACK:
		combo = 0
	stamina -= profile.stamina_cost
	facing = aim
	_attack = profile
	_flurry_rush = next == State.RUSH_ATTACK and flurry_left > 0.0
	if next == State.RUSH_ATTACK:
		flurry_left = 0.0
	used_level = level
	back_variant = back
	attack_id += 1
	_set_phase(Phase.STARTUP)
	_emit(StringName("pre/" + str(presentation_cue())), presentation_power())
	_print("attack")

func _enter(next: State) -> void:
	if state == State.CHARGE:
		_emit(&"charge_end", charge_level)
	hold = 0.0
	release_hold = 0.0
	charge_level = 0
	used_level = 0
	back_variant = false
	_attack = null
	_touched.clear()
	_next_combo = false
	_pending_rush = false
	_jump_launched = false
	_airborne = false
	_jump_swung = false
	_land_after_hit = false
	_parry_success = false
	_block_recovery = 0.0
	_flurry_rush = false
	if next == State.STUN or next == State.HITSTUN or next == State.GUARD_BREAK or next == State.DEAD:
		_rush_left = 0.0
		flurry_left = 0.0
	state = next
	elapsed = 0.0
	_set_phase(Phase.NONE)
	_print("transition")

func _set_phase(next: Phase) -> void:
	var previous := phase
	phase = next
	phase_time = 0.0
	if next == Phase.RECOVERY and previous == Phase.ACTIVE and _attack != null:
		_emit(StringName("after/" + str(presentation_cue())), presentation_power())
		if state == State.RUSH_ATTACK:
			_emit(&"rush_stop", presentation_power())
	_area.monitoring = next == Phase.ACTIVE
	if next == Phase.ACTIVE and previous != Phase.ACTIVE:
		var reach := _attack.reach
		if used_level > 0:
			reach *= rules.charge_reach_scale[used_level - 1]
		global_rotation.y = atan2(-facing.x, -facing.z)
		_collider.shape = _circle if _attack.geometry == Attack.Geometry.RADIAL else _box
		_area.position = Vector3(0, _attack.height * 0.5, 0)
		match _attack.geometry:
			Attack.Geometry.RADIAL:
				_circle.radius = reach
				_circle.height = _attack.height
			Attack.Geometry.WAVE:
				_box.size = Vector3(_attack.width, _attack.height, _attack.wave_depth)
				_wave_origin = _area.global_position
				_wave_distance = _attack.wave_depth * 0.5
				_area.global_position = _wave_origin + facing * _wave_distance
			_:
				_box.size = Vector3(_attack.width, _attack.height, reach)
				_area.position = Vector3(0, 0.90, -reach * 0.5)
		if not _attack.landing_only:
			_emit(presentation_cue(), presentation_power())
	_print("phase")

func presentation_cue() -> StringName:
	if _replica:
		return _replicated_cue
	if _attack != null and not _attack.event.is_empty():
		return _attack.event
	if state == State.CHARGE_ATTACK:
		if weapon.id == &"spear":
			return &"charge_thrust"
		if not weapon.charge_event.is_empty():
			return weapon.charge_event
		if tier >= rules.directional_charge_tier and not back_variant:
			return &"spin"
		return &"charge_release"
	if state == State.JUMP_ATTACK:
		return &"jump_slash"
	if state == State.RUSH_ATTACK:
		return &"flurry" if _flurry_rush else &"rush"
	if state == State.LIGHT_ATTACK and combo >= 2:
		return &"combo_finish"
	if weapon.id == &"spear":
		return &"thrust"
	return weapon.trail_event if not weapon.trail_event.is_empty() else &"trail"

func presentation_power() -> int:
	if _flurry_rush:
		return 3
	return maxi(1, maxi(used_level, combo + 1 if state == State.LIGHT_ATTACK else 1))

func _level_for(seconds: float) -> int:
	var level := 0
	for threshold in rules.charge_thresholds:
		if seconds + 0.00001 >= threshold:
			level += 1
	return level

func _neutral() -> bool:
	return state == State.IDLE or state == State.MOVE

func _toward(fallback: Vector3) -> Vector3:
	if not is_instance_valid(opponent):
		return fallback
	var offset := opponent.global_position - body.global_position
	offset.y = 0.0
	return fallback if offset.is_zero_approx() else offset.normalized()

func _emit(kind: StringName, power: int) -> void:
	effect.emit(kind, body.global_position, facing, power)

func _print(event: String) -> void:
	if trace:
		print("[fight] %s %s state=%s phase=%s hold=%.3f release=%.3f stage=%d edge=%s hitbox=%s back=%s parry_cd=%.3f" % [
			body.name, event, State.keys()[state], Phase.keys()[phase], hold, release_hold, maxi(charge_level, used_level),
			last_input, _area.monitoring, back_variant, parry_cooldown])

func snapshot() -> Array:
	return [state, phase, hp, stamina, shield, facing, hold, maxi(charge_level, used_level),
		elapsed, phase_time, back_variant, last_input, movement_scale, attack_id, tier, enchant, parry_cooldown, parry_cooldown_total, attack_pose_fraction(), release_hold, flurry_left, weapon.id, armor_active(), skill_cooldowns, action_event(), combo, visual_phase_fraction(), presentation_cue()]

func observe(data: Array) -> void:
	_replica = true
	state = data[0]
	phase = data[1]
	hp = data[2]
	stamina = data[3]
	shield = data[4]
	facing = data[5]
	hold = data[6]
	charge_level = data[7]
	used_level = data[7] if state == State.CHARGE_ATTACK else 0
	elapsed = data[8]
	phase_time = data[9]
	back_variant = data[10]
	last_input = data[11]
	movement_scale = data[12]
	attack_id = data[13]
	tier = data[14]
	enchant = data[15]
	parry_cooldown = data[16]
	parry_cooldown_total = data[17]
	_observed_pose = data[18]
	release_hold = data[19]
	flurry_left = data[20]
	weapon = WEAPONS[data[21]]
	_replicated_armor = data[22]
	skill_cooldowns = data[23]
	_replicated_action = data[24]
	combo = data[25]
	_replicated_phase_fraction = data[26]
	_replicated_cue = data[27]

var _observed_pose := 0.0

func attack_pose_fraction() -> float:
	if _attack != null:
		return clampf(phase_time / maxf(_attack.active, 0.001), 0.0, 1.0)
	return _observed_pose

func visual_phase_fraction() -> float:
	if _replica:
		return _replicated_phase_fraction
	if _attack == null:
		return 0.0
	var length := _attack.active
	if phase == Phase.STARTUP:
		length = _attack.startup
	elif phase == Phase.RECOVERY:
		length = maxf(_attack.recovery, _block_recovery)
		if state == State.JUMP_ATTACK and length <= 0.0:
			length = rules.jump_landing_recovery
	return clampf(phase_time / maxf(length, 0.001), 0.0, 1.0)

func finish_round() -> void:
	if state != State.DEAD:
		_enter(State.IDLE)

func reset_fighter(heading: Vector3) -> void:
	_replica = false
	knockback = Vector3.ZERO
	skill_cooldowns.fill(0.0)
	_enter(State.IDLE)
	hp = rules.max_hp
	stamina = rules.max_stamina
	shield = rules.max_shield if weapon.has_shield else 0.0
	_guard_held = false
	_parry_held = false
	_rush_left = 0.0
	combo = 0
	facing = heading
	parry_cooldown = 0.0
	parry_cooldown_total = 0.0
	flurry_left = 0.0
	last_input = "-"
