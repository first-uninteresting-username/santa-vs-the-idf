extends SceneTree
## Headless M1 movement tests (docs/GAME_SPEC.md Sections 5, 15.2, 17.1, 18).
## Run with: godot --headless --path . --script res://tests/m1_movement_test.gd

const FIXED_DT: float = 1.0 / 60.0

var _tuning: MovementTuning
var _failures: PackedStringArray = []
var _checks: int = 0


func _initialize() -> void:
	_tuning = load("res://data/movement_tuning.tres") as MovementTuning
	if _tuning == null:
		push_error("FAIL: movement tuning resource failed to load")
		quit(1)
		return

	_test_tuning_and_settings()
	_test_ground_movement()
	_test_jump_and_gravity()
	_test_coyote_and_jump_buffer()
	_test_dash()
	_test_parry_timing()
	_test_camera_rig()
	_test_course_def_and_sim()
	_test_frame_rate_independence()
	_test_input_map_and_touch()
	_test_locale_keys()

	if _failures.is_empty():
		print("PASS: M1 movement tests (%d checks)" % _checks)
		quit(0)
	else:
		for failure: String in _failures:
			push_error("FAIL: %s" % failure)
			print("FAIL: %s" % failure)
		print("FAIL: M1 movement tests (%d failures, %d checks)" % [_failures.size(), _checks])
		quit(1)


func _ok(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func _close(actual: float, expected: float, message: String, epsilon: float = 0.0005) -> void:
	_ok(absf(actual - expected) <= epsilon, "%s (got %.6f, expected %.6f)" % [message, actual, expected])


func _close_vec(actual: Vector3, expected: Vector3, message: String, epsilon: float = 0.001) -> void:
	_ok(actual.distance_to(expected) <= epsilon, "%s (got %s, expected %s)" % [message, str(actual), str(expected)])


func _flat_world() -> CollisionWorld:
	var world := CollisionWorld.new()
	world.add_box(AABB(Vector3(-100.0, -1.0, -100.0), Vector3(200.0, 1.0, 200.0)))
	return world


func _settle(motor: PlayerMotor, world: CollisionWorld, max_ticks: int = 10) -> void:
	var frame := InputFrame.new()
	for i: int in max_ticks:
		motor.step(FIXED_DT, frame, world)
		if motor.grounded:
			return


func _zero_frame() -> InputFrame:
	return InputFrame.new()


func _test_tuning_and_settings() -> void:
	_ok(_tuning.validate().is_empty(), "movement tuning resource validates")
	_close(_tuning.run_speed, 8.0, "run_speed")
	_close(_tuning.ground_accel, 70.0, "ground_accel")
	_close(_tuning.air_accel, 22.0, "air_accel")
	_close(_tuning.jump_velocity, 7.5, "jump_velocity")
	_close(_tuning.gravity, 22.0, "gravity")
	_close(_tuning.terminal_fall_speed, 35.0, "terminal_fall_speed")
	_close(_tuning.coyote_time, 0.10, "coyote_time")
	_close(_tuning.jump_buffer_time, 0.10, "jump_buffer_time")
	_close(_tuning.dash_speed, 20.0, "dash_speed")
	_close(_tuning.dash_duration, 0.15, "dash_duration")
	_ok(_tuning.dash_max_charges == 2, "dash_max_charges is 2")
	_close(_tuning.dash_recharge_time, 1.0, "dash_recharge_time")
	_close(_tuning.dash_start_immunity, 0.10, "dash_start_immunity")
	_close(_tuning.parry_window, 0.18, "parry_window")
	_close(_tuning.parry_cooldown, 0.55, "parry_cooldown")
	_close(_tuning.melee_damage, 30.0, "melee_damage")
	_close(_tuning.parry_heal, 10.0, "parry_heal")
	_ok(_tuning.dash_max_charges == 2 and _tuning.air_dashes_per_airtime == 1, "one air dash per airtime")
	_close(_tuning.fov_default, 100.0, "fov_default")
	_close(_tuning.fov_min, 70.0, "fov_min")
	_close(_tuning.fov_max, 120.0, "fov_max")

	var settings := SettingsService.new()
	_close(settings.fov_horizontal, 100.0, "settings default horizontal FOV")
	settings.fov_horizontal = 200.0
	_close(settings.fov_horizontal, 120.0, "FOV clamps to 120")
	settings.fov_horizontal = 10.0
	_close(settings.fov_horizontal, 70.0, "FOV clamps to 70")
	settings.fov_horizontal = 100.0
	var aspect: float = 16.0 / 9.0
	var vfov: float = SettingsService.horizontal_to_vertical_fov(settings.fov_horizontal, aspect)
	var back: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(vfov) * 0.5) * aspect))
	_close(back, 100.0, "horizontal/vertical FOV round-trip", 0.001)


