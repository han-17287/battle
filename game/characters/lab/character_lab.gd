extends Node3D

const Korean = preload("res://ui/korean_text.gd")

const Animator = preload("res://characters/duelist_animator.gd")
const Capture = preload("res://characters/lab/capture.gd")
const FRAME := 1.0 / 60.0
const FOCUS := Vector3(0, 0.96, 0)
const DEFAULT_LOOKS := [&"sword", &"greatsword", &"spear"]

@onready var subject = $Subject
@onready var view: Camera3D = $Orbit
var weapon: OptionButton
var equipment: OptionButton
var palette: OptionButton
var rank: OptionButton
var enchant: OptionButton
var animation: OptionButton
var part: OptionButton
var variant: OptionButton
var _pause_button: Button
var _quality_buttons: Array[CheckBox] = []
var _status: Label
var _rate := 1.0
var _paused := false
var _clock := 0.0
var _yaw := 2.71
var _pitch := 0.13
var _distance := 4.45

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	subject.simulated = false
	subject.set_process(false)
	subject.set_physics_process(false)
	subject.model.studio_ground = true
	_make_ui()
	_choose_look()
	_position_camera()

func _make_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := PanelContainer.new()
	panel.position = Vector2(22, 22)
	panel.custom_minimum_size.x = 312
	canvas.add_child(panel)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.039, 0.068, 0.101, 0.94)
	box.border_color = Color("#576e86")
	box.set_border_width_all(1)
	box.set_corner_radius_all(9)
	box.content_margin_left = 13
	box.content_margin_right = 13
	box.content_margin_top = 10
	box.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", box)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	panel.add_child(rows)
	var title := Label.new()
	title.text = "캐릭터 실험실"
	title.add_theme_font_size_override("font_size", 25)
	rows.add_child(title)
	weapon = _choice(rows, "무기", ["검·방패", "대검", "창"])
	equipment = _choice(rows, "장비", ["무기에 맞춤", "기사", "중갑", "정찰병"])
	palette = _choice(rows, "색상", ["청팀 · 갈매기", "홍팀 · 마름모"])
	var ranks: Array[String] = []
	for tier in range(subject.combat.rules.tier_damage_gain.size()):
		ranks.append("+%d" % tier)
	rank = _choice(rows, "강화", ranks)
	enchant = _choice(rows, "속성", ["없음", "빛", "어둠"])
	part = _choice(rows, "부위", ["몸통", "투구", "어깨", "가슴", "완갑", "정강이", "망토", "허리띠"])
	variant = _choice(rows, "부위 형태", ["기본", "기사", "중갑", "정찰병", "숨김"])
	var clip_names: Array[String] = []
	for clip in Animator.CLIPS:
		clip_names.append(Korean.motion(clip))
	animation = _choice(rows, "동작", clip_names)
	animation.item_selected.connect(func(_index: int): play())
	for widget in [weapon, equipment, palette, rank, enchant, variant]:
		widget.item_selected.connect(func(_index: int): _choose_look())
	part.item_selected.connect(func(index: int): variant.select(subject.model.preview_part_variant(index)))
	var transport := HBoxContainer.new()
	rows.add_child(transport)
	_button(transport, "재생 [Space]", play)
	_pause_button = _button(transport, "정지 [P]", toggle_pause)
	_button(transport, "한 프레임 [.]", step_frame)
	var speed := HSlider.new()
	speed.min_value = 0.1
	speed.max_value = 1.0
	speed.step = 0.1
	speed.value = 1.0
	speed.tooltip_text = "재생 속도 0.1×–1.0×"
	speed.value_changed.connect(func(value: float): _rate = value)
	rows.add_child(speed)
	var quality := HBoxContainer.new()
	rows.add_child(quality)
	for title_text in ["외곽선", "그림자", "천 움직임"]:
		var check := CheckBox.new()
		check.text = title_text
		check.button_pressed = true
		check.toggled.connect(func(_value: bool): _apply_preview_quality())
		quality.add_child(check)
		_quality_buttons.append(check)
	_button(rows, "화면 저장 [F12]", save_screenshot)
	_button(rows, "이펙트 실험실", func(): get_tree().change_scene_to_file("res://effects/lab/vfx_lab.tscn"))
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.text = "1.0× · 우클릭 회전 · 휠 확대"
	rows.add_child(_status)

