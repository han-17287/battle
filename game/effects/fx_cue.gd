extends Resource

enum Motion {SLASH, SPIN, VERTICAL, THRUST, DASH, STATIC, CHARGE}

@export var id: StringName
@export var label: String
@export var motion: Motion
@export var anticipation: StringName
@export var main: StringName
@export var impact: StringName
@export var aftermath: StringName
@export var windup: float
@export var active: float
@export var contact_time: float
@export var ribbon: bool
@export var width: float = 1.0
@export var weight: float = 1.0
@export var preview_power: int = 1
@export var preview_weapon: StringName = &"sword"
