extends Resource

const Attack = preload("res://combat/attack_data.gd")

@export var id: StringName
@export var label: String
@export var movement_scale: float
@export var guard_unlock: int
@export var parry_unlock: int
@export var has_shield: bool
@export var parry_counter_damage: float
@export var combo_unlock: PackedInt32Array
@export var charge_armor: PackedVector2Array
@export var light_attacks: Array[Attack]
@export var charge_forward: Attack
@export var charge_back: Attack
@export var jump: Attack
@export var rush: Attack
@export var skills: Array[Attack]
@export var blade_scale: Vector3
@export var glow_color: Color
@export var trail_event: StringName
@export var charge_event: StringName
@export var hit_event: StringName

func combo_available(index: int, tier: int) -> bool:
	return index < combo_unlock.size() and tier >= combo_unlock[index]

@export var rest_rotation_degrees: Vector3
