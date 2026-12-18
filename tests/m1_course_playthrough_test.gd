extends SceneTree
## Headless end-to-end M1 course playthrough using only InputFrame commands.
## Verifies the greybox course is traversable from spawn through the exit without
## teleporting or mutating simulation state.
## Run with: godot --headless --path . --script res://tests/m1_course_playthrough_test.gd

const FIXED_DT: float = 1.0 / 60.0
const MAX_TICKS: int = 60 * 45
const MAX_LOOK_PER_TICK: float = 0.35

var _tuning: MovementTuning
var _failures: PackedStringArray = []
var _checks: int = 0


func _initialize() -> void:
	_tuning = load("res://data/movement_tuning.tres") as MovementTuning
	if _tuning == null:
		push_error("FAIL: movement tuning resource failed to load")
		quit(1)
		return
	_test_full_course_playthrough()
	if _failures.is_empty():
		print("PASS: M1 course playthrough test (%d checks)" % _checks)
		quit(0)
	else:
		for failure: String in _failures:
			push_error("FAIL: %s" % failure)
			print("FAIL: %s" % failure)
		print("FAIL: M1 course playthrough test (%d failures, %d checks)" % [_failures.size(), _checks])
		quit(1)


func _ok(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func _test_full_course_playthrough() -> void:
	var def := CourseDef.load_from_file("res://data/movement_course.json")
	_ok(def.is_valid(), "course definition validates for playthrough (%s)" % "; ".join(def.errors))
	if not def.is_valid():
		return

	var sim := MovementCourseSim.new(def, _tuning)
	var stage: int = 0
	var jump_events: int = 0
	var dash_events: int = 0
	var orb_fired_seen: bool = false
	var parry_seen: bool = false
	var gate_opened_seen: bool = false
	var hit_seen: bool = false
	var max_ticks_reached: bool = true
	var completed_tick: int = -1

	for tick: int in MAX_TICKS:
		var frame := _bot_frame(sim, def, stage)
		stage = _advance_stage(sim, stage, frame)
		sim.step(FIXED_DT, frame)
		if sim.motor.event_jumped:
			jump_events += 1
		if sim.motor.event_dash_started:
			dash_events += 1
		if sim.event_orb_fired:
			orb_fired_seen = true
		if sim.event_parry_success:
			parry_seen = true
		if sim.event_gate_opened:
			gate_opened_seen = true
		if sim.event_player_hit:
			hit_seen = true
		if sim.complete:
			completed_tick = tick
			max_ticks_reached = false
			break

	_ok(not max_ticks_reached, "bot completes the course within %d s (stage=%d pos=%s)" % [MAX_TICKS / 60, stage, str(sim.motor.position)])
	_ok(jump_events >= 3, "playthrough uses at least 3 jumps (got %d)" % jump_events)
	_ok(dash_events >= 1, "playthrough uses at least 1 air dash (got %d)" % dash_events)
	_ok(orb_fired_seen, "playthrough triggers the training orb")
	_ok(parry_seen, "playthrough parries the training orb")
	_ok(not hit_seen, "playthrough takes no unparried orb hits")
	_ok(gate_opened_seen, "playthrough opens the exit gate with the reflected orb")
	_ok(sim.complete and completed_tick >= 0, "playthrough reaches the exit and completes the course")
	_ok(sim.orb_fired_count == 1, "playthrough needs exactly one orb (got %d)" % sim.orb_fired_count)


func _advance_stage(sim: MovementCourseSim, stage: int, frame: InputFrame) -> int:
	match stage:
		0:
			if frame.jump_pressed:
				return 1
		1:
			if sim.motor.grounded and sim.motor.position.z < -7.5:
				return 2
		2:
			if frame.jump_pressed:
				return 3
		3:
			if sim.motor.grounded and sim.motor.position.y > 0.8:
				return 4
		4:
			if frame.jump_pressed:
				return 5
		5:
			if frame.dash_pressed:
				return 6
		6:
			if sim.motor.grounded and sim.motor.position.z < -26.5:
				return 7
		7:
			if sim.orb_active:
				return 8
		8:
			if sim.orb_reflected or sim.gate_open:
				return 9
		9:
			if sim.gate_open:
				return 10
	return stage


func _bot_frame(sim: MovementCourseSim, def: CourseDef, stage: int) -> InputFrame:
	var frame := InputFrame.new()
	var motor: PlayerMotor = sim.motor
	var pos: Vector3 = motor.position

	match stage:
		0:
			frame.move = Vector2(0.0, 1.0)
			if motor.grounded and pos.z <= -3.55:
				frame.jump_pressed = true
		1:
			frame.move = Vector2(0.0, 1.0)
		2:
			frame.move = Vector2(0.0, 1.0)
			if motor.grounded and pos.z <= -12.9:
				frame.jump_pressed = true
		3:
			frame.move = Vector2(0.0, 1.0)
		4:
			frame.move = Vector2(0.0, 1.0)
			if motor.grounded and pos.z <= -19.0:
				frame.jump_pressed = true
		5:
			frame.move = Vector2(0.0, 1.0)
			if not motor.grounded and pos.z <= -20.0 and motor.dash_charges > 0:
				frame.dash_pressed = true
		6:
			frame.move = Vector2(0.0, 1.0)
		7:
			if pos.z > -35.0:
				frame.move = Vector2(0.0, 1.0)
			else:
				_aim_at(frame, motor, def.emitter_position)
		8:
			_aim_at(frame, motor, def.emitter_position)
			var body_center: Vector3 = pos + Vector3(0.0, _tuning.player_height * 0.55, 0.0)
			if sim.orb_active and body_center.distance_to(sim.orb_position) <= def.orb_player_reach + def.orb_radius + 0.4:
				frame.parry_pressed = true
		9:
			_aim_at(frame, motor, def.emitter_position)
		10:
			frame.move = Vector2(0.0, 1.0)
	return frame


func _aim_at(frame: InputFrame, motor: PlayerMotor, target: Vector3) -> void:
	var eye: Vector3 = motor.position + Vector3(0.0, _tuning.player_height * 0.55, 0.0)
	var d: Vector3 = target - eye
	if d.length_squared() < 0.000001:
		return
	var want_yaw: float = atan2(-d.x, -d.z)
	var want_pitch: float = clampf(asin(d.normalized().y), -PlayerMotor.PITCH_LIMIT, PlayerMotor.PITCH_LIMIT)
	var yaw_delta: float = wrapf(want_yaw - motor.yaw, -PI, PI)
	var pitch_delta: float = want_pitch - motor.pitch
	frame.look = Vector2(
		clampf(yaw_delta, -MAX_LOOK_PER_TICK, MAX_LOOK_PER_TICK),
		clampf(pitch_delta, -MAX_LOOK_PER_TICK, MAX_LOOK_PER_TICK)
	)
