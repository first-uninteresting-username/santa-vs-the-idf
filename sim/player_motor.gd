class_name PlayerMotor
extends RefCounted
## Deterministic fixed-tick player motor (docs/GAME_SPEC.md REQ-MOVE-001..010, REQ-PARRY-001..004).
## Simulation only: no rendering, audio, UI, or engine physics dependencies.

const TICK_RATE: float = 60.0
const TICK_DELTA: float = 1.0 / TICK_RATE
const TIMER_EPSILON: float = 0.000001
const PITCH_LIMIT: float = 1.5533430342749532  # 89 degrees in radians

var tuning: MovementTuning
var spawn_position: Vector3 = Vector3.ZERO
var spawn_yaw: float = 0.0

var position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var pitch: float = 0.0
var grounded: bool = false
var health: float = 100.0
var armor: float = 0.0
var max_armor: float = 100.0
var dead: bool = false
var god_mode: bool = false
var noclip: bool = false
var dash_recharge_rate_multiplier: float = 1.0

# Movement state
var coyote_left: float = 0.0
var jump_buffer_left: float = 0.0
var dash_charges: int = 2
var dash_time_left: float = 0.0
var dash_recharge_timer: float = 0.0
var invulnerability_left: float = 0.0
var air_dashes_used: int = 0
var dash_direction: Vector3 = Vector3.ZERO

# Parry state
var parry_window_left: float = 0.0
var parry_cooldown_left: float = 0.0

# One-tick events (reset at the start of every step)
var event_jumped: bool = false
var event_dash_started: bool = false
var event_dash_ended: bool = false
var event_landed: bool = false
var event_wall_hit: bool = false
var event_parry_started: bool = false
var event_parry_denied: bool = false
var event_parry_succeeded: bool = false
var event_respawned: bool = false
var landed_speed: float = 0.0


func _init(p_tuning: MovementTuning = null, p_spawn: Vector3 = Vector3.ZERO, p_yaw: float = 0.0) -> void:
	tuning = p_tuning if p_tuning != null else MovementTuning.new()
	spawn_position = p_spawn
	spawn_yaw = p_yaw
	respawn()


func respawn() -> void:
	position = spawn_position
	velocity = Vector3.ZERO
	yaw = spawn_yaw
	pitch = 0.0
	grounded = false
	coyote_left = 0.0
	jump_buffer_left = 0.0
	dash_charges = tuning.dash_max_charges
	dash_time_left = 0.0
	dash_recharge_timer = 0.0
	invulnerability_left = 0.0
	air_dashes_used = 0
	parry_window_left = 0.0
	parry_cooldown_left = 0.0
	health = tuning.health_cap
	armor = 0.0
	dead = false
	event_respawned = true


## Applies the Section 5.4 armor formula: armor absorbs min(60% of incoming, current armor)
## and the remainder reduces health. Returns absorbed armor, health loss, and applied total.
func take_damage(amount: float, bypass_invulnerability: bool = false) -> Dictionary:
	var result: Dictionary = {"applied": 0.0, "armor": 0.0, "health": 0.0}
	if amount <= 0.0 or dead or god_mode:
		return result
	if invulnerability_left > 0.0 and not bypass_invulnerability:
		return result
	var armor_absorbed: float = minf(0.6 * amount, armor)
	armor = maxf(0.0, armor - armor_absorbed)
	var health_loss: float = amount - armor_absorbed
	var previous_health: float = health
	health = maxf(0.0, health - health_loss)
	health_loss = previous_health - health
	if health <= 0.0:
		health = 0.0
		dead = true
	result["armor"] = armor_absorbed
	result["health"] = health_loss
	result["applied"] = armor_absorbed + health_loss
	return result


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func right() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


func aim_direction() -> Vector3:
	var cp: float = cos(pitch)
	return Vector3(-sin(yaw) * cp, sin(pitch), -cos(yaw) * cp)