func _test_ground_movement() -> void:
	var world := _flat_world()
	var motor := PlayerMotor.new(_tuning, Vector3.ZERO, 0.0)
	_settle(motor, world)
	_ok(motor.grounded, "player settles on flat floor")

	var forward := InputFrame.new()
	forward.move = Vector2(0.0, 1.0)
	motor.step(FIXED_DT, forward, world)
	_close(motor.velocity.z, -70.0 / 60.0, "ground acceleration is 70 m/s^2", 0.002)

	for i: int in 20:
		motor.step(FIXED_DT, forward, world)
	_close(motor.velocity.z, -8.0, "ground run speed caps at 8 m/s", 0.001)
	_close(motor.velocity.x, 0.0, "forward input has no lateral drift", 0.001)

	motor.step(FIXED_DT, _zero_frame(), world)
	_close(motor.velocity.z, -8.0 + 70.0 / 60.0, "ground deceleration is 70 m/s^2", 0.002)

	# Strafe with yaw rotates the wish direction.
	var strafe_motor := PlayerMotor.new(_tuning, Vector3.ZERO, 0.0)
	_settle(strafe_motor, world)
	var strafe := InputFrame.new()
	strafe.move = Vector2(1.0, 0.0)
	strafe_motor.step(FIXED_DT, strafe, world)
	_close(strafe_motor.velocity.x, 70.0 / 60.0, "strafe right moves +X at yaw 0", 0.002)

	# Wall collision stops horizontal movement.
	var wall_world := _flat_world()
	wall_world.add_box(AABB(Vector3(-2.0, 0.0, -4.0), Vector3(4.0, 3.0, 0.5)))
	var wall_motor := PlayerMotor.new(_tuning, Vector3.ZERO, 0.0)
	_settle(wall_motor, wall_world)
	var hit_wall: bool = false
	for i: int in 120:
		wall_motor.step(FIXED_DT, forward, wall_world)
		if wall_motor.event_wall_hit:
			hit_wall = true
	_ok(hit_wall, "wall collision emits event_wall_hit")
	_ok(wall_motor.position.z >= -3.2, "player stops at wall (z=%.3f)" % wall_motor.position.z)
	_close(wall_motor.velocity.z, 0.0, "wall zeroes blocked velocity", 0.001)


func _test_jump_and_gravity() -> void:
	var world := _flat_world()
	var motor := PlayerMotor.new(_tuning, Vector3.ZERO, 0.0)
	_settle(motor, world)
	var jump := InputFrame.new()
	jump.jump_pressed = true
	motor.step(FIXED_DT, jump, world)
	_ok(motor.event_jumped, "jump input starts a jump")
	_close(motor.velocity.y, 7.5 - 22.0 / 60.0, "jump velocity is 7.5 m/s before gravity", 0.002)
	_ok(not motor.grounded, "player is airborne after jumping")

	# Air acceleration is 22 m/s^2 toward wish direction.
	var air_motor := PlayerMotor.new(_tuning, Vector3.ZERO, 0.0)
	_settle(air_motor, world)
	var air_input := InputFrame.new()
	air_input.jump_pressed = true
	air_input.move = Vector2(0.0, 1.0)
	air_motor.step(FIXED_DT, air_input, world)
	_close(air_motor.velocity.z, -22.0 / 60.0, "air acceleration is 22 m/s^2", 0.002)

	# Peak height and landing.
	var peak_y: float = motor.position.y
	var landed: bool = false
	for i: int in 90:
		motor.step(FIXED_DT, _zero_frame(), world)
		peak_y = maxf(peak_y, motor.position.y)
		if motor.event_landed:
			landed = true
			break
	_ok(landed, "jumped player lands again")
	_ok(peak_y > 1.15 and peak_y < 1.35, "jump apex is about 1.28 m (got %.3f)" % peak_y)

	# Terminal fall speed in an empty world.
	var sky_world := CollisionWorld.new()
	var falling := PlayerMotor.new(_tuning, Vector3(0.0, 200.0, 0.0), 0.0)
	for i: int in 120:
		falling.step(FIXED_DT, _zero_frame(), sky_world)
	_close(falling.velocity.y, -35.0, "terminal fall speed is 35 m/s", 0.001)
	_close(falling.health, _tuning.health_cap, "falling does not cause fall damage")

	# Falling below the reset plane respawns with full health.
	var pit_motor := PlayerMotor.new(_tuning, Vector3.ZERO, 0.0)
	pit_motor.health = 40.0
	var respawned: bool = false
	for i: int in 200:
		pit_motor.step(FIXED_DT, _zero_frame(), sky_world)
		if pit_motor.event_respawned:
			respawned = true
			break
	_ok(respawned, "falling out of the arena respawns the player")
	_close_vec(pit_motor.position, Vector3.ZERO, "respawn returns to spawn point")
	_close(pit_motor.health, _tuning.health_cap, "respawn clears non-damage health state")


