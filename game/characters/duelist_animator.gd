extends Node

const Motion = preload("res://characters/duelist_animation_data.gd")
const SETTINGS = preload("res://characters/data/duelist_motion.tres")
const CLIPS := [&"Idle", &"Move", &"Strafe", &"Draw", &"Light1", &"Light2", &"Light3",
	&"Charge", &"ChargeRelease", &"Spin", &"Thrust", &"Jump", &"Dodge", &"Rush", &"Flurry",
	&"Guard", &"Parry", &"Stun", &"Hitstun", &"GuardBreak", &"Shoulder", &"Sweep", &"Earth",
	&"Collapse", &"Victory", &"Defeat", &"Dead"]
const LOOPS := [&"Idle", &"Move", &"Strafe", &"Charge", &"Guard", &"Stun"]
const STRIKES := [&"Light1", &"Light2", &"Light3", &"ChargeRelease", &"Spin", &"Thrust",
	&"Jump", &"Rush", &"Flurry", &"Shoulder", &"Sweep", &"Earth", &"Collapse"]
const VERTICAL := [&"Earth", &"Jump", &"Collapse"]
const POINTS := [&"Thrust", &"Rush", &"Flurry"]
const SWEEPS := [&"Spin", &"Sweep", &"Light2", &"Light3"]

static var _library: AnimationLibrary
var settings: Motion = SETTINGS
var rig: Skeleton3D
var player: AnimationPlayer
var tree: AnimationTree
var playback: AnimationNodeStateMachinePlayback
var current: StringName = &""
var phase_marker := 0.0

func _ready() -> void:
	if _library == null:
		_library = _make_library()
	player = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.root_node = NodePath("../..")
	add_child(player)
	player.add_animation_library(&"", _library)
	var machine := AnimationNodeStateMachine.new()
	for i in range(CLIPS.size()):
		var clip: StringName = CLIPS[i]
		var blend := AnimationNodeBlendTree.new()
		var animation := AnimationNodeAnimation.new()
		animation.animation = clip
		blend.add_node(&"Clip", animation, Vector2(0, 0))
		blend.add_node(&"Seek", AnimationNodeTimeSeek.new(), Vector2(180, 0))
		blend.connect_node(&"Seek", 0, &"Clip")
		blend.connect_node(&"output", 0, &"Seek")
		machine.add_node(clip, blend, Vector2(i % 5 * 175.0, (i / 5.0) * 125.0))
	tree = AnimationTree.new()
	tree.name = "AnimationTree"
	tree.root_node = NodePath("../..")
	tree.anim_player = NodePath("../AnimationPlayer")
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.tree_root = machine
	add_child(tree)
	tree.active = true
	playback = tree.get("parameters/playback")
	sample(&"Idle", 0.0)

func sample(clip: StringName, normalized: float) -> void:
	if current != clip:
		current = clip
		playback.start(clip, true)
	phase_marker = clampf(normalized, 0.0, 0.9998)
	tree.set("parameters/%s/Seek/seek_request" % clip, phase_marker)
	tree.advance(0.0)

func preview(clip: StringName, time: float) -> void:
	var length: float = settings.draw_lengths.get(clip, 0.7)
	sample(clip, fposmod(time / length, 1.0) if clip in LOOPS else minf(time / length, 1.0))

static func cue_clip(cue: StringName) -> StringName:
	match cue:
		&"charge_step": return &"Charge"
		&"charge_release", &"heavy_charge": return &"ChargeRelease"
		&"spin": return &"Spin"
		&"thrust", &"charge_thrust": return &"Thrust"
		&"combo_finish": return &"Light3"
		&"jump_slash", &"landing": return &"Jump"
		&"collapse": return &"Collapse"
		&"earth": return &"Earth"
		&"sweep": return &"Sweep"
		&"shield_bash", &"shoulder": return &"Shoulder"
		&"rush": return &"Rush"
		&"flurry": return &"Flurry"
		&"dodge", &"evade": return &"Dodge"
		&"guard": return &"Guard"
		&"parry": return &"Parry"
		&"stun": return &"Stun"
		&"guard_break": return &"GuardBreak"
		_: return &"Light1"

