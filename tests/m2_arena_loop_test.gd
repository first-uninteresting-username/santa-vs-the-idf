extends SceneTree
## M2 end-to-end arena loop with an input-only autopilot (no teleports, no direct damage).
## Run with: godot --headless --path . --script res://tests/m2_arena_loop_test.gd

const DT: float = 1.0 / 60.0
const MAX_TICKS: int = 60 * 180

var _failures: PackedStringArray = []
var _checks: int = 0


func _initialize() -> void:
	_run()


func _ok(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func _run() -> void:
	var registry := AssetRegistry.load_default()
	var level := registry.get_level("M2_ARENA")
	_ok(level != null and level.is_valid(), "M2 arena loads")
	if level == null:
		_finish()
		return
	var sim := LevelSim.new(registry, level, "normal", MovementTuning.new())
	var exit_center := Vector3(
		(level.exit_min.x + level.exit_max.x) * 0.5,
		level.spawn_position.y,
		(level.exit_min.z + level.exit_max.z) * 0.5
	)
	var ticks: int = 0
	while not sim.complete and ticks < MAX_TICKS:
		var frame := InputFrame.new()
		if not sim.arena_active and sim.current_arena_index < 0 and not sim.all_arenas_cleared():
			# Walk forward into the first arena trigger.
			frame.move = Vector2(0.0, 1.0)
		elif sim.arena_active:
			_drive_combat(sim, frame)
		else:
			# Arena cleared: optionally collect the guaranteed drop, then reach the exit.
			var target := exit_center
			var drop: Pickup = _guaranteed_health(sim)
			if drop != null and sim.motor.health < 75.0:
				target = drop.position
			_move_toward(sim, target, frame)
		sim.step(DT, frame)
		ticks += 1
	var stats := sim.result_summary()
	print("M2 bot result: complete=%s time=%.1fs ticks=%d kills=%d parries=%d deaths=%d score=%d peak=%s grade=%s health=%.0f ammo=%d" % [
		str(sim.complete), float(stats["time_seconds"]), ticks, sim.kills, sim.parries, sim.deaths,
		int(stats["score"]), String(stats["peak_rank_id"]), String(stats["grade_id"]), sim.motor.health, sim.weapons.current_ammo(),
	])
	_ok(sim.complete, "autopilot completes the M2 arena loop")
	_ok(sim.kills >= 20, "all M2 arena enemies are defeated through gameplay (kills=%d)" % sim.kills)
	_ok(sim.deaths == 0, "autopilot finishes the M2 loop without dying (deaths=%d)" % sim.deaths)
	_ok(sim.arena_cleared[0], "M2 arena is marked cleared")
	_ok(sim.time_seconds() <= 180.0, "M2 arena loop stays within three minutes (%.1fs)" % sim.time_seconds())
	_ok(sim.parries >= 1, "autopilot uses parry during the arena loop (parries=%d)" % sim.parries)
	_ok(sim.style.score_display() > 0, "style score is awarded during the loop")
	_finish()


func _guaranteed_health(sim: LevelSim) -> Pickup:
	for pickup: Pickup in sim.pickups:
		if pickup.active and pickup.kind == "health" and pickup.guaranteed:
			return pickup
	return null


func _nearest_target(sim: LevelSim) -> EnemyAI:
	var best: EnemyAI = null
	var best_dist: float = INF
	for enemy: EnemyAI in sim.enemies:
		if enemy.is_dead() or not enemy.is_targetable():
			continue
		var dist: float = enemy.position.distance_to(sim.motor.position)
		if dist < best_dist:
			best_dist = dist
			best = enemy
	return best


func _aim_with_input(sim: LevelSim, target: Vector3, look: Vector2, max_step: float = 0.35) -> Vector2:
	var eye: Vector3 = sim.player_eye_position()
	var to_target: Vector3 = target - eye
	if to_target.length_squared() < 0.0001:
		return look
	var normalized: Vector3 = to_target.normalized()
	var target_yaw: float = atan2(-normalized.x, -normalized.z)
	var target_pitch: float = clampf(asin(clampf(normalized.y, -1.0, 1.0)), -PlayerMotor.PITCH_LIMIT, PlayerMotor.PITCH_LIMIT)
	var delta_yaw: float = wrapf(target_yaw - sim.motor.yaw, -PI, PI)
	var delta_pitch: float = target_pitch - sim.motor.pitch
	return Vector2(clampf(delta_yaw, -max_step, max_step), clampf(delta_pitch, -max_step, max_step))


func _move_toward(sim: LevelSim, target: Vector3, frame: InputFrame) -> void:
	var to_target: Vector3 = target - sim.motor.position
	to_target.y = 0.0
	if to_target.length_squared() < 0.0001:
		return
	var dir: Vector3 = to_target.normalized()
	frame.move = Vector2(dir.dot(sim.motor.right()), dir.dot(sim.motor.forward())).limit_length(1.0)
	if absf(to_target.y) < 1.2 and to_target.x * dir.x + to_target.z * dir.z > 0.2 and sim.motor.position.y < 1.0:
		pass


func _drive_combat(sim: LevelSim, frame: InputFrame) -> void:
	# Orbit the arena center at a radius that stays clear of the raised platforms.
	var pos: Vector3 = sim.motor.position
	var center := Vector3(0.0, 0.0, 0.0)
	var radial: Vector3 = pos - center
	radial.y = 0.0
	if radial.length_squared() < 0.01:
		radial = Vector3(0.0, 0.0, 1.0)
	radial = radial.normalized()
	var tangent: Vector3 = radial.cross(Vector3.UP)
	var radius_keep: float = 4.8
	var radius_correction: float = clampf(radius_keep - radial.length(), -1.5, 1.5) * 0.35
	var desired_world: Vector3 = tangent + radial * radius_correction
	# Add a gentle strafe wobble so projectiles aimed at a fixed point miss.
	desired_world += radial * sin(float(sim.tick_count) * 0.045) * 0.35
	desired_world.y = 0.0
	if desired_world.length_squared() > 0.0001:
		desired_world = desired_world.normalized()
		frame.move = Vector2(desired_world.dot(sim.motor.right()), desired_world.dot(sim.motor.forward())).limit_length(1.0)

	var target: EnemyAI = _nearest_target(sim)
	if target != null:
		frame.look = _aim_with_input(sim, target.body_center(), frame.look)
		var eye: Vector3 = sim.player_eye_position()
		var to_target: Vector3 = target.body_center() - eye
		var angle: float = Vector2(wrapf(atan2(-to_target.x, -to_target.z) - sim.motor.yaw, -PI, PI), 0.0).length()
		if angle < 0.10:
			frame.fire_pressed = false
			frame.fire_held = true
	else:
		# Keep the crosshair sweeping around the arena while waiting for spawns.
		frame.look = Vector2(0.0, 0.0)
		frame.fire_held = false

	# Parry incoming projectiles when they enter the window, otherwise use a dash to dodge.
	var parried_or_threatened: bool = false
	for projectile: Projectile in sim.projectiles.items:
		if not projectile.active or projectile.owner != "enemy":
			continue
		var dist: float = projectile.position.distance_to(sim.player_body_center())
		if dist < 3.4 and projectile.parryable:
			parried_or_threatened = true
			if sim.motor.parry_cooldown_left <= 0.0 and not sim.motor.can_parry():
				frame.parry_pressed = true
		elif dist < 2.0:
			parried_or_threatened = true
	if parried_or_threatened and sim.motor.parry_cooldown_left > 0.0 and sim.motor.dash_charges > 0 and not sim.motor.can_parry() and (sim.tick_count % 18 == 0):
		frame.dash_pressed = true
	# Jump occasionally to exercise air movement and avoid ground markers.
	if sim.motor.grounded and (sim.tick_count % 47 == 0):
		frame.jump_pressed = true


func _finish() -> void:
	if _failures.is_empty():
		print("PASS: M2 arena loop test (%d checks)" % _checks)
		quit(0)
	else:
		for failure: String in _failures:
			push_error("FAIL: %s" % failure)
			print("FAIL: %s" % failure)
		print("FAIL: M2 arena loop test (%d failures, %d checks)" % [_failures.size(), _checks])
		quit(1)
