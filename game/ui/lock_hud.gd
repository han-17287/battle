extends CanvasLayer

const Player = preload("res://player/player.gd")
const Session = preload("res://network/duel_session.gd")
const Effects = preload("res://effects/duel_effects.gd")
const Combat = preload("res://combat/fighter_combat.gd")
const Korean = preload("res://ui/korean_text.gd")

@export var player: Player
@onready var marker: Label = $Marker
@onready var mode: Label = $Panel/Margin/Rows/Mode
@onready var rows: VBoxContainer = $Panel/Margin/Rows
@onready var duel: Session = $"../Session"
@onready var effects: Effects = $"../Effects"

var _stats: Label
var _status: Label
var _skills: Label
var _weapon: OptionButton
var _trace: Label
var _bar: ProgressBar
var _own_hp: ProgressBar
var _rival_hp: ProgressBar
var _stamina: ProgressBar
var _badge: Label
var _options: PanelContainer
var _lab_button: Button
var _character_lab_button: Button
var _quality: OptionButton
var _simple: CheckButton
var _cosmetic_buttons: Array[CheckBox] = []
var _jitter_until := 0
var _stats_delay := 0.0

func _ready() -> void:
	var health := HBoxContainer.new()
	health.add_theme_constant_override("separation", 10)
	rows.add_child(health)
	rows.move_child(health, 1)
	_own_hp = _add_meter(health, "내 체력", Color("#61aacc"))
	_rival_hp = _add_meter(health, "상대 체력", Color("#d5796b"))
	_stamina = _add_meter(health, "기력", Color("#c4a36e"))
	_stats = Label.new()
	rows.add_child(_stats)
	_status = Label.new()
	rows.add_child(_status)
	_skills = Label.new()
	rows.add_child(_skills)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(124, 24)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override("fill", _style(Color("#5e778d")))
	_bar.add_theme_stylebox_override("background", _style(Color("#302c32")))
	rows.add_child(_bar)
	_badge = Label.new()
	_badge.text = "◆  패링"
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bar.add_child(_badge)
	_badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_trace = Label.new()
	_trace.add_theme_font_size_override("font_size", 13)
	_trace.add_theme_color_override("font_color", Color("#f9d99b"))
	rows.add_child(_trace)
	_make_options()
	duel.returning_to_home.connect(_options.hide)
	duel.visual.connect(_on_effect)

func _add_meter(parent: HBoxContainer, title: String, tint: Color) -> ProgressBar:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	parent.add_child(column)
	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_color_override("font_color", Color("#e6d9bf"))
	name_label.add_theme_font_size_override("font_size", 13)
	column.add_child(name_label)
	var meter := ProgressBar.new()
	meter.custom_minimum_size = Vector2(102, 7)
	meter.show_percentage = false
	meter.step = 0.0
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.add_theme_stylebox_override("fill", _style(tint))
	meter.add_theme_stylebox_override("background", _style(Color("#39434b")))
	column.add_child(meter)
	return meter

func _apply_cosmetic_quality() -> void:
	for fighter in [duel.first, duel.second]:
		fighter.model.set_cosmetic_quality(_cosmetic_buttons[0].button_pressed,
			_cosmetic_buttons[1].button_pressed, _cosmetic_buttons[2].button_pressed)

func _style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(4)
	return style