func _choice(parent: Control, title: String, items: Array) -> OptionButton:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 88
	row.add_child(label)
	var control := OptionButton.new()
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item in items:
		control.add_item(str(item))
	row.add_child(control)
	return control

func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _choose_look() -> void:
	subject.combat.equip(DEFAULT_LOOKS[weapon.selected])
	subject.combat.tier = rank.selected
	subject.combat.enchant = [&"none", &"light", &"dark"][enchant.selected]
	subject.armament.show_weapon(subject.combat.weapon)
	subject.model.set_cosmetics(subject.combat.weapon.id, palette.selected, equipment.selected, rank.selected, subject.combat.enchant)
	subject.model.preview_part(part.selected, variant.selected)
	_sample(0.0)

func set_preview_quality(outline: bool, shadow: bool, secondary: bool) -> void:
	_quality_buttons[0].set_pressed_no_signal(outline)
	_quality_buttons[1].set_pressed_no_signal(shadow)
	_quality_buttons[2].set_pressed_no_signal(secondary)
	_apply_preview_quality()

func _apply_preview_quality() -> void:
	subject.model.set_cosmetic_quality(_quality_buttons[0].button_pressed, _quality_buttons[1].button_pressed,
		_quality_buttons[2].button_pressed)
	_sample(0.0)

func play() -> void:
	_clock = 0.0
	_sample(0.0)

func toggle_pause() -> void:
	_paused = not _paused
	_pause_button.text = "계속 [P]" if _paused else "정지 [P]"

func step_frame() -> void:
	if not _paused:
		toggle_pause()
	_clock += FRAME
	_sample(FRAME)

func _process(delta: float) -> void:
	if not _paused:
		_clock += delta * _rate
		_sample(delta * _rate)

func _sample(delta: float) -> void:
	var pose_name: StringName = Animator.CLIPS[animation.selected]
	subject.model.preview_animation(pose_name, _clock, delta)
	var charge_level := mini(3, floori(_clock * 3.0)) if pose_name == &"Charge" else -1
	var marker: float = subject.model.animator.phase_marker
	var striking: bool = pose_name in Animator.STRIKES and marker >= Animator.SETTINGS.startup_end and marker < Animator.SETTINGS.active_end
	subject.model.update_surface(delta, charge_level)
	subject.armament.update_glow(subject.combat.weapon, subject.combat.tier, subject.combat.enchant,
		subject.combat.tier >= subject.combat.rules.enchant_tier, charge_level, striking, false, _clock, delta, false)

func save_screenshot() -> void:
	var result := await Capture.save(get_viewport(), "character-lab")
	_status.text = "저장 위치 screenshots/".path_join(result.get_file()) if not result.is_empty() else "화면을 저장할 수 없습니다"

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_SPACE: play()
		KEY_P: toggle_pause()
		KEY_PERIOD: step_frame()
		KEY_F12: save_screenshot()
		KEY_ESCAPE: get_tree().change_scene_to_file("res://arena/arena.tscn")
		_: return
	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= event.relative.x * 0.008
		_pitch = clampf(_pitch + event.relative.y * 0.008, -0.06, 1.00)
		_position_camera()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = clampf(_distance + (0.30 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -0.30), 2.0, 8.5)
			_position_camera()

func _position_camera() -> void:
	var toward := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	view.position = FOCUS + toward * _distance + Vector3(-0.24, 0, 0)
	view.look_at(FOCUS + Vector3(-0.24, 0, 0))
	view.h_offset = -_distance * 0.14
