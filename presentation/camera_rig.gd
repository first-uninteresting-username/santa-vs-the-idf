class_name CameraRig
extends Camera3D
## First-person camera: fixed-tick state interpolation plus independently toggleable
## head bob, dash kick, and landing dip (docs/GAME_SPEC.md REQ-MOVE-008).

var settings: SettingsService = SettingsService.new()
var eye_height: float = 1.65
var _bob_phase: float = 0.0
var _dash_kick: float = 0.0
var _landing_dip: float = 0.0
var _shake_strength: float = 0.0
var _shake_phase: float = 0.0


func on_respawn() -> void:
	_bob_phase = 0.0
	_dash_kick = 0.0
	_landing_dip = 0.0
	_shake_strength = 0.0


func add_shake(amount: float) -> void:
	if not settings.screen_shake_enabled or settings.reduced_effects:
		return
	_shake_strength = clampf(maxf(_shake_strength, amount), 0.0, 1.5)


func on_dash_started() -> void:
	if settings.dash_kick_enabled:
		_dash_kick = 1.0


func on_landed(impact_speed: float) -> void:
	if settings.landing_dip_enabled:
		_landing_dip = clampf(impact_speed / 14.0, 0.25, 1.0)


func update_view(
	prev_pos: Vector3,
	curr_pos: Vector3,
	yaw: float,
	pitch: float,
	horizontal_speed: float,
	is_grounded: bool,
	alpha: float,
	delta: float
) -> void:
	var target: Vector3 = prev_pos.lerp(curr_pos, alpha) + Vector3(0.0, eye_height, 0.0)

	if settings.head_bob_enabled and is_grounded and horizontal_speed > 0.5:
		_bob_phase += delta * horizontal_speed * 1.35
		var bob_y: float = sin(_bob_phase * 2.0) * 0.025
		var bob_side: float = cos(_bob_phase) * 0.014
		var right_vector := Vector3(cos(yaw), 0.0, -sin(yaw))
		target += Vector3(0.0, bob_y, 0.0) + right_vector * bob_side

	_dash_kick = move_toward(_dash_kick, 0.0, delta * 6.0)
	_landing_dip = move_toward(_landing_dip, 0.0, delta * 4.5)
	target.y -= _landing_dip * _landing_dip * 0.16
	var shake_pitch: float = 0.0
	var shake_roll: float = 0.0
	if settings.screen_shake_enabled and not settings.reduced_effects and _shake_strength > 0.0:
		_shake_phase += delta * 42.0
		shake_pitch = sin(_shake_phase) * 0.018 * _shake_strength
		shake_roll = cos(_shake_phase * 0.83) * 0.014 * _shake_strength
		_shake_strength = move_toward(_shake_strength, 0.0, delta * 3.2)
	else:
		_shake_strength = 0.0

	position = target
	rotation = Vector3(
		pitch + _dash_kick * 0.035 + shake_pitch,
		yaw,
		-_dash_kick * 0.025 + shake_roll
	)

	var aspect: float = 16.0 / 9.0
	if is_inside_tree() and get_viewport() != null:
		var viewport_size: Vector2 = get_viewport().get_visible_rect().size
		if viewport_size.y > 0.0:
			aspect = viewport_size.x / viewport_size.y
	fov = SettingsService.horizontal_to_vertical_fov(settings.fov_horizontal, aspect)
