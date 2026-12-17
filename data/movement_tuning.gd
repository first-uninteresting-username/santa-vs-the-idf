class_name MovementTuning
extends Resource
## Data-driven movement, dash, parry, and camera defaults (docs/GAME_SPEC.md Sections 5, 6, 14).
## Initial values mirror docs/GAME_SPEC.md REQ-MOVE-001..008, REQ-PARRY-001..004.

@export var schema_version: int = 1

@export_group("Movement")
@export var run_speed: float = 8.0
@export var ground_accel: float = 70.0
@export var air_accel: float = 22.0
@export var jump_velocity: float = 7.5
@export var gravity: float = 22.0
@export var terminal_fall_speed: float = 35.0
@export var coyote_time: float = 0.10
@export var jump_buffer_time: float = 0.10

@export_group("Dash")
@export var dash_speed: float = 20.0
@export var dash_duration: float = 0.15
@export var dash_max_charges: int = 2
@export var dash_recharge_time: float = 1.0
@export var dash_start_immunity: float = 0.10
@export var air_dashes_per_airtime: int = 1

@export_group("Parry")
@export var parry_window: float = 0.18
@export var parry_cooldown: float = 0.55
@export var melee_damage: float = 30.0
@export var parry_heal: float = 10.0
@export var parry_dash_refund: int = 1

@export_group("Player")
@export var health_cap: float = 100.0
@export var player_radius: float = 0.35
@export var player_height: float = 1.8
@export var fall_reset_y: float = -8.0

@export_group("Camera")
@export var fov_min: float = 70.0
@export var fov_max: float = 120.0
@export var fov_default: float = 100.0


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if schema_version != 1:
		errors.append("unsupported movement tuning schema_version: %d" % schema_version)
	if run_speed <= 0.0:
		errors.append("run_speed must be > 0")
	if ground_accel <= 0.0:
		errors.append("ground_accel must be > 0")
	if air_accel <= 0.0:
		errors.append("air_accel must be > 0")
	if jump_velocity <= 0.0:
		errors.append("jump_velocity must be > 0")
	if gravity <= 0.0:
		errors.append("gravity must be > 0")
	if terminal_fall_speed <= 0.0:
		errors.append("terminal_fall_speed must be > 0")
	if coyote_time < 0.0 or jump_buffer_time < 0.0:
		errors.append("coyote_time and jump_buffer_time must be >= 0")
	if dash_speed <= 0.0 or dash_duration <= 0.0:
		errors.append("dash_speed and dash_duration must be > 0")
	if dash_max_charges < 1:
		errors.append("dash_max_charges must be >= 1")
	if dash_recharge_time <= 0.0:
		errors.append("dash_recharge_time must be > 0")
	if dash_start_immunity < 0.0:
		errors.append("dash_start_immunity must be >= 0")
	if air_dashes_per_airtime < 0:
		errors.append("air_dashes_per_airtime must be >= 0")
	if parry_window <= 0.0 or parry_cooldown <= 0.0:
		errors.append("parry_window and parry_cooldown must be > 0")
	if player_radius <= 0.0 or player_height <= 0.0:
		errors.append("player_radius and player_height must be > 0")
	if fov_min <= 0.0 or fov_max < fov_min:
		errors.append("invalid FOV range")
	if fov_default < fov_min or fov_default > fov_max:
		errors.append("fov_default must be within [fov_min, fov_max]")
	return errors