func aim_at(target: Vector3) -> void:
	var eye: Vector3 = position + Vector3(0.0, tuning.player_height * 0.55, 0.0)
	var d: Vector3 = target - eye
	if d.length_squared() < 0.000001:
		return
	yaw = atan2(-d.x, -d.z)
	pitch = clampf(asin(d.normalized().y), -PITCH_LIMIT, PITCH_LIMIT)


func can_parry() -> bool:
	return parry_window_left > 0.0


func set_noclip(enabled: bool) -> void:
	noclip = enabled
	velocity = Vector3.ZERO
	grounded = false


## Called by the course/combat simulation when an incoming attack is inside the active window.
## Returns true if the parry consumed the window.
func register_parry_success() -> bool:
	if parry_window_left <= 0.0:
		return false
	parry_window_left = 0.0
	event_parry_succeeded = true
	dash_charges = mini(dash_charges + tuning.parry_dash_refund, tuning.dash_max_charges)
	if dash_charges >= tuning.dash_max_charges:
		dash_recharge_timer = 0.0
	health = minf(health + tuning.parry_heal, tuning.health_cap)
	return true


func step(delta: float, input: InputFrame, world: CollisionWorld) -> void:
	_clear_events()
	if dead:
		velocity = Vector3.ZERO
		return
	var was_on_floor: bool = grounded

	# 1. Advance timers and dash recharge.
	invulnerability_left = maxf(0.0, invulnerability_left - delta)
	parry_cooldown_left = maxf(0.0, parry_cooldown_left - delta)
	parry_window_left = maxf(0.0, parry_window_left - delta)
	coyote_left -= delta
	jump_buffer_left -= delta
	if jump_buffer_left < -delta:
		jump_buffer_left = -delta
	if coyote_left < -delta:
		coyote_left = -delta

	if dash_time_left > 0.0:
		dash_time_left -= delta
		if dash_time_left <= TIMER_EPSILON:
			dash_time_left = 0.0
			event_dash_ended = true

	if dash_charges < tuning.dash_max_charges:
		dash_recharge_timer += delta * maxf(dash_recharge_rate_multiplier, 0.0)
		if dash_recharge_timer >= tuning.dash_recharge_time - TIMER_EPSILON:
			dash_recharge_timer -= tuning.dash_recharge_time
			dash_charges += 1
			if dash_charges >= tuning.dash_max_charges:
				dash_charges = tuning.dash_max_charges
				dash_recharge_timer = 0.0

	# 2. Look.
	yaw = wrapf(yaw + input.look.x, -PI, PI)
	pitch = clampf(pitch + input.look.y, -PITCH_LIMIT, PITCH_LIMIT)

	# 3. Debug no-clip bypasses all movement rules.
	if noclip:
		_step_noclip(delta, input)
		return

	# 4. Parry activation.
	if input.parry_pressed:
		if parry_cooldown_left <= 0.0:
			parry_window_left = tuning.parry_window
			parry_cooldown_left = tuning.parry_cooldown
			event_parry_started = true
		else:
			event_parry_denied = true

	# 5. Jump buffering and coyote time.
	if input.jump_pressed:
		jump_buffer_left = tuning.jump_buffer_time
	var has_coyote: bool = coyote_left > -TIMER_EPSILON
	if jump_buffer_left > -TIMER_EPSILON and (grounded or has_coyote):
		velocity.y = tuning.jump_velocity
		grounded = false
		coyote_left = 0.0
		jump_buffer_left = 0.0
		if dash_time_left > 0.0:
			dash_time_left = 0.0
			event_dash_ended = true
		event_jumped = true

	# 6. Dash activation.
	if input.dash_pressed and dash_charges > 0:
		var can_dash: bool = grounded or air_dashes_used < tuning.air_dashes_per_airtime
		if can_dash:
			var wish: Vector2 = _wish_direction(input)
			if wish.length_squared() < 0.000001:
				var f: Vector3 = forward()
				wish = Vector2(f.x, f.z).normalized()
			dash_direction = Vector3(wish.x, 0.0, wish.y)
			dash_charges -= 1
			dash_time_left = tuning.dash_duration
			invulnerability_left = tuning.dash_start_immunity
			if not grounded:
				air_dashes_used += 1
			event_dash_started = true

	# 7. Horizontal velocity.
	var move_len: float = minf(input.move.length(), 1.0)
	var wish_dir: Vector2 = _wish_direction(input)
	if dash_time_left > 0.0:
		velocity.x = dash_direction.x * tuning.dash_speed
		velocity.z = dash_direction.z * tuning.dash_speed
	elif grounded:
		var target := wish_dir * (tuning.run_speed * move_len)
		var horizontal := Vector2(velocity.x, velocity.z).move_toward(target, tuning.ground_accel * delta)
		velocity.x = horizontal.x
		velocity.z = horizontal.y
	elif wish_dir.length_squared() > 0.000001 and move_len > 0.0:
		var wish_speed: float = tuning.run_speed * move_len
		var current_speed: float = velocity.x * wish_dir.x + velocity.z * wish_dir.y
		var add_speed: float = wish_speed - current_speed
		if add_speed > 0.0:
			var accel_speed: float = minf(tuning.air_accel * delta, add_speed)
			velocity.x += wish_dir.x * accel_speed
			velocity.z += wish_dir.y * accel_speed

	# 8. Gravity and terminal fall speed.
	velocity.y -= tuning.gravity * delta
	if velocity.y < -tuning.terminal_fall_speed:
		velocity.y = -tuning.terminal_fall_speed
	var pre_move_vy: float = velocity.y

	# 9. Move and resolve against greybox geometry.
	var move_delta := velocity * delta
	var result: Dictionary = world.move_foot_box(position, tuning.player_radius, tuning.player_height, move_delta)
	position = result["position"]
	var hit_x: bool = bool(result["hit_x"])
	var hit_y: bool = bool(result["hit_y"])
	var hit_z: bool = bool(result["hit_z"])
	if hit_x:
		velocity.x = 0.0
	if hit_z:
		velocity.z = 0.0
	if hit_x or hit_z:
		event_wall_hit = true
	if hit_y:
		velocity.y = 0.0

	# 10. Ground state, coyote time, and landing events.
	var on_floor: bool = bool(result["grounded"]) or world.is_on_floor(position, tuning.player_radius)
	if on_floor:
		if velocity.y < 0.0:
			velocity.y = 0.0
		if not was_on_floor and not event_jumped:
			event_landed = true
			landed_speed = absf(pre_move_vy)
		grounded = true
		air_dashes_used = 0
	else:
		grounded = false
		if was_on_floor and not event_jumped:
			coyote_left = tuning.coyote_time
		if event_jumped:
			coyote_left = 0.0

	# 11. No fall damage; falling out of the arena returns to the spawn point.
	if position.y < tuning.fall_reset_y:
		respawn()