func _test_coyote_and_jump_buffer() -> void:
	var world := CollisionWorld.new()
	world.add_box(AABB(Vector3(-5.0, -1.0, -2.0), Vector3(10.0, 1.0, 2.0)))
	var ledge_spawn := Vector3(0.0, 0.0, -1.0)
	var forward := InputFrame.new()
	forward.move = Vector2(0.0, 1.0)

	# Coyote jump shortly after walking off a ledge.
	var motor := PlayerMotor.new(_tuning, ledge_spawn, 0.0)
	_settle(motor, world)
	for i: int in 120:
		motor.step(FIXED_DT, forward, world)
		if not motor.grounded:
			break
	_ok(not motor.grounded, "player leaves ledge")
	for i: int in 3:
		motor.step(FIXED_DT, _zero_frame(), world)
	var late_jump := InputFrame.new()
	late_jump.jump_pressed = true
	motor.step(FIXED_DT, late_jump, world)
	_ok(motor.event_jumped, "coyote time allows a jump 0.05 s after leaving a ledge")

	# Too late for coyote.
	var late_motor := PlayerMotor.new(_tuning, ledge_spawn, 0.0)
	_settle(late_motor, world)
	for i: int in 120:
		late_motor.step(FIXED_DT, forward, world)
		if not late_motor.grounded:
			break
	for i: int in 10:
		late_motor.step(FIXED_DT, _zero_frame(), world)
	late_motor.step(FIXED_DT, late_jump, world)
	_ok(not late_motor.event_jumped, "coyote jump expires after 0.10 s")

	# Jump buffer: press just before landing and jump fires on landing.
	var flat := _flat_world()
	var buffer_motor := PlayerMotor.new(_tuning, Vector3(0.0, 0.1, 0.0), 0.0)
	var landed_tick: int = -1
	var jumped_tick: int = -1
	for i: int in 16:
		var frame := InputFrame.new()
		if i == 0:
			frame.jump_pressed = true
		buffer_motor.step(FIXED_DT, frame, flat)
		if buffer_motor.event_landed and landed_tick < 0:
			landed_tick = i
		if buffer_motor.event_jumped:
			jumped_tick = i
			break
	_ok(landed_tick >= 0, "buffered player touches ground")
	_ok(jumped_tick > landed_tick, "jump buffer fires on landing (landed %d, jumped %d)" % [landed_tick, jumped_tick])


func _test_dash() -> void:
	var world := _flat_world()
	var motor := PlayerMotor.new(_tuning, Vector3.ZERO, 0.0)
	_settle(motor, world)
	var forward := InputFrame.new()
	forward.move = Vector2(0.0, 1.0)
	var start_z: float = motor.position.z

	var dash := InputFrame.new()
	dash.move = Vector2(0.0, 1.0)
	dash.dash_pressed = true
	motor.step(FIXED_DT, dash, world)
	_ok(motor.event_dash_started, "dash starts on input")
	_ok(motor.dash_charges == 1, "dash consumes one charge")
	_close(motor.velocity.z, -20.0, "dash horizontal speed is 20 m/s", 0.001)
	_close(motor.invulnerability_left, 0.10, "dash grants 0.10 s immunity", 0.002)
	_close(motor.dash_time_left, 0.15, "dash lasts 0.15 s", 0.002)

	for i: int in 8:
		motor.step(FIXED_DT, _zero_frame(), world)
	_close(start_z - motor.position.z, 3.0, "dash covers 20 m/s * 0.15 s = 3 m", 0.01)
	_close(motor.velocity.z, -20.0, "dash speed holds for the full duration", 0.001)
	_ok(not motor.event_dash_ended, "dash still active at 0.15 s of motion")

	motor.step(FIXED_DT, _zero_frame(), world)
	_ok(motor.event_dash_ended, "dash ends after 0.15 s")
	_close(motor.invulnerability_left, 0.0, "dash immunity expires after 0.10 s", 0.001)

	# Recharge one charge per 1.0 s.
	for i: int in 50:
		motor.step(FIXED_DT, _zero_frame(), world)
	_ok(motor.dash_charges == 1, "dash charge not yet recharged before 1.0 s")
	motor.step(FIXED_DT, _zero_frame(), world)
	_ok(motor.dash_charges == 2, "dash charge recharges after 1.0 s")

	# One air dash per airtime.
	var air_motor := PlayerMotor.new(_tuning, Vector3.ZERO, 0.0)
	_settle(air_motor, world)
	var jump := InputFrame.new()
	jump.jump_pressed = true
	air_motor.step(FIXED_DT, jump, world)
	var air_dash := InputFrame.new()
	air_dash.move = Vector2(0.0, 1.0)
	air_dash.dash_pressed = true
	air_motor.step(FIXED_DT, air_dash, world)
	_ok(air_motor.event_dash_started, "first air dash starts")
	_ok(air_motor.air_dashes_used == 1, "air dash increments airtime count")
	_ok(air_motor.dash_charges == 1, "air dash consumes one charge")

	for i: int in 10:
		air_motor.step(FIXED_DT, _zero_frame(), world)
	_ok(not air_motor.grounded, "player still airborne before second air dash attempt")
	var second_dash := InputFrame.new()
	second_dash.move = Vector2(0.0, 1.0)
	second_dash.dash_pressed = true
	air_motor.step(FIXED_DT, second_dash, world)
	_ok(not air_motor.event_dash_started, "second air dash is rejected in the same airtime")
	_ok(air_motor.dash_charges == 1, "rejected air dash does not consume a charge")

	for i: int in 120:
		air_motor.step(FIXED_DT, _zero_frame(), world)
		if air_motor.grounded:
			break
	_ok(air_motor.grounded, "player lands after air dash")
	_ok(air_motor.air_dashes_used == 0, "landing resets air dash allowance")
	if air_motor.dash_charges > 0:
		air_motor.step(FIXED_DT, air_dash, world)
		_ok(air_motor.event_dash_started, "ground dash works after landing")


