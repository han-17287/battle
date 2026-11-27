extends Resource

enum Shape {RIBBON, RING, STAR, RAYS, SHARDS, CRACK, SWIRL, AFTERIMAGE, LINE, SMOKE}
@export var event: StringName
@export var shape: Shape
@export var color: Color = Color.WHITE
@export var accent: Color = Color.WHITE
@export var energy := 1.6
@export var duration := 0.26
@export var size := 1.0
@export var end_size := 1.2
@export var offset := Vector3.ZERO
@export var yaw_offset := 0.0
@export var minimum_quality := 0
@export var extra_layer := false
@export var shake := 0.0
@export var hitstop := 0.0
@export var zoom := 0.0
@export var flash := 0.0
@export var blur := 0.0

@export var stretch := Vector3.ONE
@export var follows_wave := false
@export var dust := false
@export var directional_dust := false
@export var delay: float
@export var tilt: float
@export var ring_width: float = 0.11
@export var drift: Vector3