func _make_options() -> void:
	_options = PanelContainer.new()
	_options.add_theme_stylebox_override("panel", _style(Color("#222025")))
	add_child(_options)
	_options.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_options.offset_left = -265
	_options.offset_right = -24
	_options.offset_top = 24
	_options.offset_bottom = 24
	var controls := VBoxContainer.new()
	_options.add_child(controls)
	var title := Label.new()
	title.text = "화면 및 대전 설정"
	controls.add_child(title)
	_quality = OptionButton.new()
	for name in ["낮음", "보통", "높음"]:
		_quality.add_item(name)
	_quality.select(effects.quality)
	_quality.item_selected.connect(func(index: int): effects.quality = index)
	controls.add_child(_quality)
	_simple = CheckButton.new()
	_simple.text = "이펙트 간소화"
	_simple.button_pressed = effects.simplified
	_simple.toggled.connect(func(value: bool): effects.simplified = value)
	controls.add_child(_simple)
	for label in ["캐릭터 외곽선", "접촉 그림자", "천 움직임"]:
		var check := CheckBox.new()
		check.text = label
		check.button_pressed = not OS.has_feature("web") or label == "접촉 그림자"
		check.toggled.connect(func(_value: bool): _apply_cosmetic_quality())
		controls.add_child(check)
		_cosmetic_buttons.append(check)
	_weapon = OptionButton.new()
	for id in Combat.WEAPONS:
		var data = Combat.WEAPONS[id]
		_weapon.add_item(data.label)
		_weapon.set_item_metadata(_weapon.item_count - 1, id)
	_weapon.item_selected.connect(func(index: int): duel.select_weapon(_weapon.get_item_metadata(index)))
	controls.add_child(_weapon)
	var hosted := duel.uses_hosted()
	var code := LineEdit.new()
	code.placeholder_text = "6자리 방 코드"
	code.max_length = 6
	controls.add_child(code)
	var address := LineEdit.new()
	address.placeholder_text = "서버 주소 (wss://…)" if hosted else "호스트 IP"
	address.text = duel.hosted_endpoint if hosted else "127.0.0.1"
	address.visible = not hosted or address.text.is_empty()
	controls.add_child(address)
	var room_buttons := HBoxContainer.new()
	controls.add_child(room_buttons)
	var host_button := Button.new()
	host_button.text = "방 만들기" if hosted else "호스트"
	host_button.pressed.connect(func():
		duel.start_host(code.text.strip_edges(), address.text.strip_edges())
		if duel.host or (hosted and duel.hosted_client.active()):
			_toggle_options())
	room_buttons.add_child(host_button)
	var join_button := Button.new()
	join_button.text = "방 참가" if hosted else "참가"
	join_button.pressed.connect(func():
		duel.start_guest(code.text.strip_edges(), address.text.strip_edges())
		if duel.guest or (hosted and duel.hosted_client.active()):
			_toggle_options())
	room_buttons.add_child(join_button)
	if hosted:
		var leave := Button.new()
		leave.text = "방 나가기"
		leave.pressed.connect(func():
			duel.leave_hosted()
			_options.hide()
			duel.local.ui_open = false
			duel.local.activate_camera())
		controls.add_child(leave)
	_lab_button = Button.new()
	_lab_button.text = "이펙트 실험실"
	_lab_button.pressed.connect(func(): get_tree().change_scene_to_file("res://effects/lab/vfx_lab.tscn"))
	controls.add_child(_lab_button)
	_character_lab_button = Button.new()
	_character_lab_button.text = "캐릭터 실험실"
	_character_lab_button.pressed.connect(func(): get_tree().change_scene_to_file("res://characters/lab/character_lab.tscn"))
	controls.add_child(_character_lab_button)
	var desktop := Button.new()
	desktop.text = "게임 계속"
	desktop.pressed.connect(_toggle_options)
	controls.add_child(desktop)
	if OS.has_feature("web"):
		var home := Button.new()
		home.text = "홈으로"
		home.pressed.connect(duel.return_to_web_home)
		controls.add_child(home)
	_options.hide()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"effect_quality"):
		effects.quality = (effects.quality + 1) % _quality.item_count
		_quality.select(effects.quality)
	elif event.is_action_pressed(&"effect_simple"):
		effects.simplified = not effects.simplified
		_simple.set_pressed_no_signal(effects.simplified)
	elif event.is_action_pressed(&"effect_menu"):
		_toggle_options()

func _toggle_options() -> void:
	_options.visible = not _options.visible
	duel.local.ui_open = _options.visible
	if _options.visible:
		_lab_button.disabled = duel.host or duel.guest
		_character_lab_button.disabled = duel.host or duel.guest
		_weapon.disabled = duel.host or duel.guest
		for i in range(_weapon.item_count):
			if _weapon.get_item_metadata(i) == duel.local.combat.weapon.id:
				_weapon.select(i)
				break
		duel.local._release_mouse()
	else:
		duel.local.activate_camera()