func _test_parry_timing() -> void:
	var world := _flat_world()
	var motor := PlayerMotor.new(_tuning, Vector3.ZERO, 0.0)
	_settle(motor, world)
	_ok(not motor.can_parry(), "parry inactive before input")
	_ok(not motor.register_parry_success(), "parry success is rejected outside the window")

	var parry := InputFrame.new()
	parry.parry_pressed = true
	motor.step(FIXED_DT, parry, world)
	_ok(motor.event_parry_started, "parry starts on input")
	_close(motor.parry_window_left, 0.18, "parry window is 0.18 s", 0.002)
	_close(motor.parry_cooldown_left, 0.55, "parry cooldown is 0.55 s", 0.002)
	_ok(motor.can_parry(), "parry is active during its window")

	for i: int in 10:
		motor.step(FIXED_DT, _zero_frame(), world)
	_ok(motor.can_parry(), "parry still active within 0.18 s")
	motor.step(FIXED_DT, _zero_frame(), world)
	_ok(not motor.can_parry(), "parry window closes after 0.18 s")
	_ok(motor.parry_cooldown_left > 0.0, "parry cooldown still running")

	for i: int in 19:
		motor.step(FIXED_DT, _zero_frame(), world)
	var early := InputFrame.new()
	early.parry_pressed = true
	motor.step(FIXED_DT, early, world)
	_ok(motor.event_parry_denied, "parry press inside cooldown is denied")
	_ok(not motor.event_parry_started, "parry does not restart inside cooldown")
	_ok(not motor.can_parry(), "denied parry has no active window")

	for i: int in 3:
		motor.step(FIXED_DT, _zero_frame(), world)
	motor.step(FIXED_DT, early, world)
	_ok(motor.event_parry_started, "parry available again after 0.55 s cooldown")

	# Successful parry: refunds a dash charge, heals 10, consumes the window.
	var success_motor := PlayerMotor.new(_tuning, Vector3.ZERO, 0.0)
	_settle(success_motor, world)
	var dash := InputFrame.new()
	dash.move = Vector2(0.0, 1.0)
	dash.dash_pressed = true
	success_motor.step(FIXED_DT, dash, world)
	_ok(success_motor.dash_charges == 1, "dash charge spent before parry test")
	for i: int in 10:
		success_motor.step(FIXED_DT, _zero_frame(), world)
	success_motor.health = 85.0
	success_motor.step(FIXED_DT, parry, world)
	_ok(success_motor.register_parry_success(), "parry success accepted during active window")
	_ok(success_motor.event_parry_succeeded, "parry success emits event")
	_ok(success_motor.dash_charges == 2, "parry success refunds one dash charge")
	_close(success_motor.health, 95.0, "parry success heals 10 health", 0.001)
	_ok(not success_motor.can_parry(), "parry success consumes the active window")
	_ok(not success_motor.register_parry_success(), "second parry success in the same window is rejected")
	success_motor.health = 98.0
	success_motor.step(FIXED_DT, InputFrame.new(), world)
	# Cooldown prevents a fresh window here, so healing stays clamped until next parry.
	_close(success_motor.health, 98.0, "parry heal does not happen without a successful parry")


