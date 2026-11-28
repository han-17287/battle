extends Resource

const Cue = preload("res://effects/fx_cue.gd")
const Preset = preload("res://effects/effect_preset.gd")

@export var cues: Array[Cue]
@export var layers: Array[Preset]
@export var weapon_colors: Dictionary[StringName, Color]
@export var enchant_colors: Dictionary[StringName, Color]
@export var parry_color: Color
@export var guard_color: Color
@export var landing_color: Color
@export var tier_scale: float
@export var tier_energy: float
@export var brightness_cap: float
@export var camera_trauma_decay: float
@export var camera_shake: Vector2
@export var camera_push: float
@export var flash_time: float
@export var light_time: float
@export var light_energy: float
@export var light_range: float
@export var cull_distance: float
@export var view_margin: float
@export var impact_particle_counts: PackedInt32Array
@export var impact_emitter_limit: int
@export var rock_counts: PackedInt32Array
@export var rock_limit: int
@export var spark_lifetime: float
@export var spark_velocity: Vector2
@export var spark_drag: float
@export var spark_gravity: float
@export var rock_lifetime: float
@export var rock_gravity: float
@export var stone_tint: Color
@export var dark_dust_tint: Color
@export var impact_slow_rate: float
@export var charge_inflow_speed: float
@export var charge_inflow_radius: float
@export var flurry_screen_time: float
@export var contact_offset: float
