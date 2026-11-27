extends Resource

@export var damage: float
@export var startup: float
@export var active: float
@export var recovery: float
@export var reach: float
@export var width: float
@export var height: float
@export var lunge: float
@export var stamina_cost: float

enum Geometry {FRONT, RADIAL, WAVE}
@export var geometry: Geometry
@export var unlock_tier: int
@export var cooldown: float
@export var block_recovery: float
@export var stamina_damage: float
@export var knockback_speed: float
@export var shove_through_guard: bool
@export var parryable := true
@export var light_impact := true
@export var breaks_armor: bool
@export var force_guard_break: bool
@export var guard_break_with_shield: bool
@export var armor_break_charge_level: int
@export var startup_armor: PackedVector2Array
@export var wave_speed: float
@export var wave_depth: float
@export var landing_only: bool
@export var event: StringName
