extends Resource

const Preset = preload("res://effects/effect_preset.gd")
@export var presets: Array[Preset]
@export var mesh_budget := PackedInt32Array([12, 22, 36])
@export var dust_budget := PackedInt32Array([0, 10, 20])
@export var light_budget := PackedInt32Array([0, 0, 1])
@export var charge_size: PackedFloat32Array
@export var charge_tone: PackedFloat32Array
@export var tier_width_gain := 0.09
@export var tier_energy_gain := 0.10
@export var combo_shake_gain := 0.18
@export var max_flash := 0.27
@export var max_blur := 0.12
@export var camera_decay := 9.0

@export var dust_lifetime: float
@export var dust_spread: float
@export var dust_speed: Vector2
@export var dust_gravity: float
@export var stage_light_range: float
@export var denied_shake: float
@export var denied_tone: float
@export var afterimage_interval: float

@export var alpha_limit: float
@export var wave_dust_interval: float
