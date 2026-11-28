extends Resource

@export var startup_end: float
@export var active_end: float
@export var stride_hz: float
@export var pose_blend: float
@export var intro_length: float
@export var intro_fov: float
@export var result_length: float
@export var death_visual_rate: float
@export var drop_velocity: Vector3
@export var drop_bounce: float
@export var draw_lengths: Dictionary[StringName, float]
@export var weapon_poses: Dictionary[StringName, PackedVector3Array]

func sample_weapon(clip: StringName, time: float, rest: Vector3) -> Quaternion:
	var poses: PackedVector3Array = weapon_poses.get(clip, weapon_poses[&"Light1"])
	var idle := Quaternion.from_euler(rest * (PI / 180.0))
	var ready := Quaternion.from_euler(poses[0] * (PI / 180.0))
	var contact := Quaternion.from_euler(poses[1] * (PI / 180.0))
	var follow := Quaternion.from_euler(poses[2] * (PI / 180.0))
	var strike := lerpf(startup_end, active_end, 0.51)
	if time <= startup_end:
		return idle.slerp(ready, smoothstep(0.0, startup_end, time))
	if time <= strike:
		return ready.slerp(contact, smoothstep(startup_end, strike, time))
	if time <= active_end:
		return contact.slerp(follow, smoothstep(strike, active_end, time))
	return follow.slerp(idle, smoothstep(active_end, 1.0, time))