func _test_camera_rig() -> void:
	var cam_on := CameraRig.new()
	cam_on.settings = SettingsService.new()
	for i: int in 12:
		cam_on.update_view(Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, 8.0, true, 0.0, FIXED_DT)
	_ok(absf(cam_on.position.y - cam_on.eye_height) > 0.0001, "head bob offsets camera when enabled")

	var cam_off := CameraRig.new()
	cam_off.settings = SettingsService.new()
	cam_off.settings.head_bob_enabled = false
	for i: int in 12:
		cam_off.update_view(Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, 8.0, true, 0.0, FIXED_DT)
	_close(cam_off.position.y, cam_off.eye_height, "head bob off leaves camera steady", 0.0001)

	var cam_dash := CameraRig.new()
	cam_dash.settings = SettingsService.new()
	cam_dash.settings.head_bob_enabled = false
	cam_dash.settings.landing_dip_enabled = false
	cam_dash.on_dash_started()
	cam_dash.update_view(Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, 0.0, false, 0.0, FIXED_DT)
	_ok(absf(cam_dash.rotation.x) > 0.001, "dash kick rotates camera when enabled")

	var cam_dash_off := CameraRig.new()
	cam_dash_off.settings = SettingsService.new()
	cam_dash_off.settings.head_bob_enabled = false
	cam_dash_off.settings.dash_kick_enabled = false
	cam_dash_off.settings.landing_dip_enabled = false
	cam_dash_off.on_dash_started()
	cam_dash_off.update_view(Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, 0.0, false, 0.0, FIXED_DT)
	_close(cam_dash_off.rotation.x, 0.0, "dash kick off does not rotate camera", 0.0001)

	var cam_dip := CameraRig.new()
	cam_dip.settings = SettingsService.new()
	cam_dip.settings.head_bob_enabled = false
	cam_dip.settings.dash_kick_enabled = false
	cam_dip.on_landed(14.0)
	cam_dip.update_view(Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, 0.0, true, 0.0, FIXED_DT)
	_ok(cam_dip.position.y < cam_dip.eye_height - 0.0001, "landing dip lowers camera when enabled")

	var cam_dip_off := CameraRig.new()
	cam_dip_off.settings = SettingsService.new()
	cam_dip_off.settings.head_bob_enabled = false
	cam_dip_off.settings.dash_kick_enabled = false
	cam_dip_off.settings.landing_dip_enabled = false
	cam_dip_off.on_landed(14.0)
	cam_dip_off.update_view(Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, 0.0, true, 0.0, FIXED_DT)
	_close(cam_dip_off.position.y, cam_dip_off.eye_height, "landing dip off does not lower camera", 0.0001)

	# FOV conversion reaches the camera.
	var cam_fov := CameraRig.new()
	cam_fov.settings = SettingsService.new()
	cam_fov.settings.fov_horizontal = 120.0
	cam_fov.update_view(Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, 0.0, false, 0.0, FIXED_DT)
	_close(cam_fov.fov, SettingsService.horizontal_to_vertical_fov(120.0, 16.0 / 9.0), "camera FOV follows horizontal FOV setting", 0.01)

	for cam: CameraRig in [cam_on, cam_off, cam_dash, cam_dash_off, cam_dip, cam_dip_off, cam_fov]:
		cam.free()


