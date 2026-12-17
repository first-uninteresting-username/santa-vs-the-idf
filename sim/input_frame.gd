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
