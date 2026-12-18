class_name InputFrame
extends RefCounted
## One fixed-tick sample of player intent. Presentation layers produce it; sim consumes it.
## move.x = strafe right, move.y = forward (length clamped to 1).
## look.x = yaw delta (radians, positive turns left), look.y = pitch delta (radians, positive looks up).

var move: Vector2 = Vector2.ZERO
var look: Vector2 = Vector2.ZERO
var jump_pressed: bool = false
var jump_held: bool = false
var dash_pressed: bool = false
var parry_pressed: bool = false

# Combat intent (M2+). Direct weapon slot is 1..4, or -1 when unused.
var fire_pressed: bool = false
var fire_held: bool = false
var alt_fire_pressed: bool = false
var alt_fire_held: bool = false
var weapon_slot: int = -1
var weapon_cycle: int = 0