func _clear_events() -> void:
	event_jumped = false
	event_dash_started = false
	event_dash_ended = false
	event_landed = false
	event_wall_hit = false
	event_parry_started = false
	event_parry_denied = false
	event_parry_succeeded = false
	event_respawned = false
	landed_speed = 0.0


func _step_noclip(delta: float, input: InputFrame) -> void:
	var horizontal: Vector3 = forward() * input.move.y + right() * input.move.x
	var vertical: Vector3 = Vector3.UP if input.jump_held else Vector3.ZERO
	var move_dir: Vector3 = horizontal + vertical
	if move_dir.length() > 1.0:
		move_dir = move_dir.normalized()
	velocity = move_dir * (tuning.run_speed * 1.5)
	position += velocity * delta
	grounded = false
	coyote_left = 0.0
	jump_buffer_left = 0.0
	if dash_time_left > 0.0:
		dash_time_left = 0.0
		event_dash_ended = true


func _wish_direction(input: InputFrame) -> Vector2:
	var move: Vector2 = input.move
	if move.length() > 1.0:
		move = move.normalized()
	if move.length_squared() < 0.000001:
		return Vector2.ZERO
	var f: Vector3 = forward()
	var r: Vector3 = right()
	return Vector2(r.x * move.x + f.x * move.y, r.z * move.x + f.z * move.y).normalized()
