extends Node3D

const Effects = preload("res://effects/duel_effects.gd")
const Combat = preload("res://combat/fighter_combat.gd")
const Session = preload("res://network/duel_session.gd")
const Capture = preload("res://characters/lab/capture.gd")
const ActorAnimator = preload("res://characters/duelist_animator.gd")
const Cue = preload("res://effects/fx_cue.gd")
const State = Combat.State
const Phase = Combat.Phase
const BASE_FOCUS := Vector3(0, 0.88, 0)
const FRAME := 1.0 / 60.0

@onready var effects: Effects = $Effects
@onready var duel: Session = $Session
@onready var view: Camera3D = $Orbit
@onready var environment: Environment = $WorldEnvironment.environment
@onready var stage: StandardMaterial3D = $Stage.material_override

var _event_pick: OptionButton
var _stats: Label
var _pause_button: Button
var _rate_label: Label
var _rate := 1.0
var _paused := false
var _light_stage := false
var _yaw := 0.10
var _pitch := 0.30
var _distance := 6.6
var _elapsed := 0.0
var _choices: Array = []
var _current: Cue
var _running := false
var _played_main := false
var _played_impact := false
var _played_tail := false
var _charge_rank := 0
var _attack_pose := 0.0
var _defender_pose := 0.0
var _weapon_filter: OptionButton
var _tier_filter: OptionButton
var _enchant_filter: OptionButton
var _quality_filter: OptionButton
var _phase_filter: OptionButton
var _origin := Vector3.ZERO
var _target := Vector3.ZERO

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	stage = stage.duplicate()
	$Stage.material_override = stage
	duel.first.combat.facing = Vector3.RIGHT
	duel.second.combat.facing = Vector3.LEFT
	duel.first.model.rotation.y = -PI * 0.5
	duel.second.model.set_cosmetics(&"sword", 1, 0, 0, &"none")
	duel.second.model.rotation.y = PI * 0.5
	_origin = duel.first.position
	_target = duel.second.position
	_choices = effects.preview_events()
	_make_ui()
	_position_camera()

func _make_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(22, 22)
	panel.custom_minimum_size.x = 338
	layer.add_child(panel)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.038, 0.072, 0.113, 0.94)
	box.border_color = Color("#58728e")
	box.set_border_width_all(1)
	box.set_corner_radius_all(9)
	box.content_margin_left = 13
	box.content_margin_right = 13
	box.content_margin_top = 11
	box.content_margin_bottom = 11
	panel.add_theme_stylebox_override("panel", box)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	panel.add_child(rows)
	var heading := Label.new()
	heading.text = "VFX Lab"
	heading.add_theme_font_size_override("font_size", 25)
	heading.add_theme_color_override("font_color", Color("#d4eeff"))
	rows.add_child(heading)
	_event_pick = OptionButton.new()
	for key in _choices:
		_event_pick.add_item(effects.preview_cue(key).label)
	rows.add_child(_event_pick)
	_phase_filter = OptionButton.new()
	for title in ["All layers", "Anticipation only", "Main only", "Impact only", "Aftermath only"]:
		_phase_filter.add_item(title)
	rows.add_child(_phase_filter)
	var loadout := HBoxContainer.new()
	rows.add_child(loadout)
	_weapon_filter = OptionButton.new()
	_weapon_filter.add_item("Cue weapon")
	for id in Combat.WEAPONS:
		_weapon_filter.add_item(Combat.WEAPONS[id].label)
		_weapon_filter.set_item_metadata(_weapon_filter.item_count - 1, id)
	loadout.add_child(_weapon_filter)
	_tier_filter = OptionButton.new()
	for tier in range(duel.first.combat.rules.tier_damage_gain.size()):
		_tier_filter.add_item("+%d" % tier)
	loadout.add_child(_tier_filter)
	_enchant_filter = OptionButton.new()
	for title in ["None", "Light", "Dark"]:
		_enchant_filter.add_item(title)
	loadout.add_child(_enchant_filter)
	var transport := HBoxContainer.new()
	rows.add_child(transport)
	_button(transport, "Play [Space]", play_selected)
	_pause_button = _button(transport, "Pause [P]", toggle_pause)
	_button(transport, "Step [.] ", step_frame)
	var settings := HBoxContainer.new()
	rows.add_child(settings)
	_button(settings, "Backdrop [B]", toggle_background)
	_quality_filter = OptionButton.new()
	for title in ["Low", "Medium", "High"]:
		_quality_filter.add_item(title)
	_quality_filter.select(effects.quality)
	_quality_filter.item_selected.connect(func(index: int): effects.quality = index)
	settings.add_child(_quality_filter)
	var simple := CheckButton.new()
	simple.text = "Simple"
	simple.toggled.connect(func(value: bool): effects.simplified = value)
	settings.add_child(simple)
	var speed_row := HBoxContainer.new()
	rows.add_child(speed_row)
	_rate_label = Label.new()
	_rate_label.text = "Speed 1.0×"
	speed_row.add_child(_rate_label)
	var rate := HSlider.new()
	rate.min_value = 0.1
	rate.max_value = 1.0
	rate.step = 0.1
	rate.value = 1.0
	rate.custom_minimum_size.x = 153
	rate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rate.value_changed.connect(_set_rate)
	speed_row.add_child(rate)
	_stats = Label.new()
	_stats.add_theme_color_override("font_color", Color("#a4bbcf"))
	rows.add_child(_stats)
	var actions := HBoxContainer.new()
	rows.add_child(actions)
	_button(actions, "Screenshot [F12]", _save_screenshot)
	_button(actions, "Character Lab", func(): get_tree().change_scene_to_file("res://characters/lab/character_lab.tscn"))
	var keys := Label.new()
	keys.text = "RMB orbit   ·   Wheel zoom   ·   [ / ] browse   ·   G quality"
	rows.add_child(keys)