func _make_library() -> AnimationLibrary:
	var library := AnimationLibrary.new()
	for clip in CLIPS:
		var animation := Animation.new()
		animation.length = 1.0
		var markers := [0.0, 0.24, settings.startup_end, 0.49, settings.active_end, 0.82, 1.0]
		if clip in [&"Move", &"Strafe", &"Idle", &"Stun"]:
			markers = [0.0, 0.25, 0.50, 0.75, 1.0]
		var positions := animation.add_track(Animation.TYPE_POSITION_3D)
		animation.track_set_path(positions, NodePath("Rig:hips"))
		for index in range(rig.get_bone_count()):
			var bone := StringName(rig.get_bone_name(index))
			var track := animation.add_track(Animation.TYPE_ROTATION_3D)
			animation.track_set_path(track, NodePath("Rig:" + str(bone)))
			for t in markers:
				var pose := _pose(clip, t)
				var angles: Vector3 = pose.get(bone, Vector3.ZERO)
				animation.rotation_track_insert_key(track, t, Quaternion.from_euler(angles))
		for t in markers:
			var offset: Vector3 = _pose(clip, t).get(&"offset", Vector3.ZERO)
			animation.position_track_insert_key(positions, t, rig.get_bone_rest(0).origin + offset)
		library.add_animation(clip, animation)
	return library

func _pose(clip: StringName, t: float) -> Dictionary:
	var pose := {
		&"upper_arm_l": Vector3(0.04, 0, -0.17),
		&"upper_arm_r": Vector3(0.02, 0, 0.20),
		&"forearm_l": Vector3(0.28, 0, -0.09),
		&"forearm_r": Vector3(0.22, 0, 0.08),
	}
	if clip in STRIKES:
		_strike_pose(clip, t, pose)
		return pose
	var swing := sin(TAU * t)
	match clip:
		&"Idle":
			pose[&"chest"] = Vector3(swing * 0.032, sin(TAU * t + 0.75) * 0.039, 0)
			pose[&"head"] = Vector3(0, -swing * 0.031, 0)
			pose[&"offset"] = Vector3(0, swing * 0.012, 0)
		&"Move", &"Strafe":
			var side := clip == &"Strafe"
			pose[&"chest"] = Vector3(-0.15 if not side else -0.045, swing * 0.08, 0.14 * swing if side else 0.0)
			pose[&"thigh_l"] = Vector3(0.46 * swing, 0, 0.30 * swing if side else -0.09)
			pose[&"thigh_r"] = Vector3(-0.46 * swing, 0, -0.30 * swing if side else 0.09)
			pose[&"calf_l"] = Vector3(-maxf(0.0, swing) * 0.47, 0, 0)
			pose[&"calf_r"] = Vector3(minf(0.0, swing) * 0.47, 0, 0)
			pose[&"upper_arm_l"] = Vector3(-0.22 * swing, 0.08, -0.24)
			pose[&"upper_arm_r"] = Vector3(0.25 * swing, 0, 0.28)
			pose[&"offset"] = Vector3(0, -0.06 + absf(swing) * 0.047, 0)
		&"Draw":
			var pull := sin(t * PI)
			pose[&"chest"] = Vector3(-pull * 0.11, pull * 0.48, 0)
			pose[&"upper_arm_r"] = Vector3(0.85 * pull, -0.55 * pull, 0.45 + 0.80 * pull)
			pose[&"forearm_r"] = Vector3(0.29 + 0.73 * pull, 0, 0)
		&"Charge":
			pose[&"chest"] = Vector3(-0.19, -0.46, swing * 0.04)
			pose[&"upper_arm_r"] = Vector3(-0.78, -0.24, 0.58)
			pose[&"forearm_r"] = Vector3(0.54, 0.04, 0.14)
			pose[&"upper_arm_l"] = Vector3(0.48, 0.32, -0.43)
			pose[&"thigh_l"] = Vector3(0.32, 0, -0.18)
			pose[&"thigh_r"] = Vector3(-0.09, 0, 0.18)
			pose[&"offset"] = Vector3(0, -0.082, 0.04)
		&"Dodge":
			var tuck := sin(t * PI)
			pose[&"hips"] = Vector3(tuck * 0.99, 0.18 * tuck, -0.47 * tuck)
			pose[&"chest"] = Vector3(tuck * 0.53, 0, 0.24 * tuck)
			pose[&"thigh_r"] = Vector3(tuck * 1.02, 0, 0.20)
			pose[&"thigh_l"] = Vector3(tuck * 0.65, 0, -0.25)
			pose[&"calf_l"] = Vector3(-tuck * 0.87, 0, 0)
			pose[&"calf_r"] = Vector3(-tuck * 0.95, 0, 0)
			pose[&"offset"] = Vector3(0.15 * tuck, -0.37 * tuck, -0.14 * tuck)
		&"Guard", &"Parry":
			var kick := sin(t * PI) if clip == &"Parry" else 0.15 + swing * 0.025
			pose[&"chest"] = Vector3(0.095, -0.24 - kick * 0.35, -0.07)
			pose[&"upper_arm_l"] = Vector3(1.02 + kick * 0.44, 0.22, -0.26)
			pose[&"forearm_l"] = Vector3(0.64, -0.16, 0)
			pose[&"upper_arm_r"] = Vector3(0.67 + kick * 0.58, 0.23, 0.38)
			pose[&"forearm_r"] = Vector3(0.38, 0.07, 0.16)
		&"Stun", &"Hitstun", &"GuardBreak":
			var recoil := 0.67 + swing * 0.21 if clip == &"Stun" else sin(t * PI)
			pose[&"chest"] = Vector3(-0.42 * recoil, 0.28 * recoil, 0.12 * recoil)
			pose[&"head"] = Vector3(-0.25 * recoil, swing * 0.19, -0.12 * recoil)
			pose[&"upper_arm_l"] = Vector3(-0.4 * recoil, 0, -0.56)
			pose[&"upper_arm_r"] = Vector3(-0.37 * recoil, 0, 0.58)
			pose[&"offset"] = Vector3(0, -0.071 * recoil, 0.09 * recoil)
		&"Victory":
			var pride := smoothstep(0.0, 0.62, t)
			pose[&"upper_arm_r"] = Vector3(1.61 * pride, 0.42 * pride, 0.48)
			pose[&"forearm_r"] = Vector3(0.40, 0, 0.14)
			pose[&"chest"] = Vector3(-0.15 * pride, -0.2 * pride, 0.03)
			pose[&"head"] = Vector3(-0.18 * pride, 0, 0)
		&"Defeat", &"Dead":
			var fall := smoothstep(0.05, 0.87, t)
			pose[&"hips"] = Vector3((1.40 if clip == &"Dead" else 0.32) * fall, 0.25 * fall, -0.20 * fall)
			pose[&"chest"] = Vector3(0.32 * fall, 0.12, 0)
			pose[&"head"] = Vector3(0.39 * fall, 0.02, -0.20 * fall)
			pose[&"upper_arm_l"] = Vector3(-0.29 * fall, 0, -0.57)
			pose[&"upper_arm_r"] = Vector3(-0.38 * fall, -0.31 * fall, 0.67)
			pose[&"offset"] = Vector3(0, (-0.65 if clip == &"Dead" else -0.27) * fall, 0.14 * fall)
	return pose