func _test_course_def_and_sim() -> void:
	var def := CourseDef.load_from_file("res://data/movement_course.json")
	_ok(def.is_valid(), "movement course definition validates (%s)" % "; ".join(def.errors))
	if not def.is_valid():
		return
	_ok(def.id == "M1_MOVEMENT_COURSE", "course id")
	_ok(def.boxes.size() == 6, "course has 6 greybox boxes")
	_ok(def.gate_index >= 0, "gate box resolves")
	_ok(not def.labels.is_empty(), "course labels defined")

	var sim := MovementCourseSim.new(def, _tuning)
	_ok(sim.world.is_solid(def.gate_index), "gate starts solid")
	_ok(not sim.gate_open and not sim.complete, "course starts open/not complete")
	_close_vec(sim.motor.position, def.spawn_position, "course starts player at spawn")

	# The parry orb stays dormant until the player enters the parry arena.
	for i: int in 120:
		sim.step(FIXED_DT, _zero_frame())
	_ok(sim.orb_fired_count == 0, "orb does not fire while player is outside the parry arena")

	# A ground dash from spawn stays on the widened start platform.
	sim.restart()
	_settle(sim.motor, sim.world)
	var sidestep := InputFrame.new()
	sidestep.move = Vector2(1.0, 0.0)
	sidestep.dash_pressed = true
	sim.step(FIXED_DT, sidestep)
	var fell_and_respawned: bool = false
	for i: int in 90:
		sim.step(FIXED_DT, _zero_frame())
		if sim.motor.event_respawned:
			fell_and_respawned = true
	_ok(not fell_and_respawned, "sideways dash from spawn does not fall off the start platform")
	_ok(sim.motor.grounded, "player stays grounded after start-platform dash")
	_ok(absf(sim.motor.position.x) < 6.6, "start platform contains the dash rollout (x=%.2f)" % sim.motor.position.x)

	# Exit cannot complete while the gate is closed.
	sim.motor.position = Vector3(0.0, 0.1, -45.5)
	sim.step(FIXED_DT, _zero_frame())
	_ok(not sim.complete, "exit does not complete while gate is closed")
	_ok(not sim.event_course_completed, "no completion event while gate is closed")

	# Parry training orb: impossible without parry, opens the gate when parried back at the crystal.
	sim.restart()
	sim.motor.position = Vector3(0.0, 0.0, -33.0)
	sim.motor.velocity = Vector3.ZERO
	sim.motor.grounded = false
	var guard: int = 0
	while sim.orb_fired_count == 0 and guard < 120:
		sim.step(FIXED_DT, _zero_frame())
		guard += 1
	_ok(sim.orb_fired_count == 1, "orb fires after initial delay")
	_ok(sim.orb_active, "orb is active after firing")
	_ok(sim.orb_velocity.z > 0.0, "orb is launched toward the player")
	sim.step(FIXED_DT, _zero_frame())
	_ok(sim.orb_active, "orb stays active after spawn tick")
	_ok(sim.orb_position.z > def.emitter_position.z, "orb travels toward the player")

	var aimed_and_parried: bool = false
	guard = 0
	while sim.orb_active and not sim.orb_reflected and guard < 300:
		var next_pos: Vector3 = sim.orb_position + sim.orb_velocity * FIXED_DT
		var body_center: Vector3 = sim.motor.position + Vector3(0.0, _tuning.player_height * 0.55, 0.0)
		if next_pos.distance_to(body_center) <= def.orb_player_reach + def.orb_radius + 0.05:
			sim.motor.aim_at(def.emitter_position)
			var parry_frame := InputFrame.new()
			parry_frame.parry_pressed = true
			sim.step(FIXED_DT, parry_frame)
			aimed_and_parried = true
			break
		sim.step(FIXED_DT, _zero_frame())
		guard += 1
	_ok(aimed_and_parried, "orb reaches parry range")
	_ok(sim.orb_reflected, "parry reflects the orb")
	_ok(sim.event_parry_success, "parry success event fires on orb parry")
	_ok(sim.motor.parry_window_left == 0.0, "orb parry consumes the parry window")
	_ok(sim.motor.dash_charges == _tuning.dash_max_charges, "orb parry refunds dash charge to cap")

	var gate_opened_event: bool = false
	guard = 0
	while not sim.gate_open and guard < 120:
		sim.step(FIXED_DT, _zero_frame())
		if sim.event_gate_opened:
			gate_opened_event = true
		guard += 1
	_ok(sim.gate_open, "reflected orb opens the gate")
	_ok(gate_opened_event, "gate opened event fires")
	_ok(not sim.world.is_solid(def.gate_index), "open gate no longer collides")
	_ok(not sim.complete, "gate open alone does not complete the course")

	sim.motor.position = Vector3(0.0, 0.1, -45.5)
	sim.motor.velocity = Vector3.ZERO
	sim.step(FIXED_DT, _zero_frame())
	_ok(sim.complete, "reaching the exit with the gate open completes the course")
	_ok(sim.event_course_completed, "course completion event fires")

	sim.restart()
	_ok(not sim.gate_open and not sim.complete, "restart resets gate and completion")
	_ok(sim.world.is_solid(def.gate_index), "restart restores gate collision")
	_close_vec(sim.motor.position, def.spawn_position, "restart returns player to spawn")
	_ok(sim.motor.dash_charges == _tuning.dash_max_charges, "restart refills dash charges")
	_ok(sim.orb_fired_count == 0, "restart resets orb counter")

	# Missing parry: orb is blocked without opening the gate or damaging health.
	sim.restart()
	sim.motor.position = Vector3(0.0, 0.0, -33.0)
	sim.motor.velocity = Vector3.ZERO
	var health_before: float = sim.motor.health
	var hit_seen: bool = false
	guard = 0
	while not hit_seen and guard < 400:
		sim.step(FIXED_DT, _zero_frame())
		if sim.event_player_hit:
			hit_seen = true
		guard += 1
	_ok(hit_seen, "unparried orb reaches the player")
	_ok(not sim.gate_open, "unparried orb does not open the gate")
	_ok(not sim.orb_active, "unparried orb deactivates")
	_close(sim.motor.health, health_before, "M1 orb has no health damage", 0.001)

	# Dash-start immunity: dashing through the orb avoids the hit.
	sim.restart()
	sim.motor.position = Vector3(0.0, 0.0, -33.0)
	sim.motor.velocity = Vector3.ZERO
	sim.motor.grounded = false
	var dash_hit_seen: bool = false
	var immune_overlap_seen: bool = false
	var dashed_through: bool = false
	for i: int in 180:
		var frame := _zero_frame()
		var body_center: Vector3 = sim.motor.position + Vector3(0.0, _tuning.player_height * 0.55, 0.0)
		var hit_reach: float = _tuning.player_radius + def.orb_radius
		if sim.orb_active and not sim.orb_reflected and not dashed_through and body_center.distance_to(sim.orb_position) <= 2.5:
			frame.move = Vector2(0.0, 1.0)
			frame.dash_pressed = true
			dashed_through = true
		sim.step(FIXED_DT, frame)
		if dashed_through and sim.orb_active and not sim.orb_reflected and sim.motor.invulnerability_left > 0.0:
			body_center = sim.motor.position + Vector3(0.0, _tuning.player_height * 0.55, 0.0)
			if body_center.distance_to(sim.orb_position) <= hit_reach:
				immune_overlap_seen = true
		if sim.event_player_hit:
			dash_hit_seen = true
	_ok(dashed_through, "dash immunity test reaches the orb")
	_ok(immune_overlap_seen, "dash moves the player through the orb while immune")
	_ok(not dash_hit_seen, "dash-start immunity prevents the orb hit")
	_ok(not sim.gate_open, "dodging the orb does not open the gate")

	# Debug skip completes the course on the next tick.
	sim.restart()
	sim.debug_skip_arena()
	sim.step(FIXED_DT, _zero_frame())
	_ok(sim.gate_open and sim.complete, "debug skip opens gate and completes course")

	# Broken data is rejected.
	var bad_path := "user://m1_bad_course.json"
	var bad_file := FileAccess.open(bad_path, FileAccess.WRITE)
	_ok(bad_file != null, "can write bad course fixture")
	if bad_file != null:
		bad_file.store_string("{\"schema_version\": 99, \"id\": \"BAD\", \"boxes\": []}")
		bad_file.close()
		var bad_def := CourseDef.load_from_file(bad_path)
		_ok(not bad_def.is_valid(), "invalid course definition fails validation")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(bad_path))