func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _process(delta: float) -> void:
	if not _paused:
		_advance(delta * _rate)
	var counts := effects.debug_counts()
	var stage_name := "Idle"
	if _running:
		stage_name = "Anticipation" if not _played_main else ("Impact" if _played_impact and not _played_tail else ("Aftermath" if _played_tail else "Main"))
	_stats.text = "%s · Frame %d\nParticles %d · Lights %d · Ribbon samples %d" % [
		stage_name, floori(_elapsed / FRAME + 0.001), counts.x, counts.y, effects.ribbon_sample_count()]

func _advance(delta: float) -> void:
	_elapsed += delta
	if _running:
		_drive_timeline(delta)
	effects.advance(delta)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= event.relative.x * 0.008
		_pitch = clampf(_pitch + event.relative.y * 0.008, 0.06, 1.24)
		_position_camera()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = clampf(_distance - 0.38, 2.6, 11.0)
			_position_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = clampf(_distance + 0.38, 2.6, 11.0)
			_position_camera()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_SPACE: play_selected()
		KEY_P: toggle_pause()
		KEY_PERIOD: step_frame()
		KEY_B: toggle_background()
		KEY_BRACKETLEFT: _browse(-1)
		KEY_BRACKETRIGHT: _browse(1)
		KEY_G:
			effects.quality = (effects.quality + 1) % _quality_filter.item_count
			_quality_filter.select(effects.quality)
		KEY_F12: _save_screenshot()
		KEY_ESCAPE: get_tree().change_scene_to_file("res://arena/arena.tscn")
		_: return
	get_viewport().set_input_as_handled()

func _browse(amount: int) -> void:
	_event_pick.select(posmod(_event_pick.selected + amount, _choices.size()))
	play_selected()

func _set_rate(rate: float) -> void:
	_rate = rate
	_rate_label.text = "Speed %.1f×" % rate
	effects.preview_particle_speed(0.0 if _paused else _rate)

func toggle_pause() -> void:
	_paused = not _paused
	_pause_button.text = "Resume [P]" if _paused else "Pause [P]"
	effects.preview_particle_speed(0.0 if _paused else _rate)

func step_frame() -> void:
	if not _paused:
		toggle_pause()
	_advance(FRAME)
	effects.pulse_particles(FRAME)

func toggle_background() -> void:
	_light_stage = not _light_stage
	environment.background_color = Color("#778994") if _light_stage else Color("#07131f")
	stage.albedo_color = Color("#71818e") if _light_stage else Color("#182838")
	effects.preview_pick_surface(Color("#9cabb4") if _light_stage else Color("#495666"))

func play_selected() -> void:
	if _event_pick.selected < 0:
		return
	_current = effects.preview_cue(_choices[_event_pick.selected])
	_running = true
	_played_main = false
	_played_impact = false
	_played_tail = false
	_charge_rank = 0
	_attack_pose = 0.0
	_defender_pose = 0.0
	_elapsed = 0.0
	duel.first.position = _origin
	duel.second.position = _target
	duel.first.combat.reset_fighter(Vector3.RIGHT)
	duel.second.combat.reset_fighter(Vector3.LEFT)
	var id := _current.preview_weapon
	if _weapon_filter.selected > 0:
		id = _weapon_filter.get_item_metadata(_weapon_filter.selected)
	duel.first.combat.equip(id)
	duel.first.combat.tier = _tier_filter.selected
	duel.first.combat.enchant = [&"none", &"light", &"dark"][_enchant_filter.selected]
	duel.first.armament.show_weapon(duel.first.combat.weapon)
	duel.first.model.set_cosmetics(id, 0, 0, _tier_filter.selected, duel.first.combat.enchant)
	effects.preview_clear()
	_set_pose(0.0, false, 0.0)
	_preview_layer(1, "pre", _origin)

func _preview_layer(index: int, phase: String, point: Vector3) -> void:
	if _phase_filter.selected == 0 or _phase_filter.selected == index:
		effects.play_preview_phase(_current.id, phase, point, Vector3.RIGHT, _current.preview_power, 0, _tier_filter.selected)

