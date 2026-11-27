extends Resource

@export_group("Movement")
@export var move_speed: float
@export var strafe_speed: float
@export var acceleration: float
@export var turn_response: float

@export_group("Camera")
@export var camera_height: float
@export var field_of_view: float
@export var arm_length: float
@export var wall_margin: float
@export var mouse_sensitivity: float
@export var stick_speed: float
@export var initial_pitch_degrees: float
@export var min_pitch_degrees: float
@export var max_pitch_degrees: float

@export_group("Lock-on")
@export var acquire_range: float
@export var release_range: float
@export var aim_height: float
@export var close_pitch_degrees: float
@export var far_pitch_degrees: float
@export var far_pitch_distance: float