func _sequence_frames() -> Array[InputFrame]:
	var frames: Array[InputFrame] = []
	for i: int in 180:
		var frame := InputFrame.new()
		if i >= 2 and i < 50:
			frame.move = Vector2(0.0, 1.0)
		if i == 50:
			frame.jump_pressed = true
			frame.move = Vector2(0.0, 1.0)
		if i >= 51 and i < 75:
			frame.move = Vector2(0.4, 1.0).normalized()
		if i == 60:
			frame.dash_pressed = true
		if i >= 80 and i < 100:
			frame.move = Vector2(-1.0, 0.2).normalized()
		if i == 110:
			frame.jump_pressed = true
		if i == 120:
			frame.parry_pressed = true
		if i == 140:
			frame.look = Vector2(0.05, -0.02)
		if i == 150:
			frame.dash_pressed = true
			frame.move = Vector2(0.0, 1.0)
		frames.append(frame)
	return frames


func _sequence_world() -> CollisionWorld:
	var world := _flat_world()
	world.add_box(AABB(Vector3(-2.0, 0.0, -8.0), Vector3(4.0, 3.0, 0.5)))
	world.add_box(AABB(Vector3(3.0, 0.0, -4.0), Vector3(1.0, 1.0, 4.0)))
	return world


func _run_direct(frames: Array[InputFrame]) -> Dictionary:
	var motor := PlayerMotor.new(_tuning, Vector3(0.0, 0.05, 0.0), 0.0)
	var world := _sequence_world()
	var tick_count: int = 0
	for frame: InputFrame in frames:
		motor.step(FIXED_DT, frame, world)
		tick_count += 1
	return {
		"pos": motor.position,
		"vel": motor.velocity,
		"yaw": motor.yaw,
		"pitch": motor.pitch,
		"dash_charges": motor.dash_charges,
		"grounded": motor.grounded,
		"ticks": tick_count,
	}


func _run_at_render_fps(frames: Array[InputFrame], render_fps: int) -> Dictionary:
	var motor := PlayerMotor.new(_tuning, Vector3(0.0, 0.05, 0.0), 0.0)
	var world := _sequence_world()
	var accumulator: float = 0.0
	var render_dt: float = 1.0 / float(render_fps)
	var tick: int = 0
	var guard: int = 0
	while tick < frames.size() and guard < 100000:
		guard += 1
		accumulator += render_dt
		while accumulator >= FIXED_DT - 0.000000001 and tick < frames.size():
			motor.step(FIXED_DT, frames[tick], world)
			accumulator -= FIXED_DT
			tick += 1
	return {
		"pos": motor.position,
		"vel": motor.velocity,
		"yaw": motor.yaw,
		"pitch": motor.pitch,
		"dash_charges": motor.dash_charges,
		"grounded": motor.grounded,
		"ticks": tick,
	}