func _on_effect(kind: StringName, _point: Vector3, _direction: Vector3, _power: int, actor: int, _tier: int) -> void:
	var own := 1 if duel.local == duel.second else 0
	if kind == &"parry_denied" and actor == own:
		_jitter_until = Time.get_ticks_msec() + 170

func _process(delta: float) -> void:
	player = duel.local
	var fight := player.combat
	var opponent := duel.second if player == duel.first else duel.first
	var target: Node3D = player.lock_target
	var locked := is_instance_valid(target)
	mode.text = "대상 고정" if locked else "자유 시점"
	marker.hide()
	if locked:
		var anchor := target.get_node_or_null("LockMarker") as Node3D
		if anchor != null and player.camera.is_position_in_frustum(anchor.global_position):
			marker.position = player.camera.unproject_position(anchor.global_position) - marker.size * 0.5
			marker.show()
	_stats_delay -= delta
	if _stats_delay > 0.0:
		return
	_stats_delay = 1.0 / 15.0

	_own_hp.max_value = fight.rules.max_hp
	_rival_hp.max_value = opponent.combat.rules.max_hp
	_stamina.max_value = fight.rules.max_stamina
	_own_hp.value = fight.hp
	_rival_hp.value = opponent.combat.hp
	_stamina.value = fight.stamina
	_stats.text = "방패 %d" % ceili(fight.shield) if fight.weapon.has_shield else ""
	if fight.flurry_left > 0.0:
		_stats.text += "   ·  연속 돌격"
	_stats.visible = not _stats.text.is_empty()
	_status.text = "%s  |  %s +%d %s%s" % [Korean.match_text(duel.status), fight.weapon.label, fight.tier, Korean.enchant(fight.enchant),
		("  ·  %d ms" % duel.ping_ms()) if duel.connected else ""]
	if OS.has_feature("web"):
		_status.text += "  ·  %d FPS" % Engine.get_frames_per_second()
	if duel.connected or OS.has_feature("web"):
		_status.text += "  ·  %d–%d" % [duel.score.x, duel.score.y]
		if not duel.round_status.is_empty():
			_status.text += "   " + Korean.match_text(duel.round_status)
	_skills.visible = not fight.weapon.skills.is_empty()
	if _skills.visible:
		var parts := PackedStringArray()
		for i in range(fight.weapon.skills.size()):
			var skill = fight.weapon.skills[i]
			var remaining_time := fight.skill_cooldowns[i] if i < fight.skill_cooldowns.size() else 0.0
			var availability := "준비"
			if fight.tier < skill.unlock_tier:
				availability = "+%d" % skill.unlock_tier
			elif remaining_time > 0.0:
				availability = "%.1f초" % remaining_time
			parts.append("%s %s" % [["U", "I", "O", "P"][i], availability])
		_skills.text = "   ".join(parts)
		if fight.armor_active():
			_skills.text += "   ·  경직 저항"
	var cd := fight.parry_cooldown
	_bar.value = 1.0 - cd / maxf(0.001, fight.parry_cooldown_total)
	_badge.text = "◆  %.2f초" % cd if cd > 0.0001 else "◆  패링"
	var remaining := _jitter_until - Time.get_ticks_msec()
	_badge.position.x = sin(remaining * 0.24) * 3.0 if remaining > 0 else 0.0
	_trace.visible = fight.trace
	if fight.trace:
		var state_name: String = Combat.State.keys()[fight.state]
		var phase_name: String = Combat.Phase.keys()[fight.phase]
		_trace.text = "%s / %s  %.3fs 충전 %d  후방 %s\n" % [
			state_name, phase_name, maxf(fight.hold, fight.release_hold), maxi(fight.charge_level, fight.used_level), fight.back_variant]
		_trace.text += "입력 %s  서버 입력 %s  판정 %s\n" % [
			player.last_local_edge, fight.last_input, fight.phase == Combat.Phase.ACTIVE]
		_trace.text += "이동 ×%.2f  시간 배율 %.2f  패링 %.3fs / %.2fs\n" % [
			fight.movement_scale, Engine.time_scale, cd, fight.parry_cooldown_total]
		_trace.text += "서버 틱 %d  전송/확인 %d/%d  역할 %s" % [
			duel.latest_host_tick, duel.sent_input, duel.server_ack, "참가" if duel.guest else "판정 서버"]