func _drive_timeline(delta: float) -> void:
	var after_wind := _elapsed - _current.windup
	var t := clampf(after_wind / _current.active, 0.0, 1.0)
	var attacker_rate := duel.first.visual_rate(delta)
	var defender_rate := duel.second.visual_rate(delta)
	if after_wind >= 0.0 and after_wind <= _current.active:
		_attack_pose = minf(1.0, _attack_pose + delta * attacker_rate / _current.active)
	_set_pose(_attack_pose, after_wind >= 0.0 and after_wind < _current.active, after_wind)
	var actor_phase := Phase.STARTUP if after_wind < 0.0 else (Phase.RECOVERY if _played_tail else Phase.ACTIVE)
	var phase_progress := clampf(_elapsed / _current.windup, 0.0, 1.0) if actor_phase == Phase.STARTUP else _attack_pose
	var clip := ActorAnimator.cue_clip(_current.id)
	duel.first.model.pose_animation(clip, duel.first.presentation_clip_position(actor_phase, phase_progress),
		delta * attacker_rate, 0.35, _elapsed)
	if _played_impact:
		duel.second.model.pose_animation(&"Hitstun", minf(_defender_pose * 3.5, 1.0), delta * defender_rate, 0.0, _elapsed)
	if _current.motion == Cue.Motion.CHARGE:
		var rank := mini(3, floori(t * 3.9))
		if rank != _charge_rank:
			_charge_rank = rank
			if _phase_filter.selected in [0, 2]:
				effects.preview_event(&"charge_step", 0, rank)
	if after_wind >= 0.0 and not _played_main:
		_played_main = true
		if _current.motion != Cue.Motion.CHARGE:
			_preview_layer(2, "main", _origin)
	if _current.contact_time >= 0.0 and not _played_impact and after_wind >= _current.contact_time:
		_played_impact = true
		var target := _target
		if _current.id in [&"landing", &"collapse", &"guard", &"parry", &"guard_break", &"stun"]:
			target = _origin + Vector3.RIGHT * 0.65
		_preview_layer(3, "impact", target)
	if _played_impact:
		_defender_pose += delta * defender_rate
		duel.second.model.rotation.z = -sin(clampf(_defender_pose * 5.0, 0.0, 1.0) * PI) * 0.16
	if after_wind >= _current.active and not _played_tail:
		_played_tail = true
		duel.first.combat.state = State.IDLE
		duel.first.combat.phase = Phase.RECOVERY
		_preview_layer(4, "after", duel.first.global_position)
	if after_wind > _current.active + 0.88:
		_running = false
		duel.first.position = _origin
		duel.first.combat.phase = Phase.NONE
		duel.first.socket.position.z = -0.045
		duel.first.socket.rotation_degrees = duel.first.combat.weapon.rest_rotation_degrees

func _set_pose(progress: float, active: bool, time: float) -> void:
	var pawn := duel.first
	pawn.model.rotation.y = -PI * 0.5
	pawn.socket.position.z = -0.045
	pawn.combat.state = State.LIGHT_ATTACK if not _played_tail else State.IDLE
	pawn.combat.phase = Phase.ACTIVE if active else Phase.STARTUP
	var winding := time < 0.0
	match _current.motion:
		Cue.Motion.VERTICAL:
			pawn.socket.rotation = Vector3(lerpf(-1.15, 2.28, progress), 0, -0.34)
			if _current.id in [&"jump_slash", &"collapse"]:
				pawn.combat.state = State.IDLE if _played_tail else State.JUMP_ATTACK
				var lift := sin(clampf((_elapsed + _current.windup * 0.14) / (_current.windup + _current.active), 0.0, 1.0) * PI)
				pawn.position = _origin + Vector3(0.34 * progress, 1.02 * lift, 0)
		Cue.Motion.SPIN:
			pawn.model.rotation.y += TAU * progress
			pawn.socket.rotation = Vector3(0.92, -0.71 + progress * 0.86, -0.92)
		Cue.Motion.THRUST:
			pawn.socket.rotation = Vector3(lerpf(-0.42, -1.65, sin(progress * PI * 0.5)), 0, -0.12)
			pawn.position = _origin + Vector3.RIGHT * progress * 0.55
		Cue.Motion.DASH:
			pawn.position = _origin + Vector3.RIGHT * progress * 0.63
			pawn.socket.rotation = Vector3(0.68, -0.73, -0.78)
		Cue.Motion.STATIC:
			pawn.socket.rotation = Vector3(0.55, -0.68, -0.88)
		Cue.Motion.CHARGE:
			pawn.combat.state = State.CHARGE if not _played_tail and _phase_filter.selected in [0, 2] else State.IDLE
			pawn.combat.charge_level = _charge_rank
			pawn.socket.rotation = Vector3(0.32, -0.55, -0.81)
		_:
			pawn.socket.rotation = Vector3(0.49, lerpf(0.26, 2.89, progress), -0.91)
			pawn.position = _origin + Vector3.RIGHT * progress * 0.32
	if _played_tail and not winding:
		pawn.combat.phase = Phase.RECOVERY

func _position_camera() -> void:
	var azimuth := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	view.position = BASE_FOCUS + azimuth * _distance
	view.look_at(BASE_FOCUS)


func _save_screenshot() -> void:
	var result := await Capture.save(get_viewport(), "vfx-lab")
	if not result.is_empty():
		print("Screenshot saved ", result)