func _test_frame_rate_independence() -> void:
	_ok(int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 0)) == 60, "project physics tick is 60 Hz")
	var frames: Array[InputFrame] = _sequence_frames()
	var direct := _run_direct(frames)
	for fps: int in [30, 60, 144]:
		var stepped := _run_at_render_fps(frames, fps)
		_ok(int(stepped["ticks"]) == frames.size(), "%d fps render loop runs every fixed tick" % fps)
		_close_vec(stepped["pos"], direct["pos"], "%d fps final position matches 60 Hz sim" % fps, 0.00001)
		_close_vec(stepped["vel"], direct["vel"], "%d fps final velocity matches 60 Hz sim" % fps, 0.00001)
		_close(float(stepped["yaw"]), float(direct["yaw"]), "%d fps yaw matches" % fps, 0.000001)
		_close(float(stepped["pitch"]), float(direct["pitch"]), "%d fps pitch matches" % fps, 0.000001)
		_ok(int(stepped["dash_charges"]) == int(direct["dash_charges"]), "%d fps dash charges match" % fps)
		_ok(bool(stepped["grounded"]) == bool(direct["grounded"]), "%d fps grounded state matches" % fps)


func _test_input_map_and_touch() -> void:
	var actions: Array[String] = [
		"move_forward", "move_back", "move_left", "move_right",
		"jump", "dash", "parry", "restart_course",
	]
	for action: String in actions:
		_ok(InputMap.has_action(action), "input action exists: %s" % action)
		var has_keyboard: bool = false
		var has_gamepad: bool = false
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey or event is InputEventMouseButton:
				has_keyboard = true
			if event is InputEventJoypadButton or event is InputEventJoypadMotion:
				has_gamepad = true
		_ok(has_keyboard, "keyboard/mouse binding exists: %s" % action)
		_ok(has_gamepad, "gamepad binding exists: %s" % action)

	# Touch input feeds the same InputFrame path.
	var service := InputService.new()
	var device_events: Array[StringName] = []
	service.device_changed.connect(func(device: StringName) -> void: device_events.append(device))
	service.set_touch_move(Vector2(0.0, 1.0))
	service.press_touch_jump()
	service.press_touch_dash()
	service.press_touch_parry()
	service.add_touch_look(Vector2(10.0, 0.0))
	var frame: InputFrame = service.sample(FIXED_DT)
	_close(frame.move.y, 1.0, "touch stick drives forward movement", 0.001)
	_ok(frame.jump_pressed and frame.jump_held, "touch jump button sets pressed and held")
	_ok(frame.dash_pressed, "touch dash button sets dash pressed")
	_ok(frame.parry_pressed, "touch parry button sets parry pressed")
	_close(frame.look.x, -10.0 * InputService.TOUCH_LOOK_RADIANS_PER_PIXEL, "touch look drag turns right", 0.0001)
	_ok(service.last_device == InputService.DEVICE_TOUCH, "touch input switches last device")
	_ok(device_events.size() >= 1, "touch device change emits signal")

	var frame2: InputFrame = service.sample(FIXED_DT)
	_ok(not frame2.jump_pressed, "touch jump_pressed clears after one tick")
	_ok(frame2.jump_held, "touch jump_held stays while finger is down")
	_ok(not frame2.dash_pressed and not frame2.parry_pressed, "touch buttons clear after one tick")
	service.set_touch_jump_held(false)
	var frame3: InputFrame = service.sample(FIXED_DT)
	_ok(not frame3.jump_held, "touch jump release clears held")
	service.free()


func _test_locale_keys() -> void:
	var keys: Array[String] = [
		"UI_TITLE", "UI_SUBTITLE", "UI_PLAY", "UI_CONTROLS_HINT", "UI_MENU_FOOTER",
		"UI_COURSE_TITLE", "UI_HUD_HINT", "UI_HUD_DASH", "UI_HUD_PARRY",
		"UI_HUD_READY", "UI_HUD_ACTIVE", "UI_HUD_COOLDOWN", "UI_HUD_MOUSE_CAPTURE",
		"UI_HUD_HIT", "UI_DEVICE", "UI_DEVICE_KBM", "UI_DEVICE_GAMEPAD", "UI_DEVICE_TOUCH",
		"UI_COURSE_COMPLETE", "UI_COURSE_COMPLETE_HINT", "UI_COURSE_GATE_OPEN",
		"UI_COURSE_LOAD_ERROR", "UI_TOUCH_MOVE", "UI_TOUCH_LOOK", "UI_TOUCH_JUMP",
		"UI_TOUCH_DASH", "UI_TOUCH_PARRY", "UI_TOUCH_RESTART", "UI_TOUCH_MENU",
		"UI_COURSE_LABEL_JUMP", "UI_COURSE_LABEL_STEP",
		"UI_COURSE_LABEL_DASH", "UI_COURSE_LABEL_PARRY", "UI_COURSE_LABEL_EXIT",
		"UI_DEBUG_TITLE", "UI_DEBUG_HINT",
	]
	for key: String in keys:
		var translated: String = tr(key)
		_ok(not translated.is_empty() and translated != key, "locale key resolves: %s" % key)