func _strike_pose(clip: StringName, t: float, pose: Dictionary) -> void:
	var up := smoothstep(0.0, settings.startup_end, t)
	var swing := smoothstep(settings.startup_end, settings.active_end, t)
	var follow := 1.0 - smoothstep(settings.active_end, 1.0, t)
	var whip := (swing * 2.0 - 1.0) * up * follow * (-1.0 if clip == &"Light2" else 1.0)
	var raise := (up - swing) * follow
	var vertical := clip in VERTICAL
	var thrust := clip in POINTS
	var spin := clip in SWEEPS
	pose[&"chest"] = Vector3((-0.26 * raise + 0.38 * swing * follow) if vertical else (-0.08 * raise + 0.21 * swing * follow),
		whip * (0.78 if spin else 0.49), whip * 0.14)
	pose[&"hips"] = Vector3(0.11 * swing * follow, whip * 0.33, 0.11 * whip)
	pose[&"head"] = Vector3(0.06 * swing * follow, -whip * 0.29, 0)
	pose[&"upper_arm_r"] = Vector3(-0.80 * raise + (1.86 if vertical else 0.99) * swing * follow + (0.82 * raise if vertical else 0.0),
		whip * (0.72 if not thrust else 0.13), 0.22 + (1.06 if spin else 0.51) * raise)
	pose[&"forearm_r"] = Vector3(0.27 + 0.68 * raise - 0.14 * swing * follow, 0.07, 0.17 * whip)
	pose[&"upper_arm_l"] = Vector3(0.40 + (0.73 if thrust else 0.26) * swing * follow, -0.21 * whip, -0.23)
	pose[&"forearm_l"] = Vector3(0.26 + 0.42 * raise, -0.08, 0.02)
	var push := swing * follow
	pose[&"hand_r"] = Vector3(0.17 * raise - 0.23 * push, 0.0, 0.26 * whip)
	pose[&"thigh_l"] = Vector3((0.32 if thrust else 0.20) * up * follow + push * 0.24, 0, -0.14 * up)
	pose[&"thigh_r"] = Vector3(-0.23 * up * follow - push * 0.19, 0, 0.14 * up)
	pose[&"calf_l"] = Vector3(-0.40 * up * follow, 0, 0)
	pose[&"calf_r"] = Vector3(-0.18 * raise, 0, 0)
	pose[&"offset"] = Vector3(0.055 * whip, -0.11 * raise - 0.085 * push, -(0.19 if thrust else 0.12) * push)
	if clip == &"Shoulder":
		pose[&"upper_arm_r"] = Vector3(1.02 * swing * follow, 0.43, 0.24)
		pose[&"chest"] = Vector3(0.36 * swing * follow, 0.46 * swing * follow, -0.19)
