class_name MovementCourseSim
extends RefCounted
## Greybox movement course simulation: player motor, parry training orb, gate, and exit.
## Deterministic fixed-tick logic with no presentation dependencies.

var def: CourseDef
var tuning: MovementTuning
var world: CollisionWorld
var motor: PlayerMotor

var tick_count: int = 0
var orb_active: bool = false
var orb_reflected: bool = false
var orb_position: Vector3 = Vector3.ZERO
var orb_velocity: Vector3 = Vector3.ZERO
var orb_flight_time: float = 0.0
var fire_timer: float = 0.0
var orb_fired_count: int = 0
var gate_open: bool = false
var complete: bool = false

# One-tick events (reset at the start of every step)
var event_parry_success: bool = false
var event_player_hit: bool = false
var event_gate_opened: bool = false
var event_course_completed: bool = false
var event_orb_fired: bool = false
var event_orb_despawned: bool = false


func _init(p_def: CourseDef, p_tuning: MovementTuning) -> void:
	def = p_def
	tuning = p_tuning
	world = CollisionWorld.new()
	for box: CourseDef.BoxDef in def.boxes:
		world.add_box(box.aabb)
	world.gate_index = def.gate_index
	motor = PlayerMotor.new(tuning, def.spawn_position, def.spawn_yaw)
	restart()


func restart() -> void:
	world.set_gate_open(false)
	gate_open = false
	complete = false
	orb_active = false
	orb_reflected = false
	orb_position = def.emitter_position
	orb_velocity = Vector3.ZERO
	orb_flight_time = 0.0
	orb_fired_count = 0
	fire_timer = def.orb_fire_delay
	motor.respawn()
	tick_count = 0
	_clear_events()


func step(delta: float, input: InputFrame) -> void:
	_clear_events()
	tick_count += 1
	motor.step(delta, input, world)
	_update_orb(delta)
	if motor.event_parry_succeeded:
		event_parry_success = true
	_check_exit()


## Debug helper: open the gate and move the player to the exit.
func debug_skip_arena() -> void:
	gate_open = true
	world.set_gate_open(true)
	orb_active = false
	orb_reflected = false
	motor.position = Vector3(
		(def.exit_min.x + def.exit_max.x) * 0.5,
		def.exit_min.y + 0.1,
		(def.exit_min.z + def.exit_max.z) * 0.5
	)
	motor.velocity = Vector3.ZERO


func _clear_events() -> void:
	event_parry_success = false
	event_player_hit = false
	event_gate_opened = false
	event_course_completed = false
	event_orb_fired = false
	event_orb_despawned = false


func _update_orb(delta: float) -> void:
	if gate_open:
		return
	if not orb_active:
		if not _player_in_orb_arena():
			fire_timer = def.orb_fire_delay
			return
		fire_timer -= delta
		if fire_timer <= 0.0:
			_fire_orb()
		return

	orb_flight_time += delta
	orb_position += orb_velocity * delta

	if not orb_reflected:
		if world.sphere_hits_solid(orb_position, def.orb_radius):
			_deactivate_orb(def.orb_fire_interval * 0.5)
			return
		var body_center: Vector3 = motor.position + Vector3(0.0, tuning.player_height * 0.55, 0.0)
		var orb_distance: float = orb_position.distance_to(body_center)
		var parry_reach: float = def.orb_player_reach + def.orb_radius
		var hit_reach: float = tuning.player_radius + def.orb_radius
		if orb_distance <= parry_reach and motor.can_parry():
			motor.register_parry_success()
			orb_reflected = true
			orb_velocity = motor.aim_direction() * def.orb_reflect_speed
			orb_flight_time = 0.0
			orb_position += orb_velocity * delta
			return
		if orb_distance <= hit_reach:
			if motor.invulnerability_left > 0.0:
				return
			_deactivate_orb(def.orb_fire_interval * 0.5)
			event_player_hit = true
			return
		if orb_flight_time >= def.orb_max_flight:
			_deactivate_orb(def.orb_fire_interval * 0.5)
		return

	# Reflected orb: aim at the emitter crystal to open the gate.
	if orb_position.distance_to(def.emitter_position) <= def.orb_target_radius:
		gate_open = true
		world.set_gate_open(true)
		orb_active = false
		orb_reflected = false
		event_gate_opened = true
		return
	if world.sphere_hits_solid(orb_position, def.orb_radius) or orb_flight_time >= def.orb_max_flight or orb_position.y < def.exit_min.y - 5.0:
		_deactivate_orb(def.orb_fire_interval * 0.5)


func _player_in_orb_arena() -> bool:
	var region := AABB(def.orb_arena_min, def.orb_arena_max - def.orb_arena_min)
	var body_center: Vector3 = motor.position + Vector3(0.0, tuning.player_height * 0.55, 0.0)
	return region.has_point(body_center)


func _fire_orb() -> void:
	var body_center: Vector3 = motor.position + Vector3(0.0, tuning.player_height * 0.55, 0.0)
	var direction: Vector3 = body_center - def.emitter_position
	if direction.length_squared() < 0.000001:
		direction = Vector3(0.0, 0.0, 1.0)
	direction = direction.normalized()
	orb_position = def.emitter_position
	orb_velocity = direction * def.orb_speed
	orb_reflected = false
	orb_active = true
	orb_flight_time = 0.0
	orb_fired_count += 1
	event_orb_fired = true


func _deactivate_orb(delay: float) -> void:
	orb_active = false
	orb_reflected = false
	orb_velocity = Vector3.ZERO
	orb_flight_time = 0.0
	fire_timer = maxf(delay, 0.1)
	event_orb_despawned = true


func _check_exit() -> void:
	if complete or not gate_open:
		return
	var region := AABB(def.exit_min, def.exit_max - def.exit_min)
	var body_center: Vector3 = motor.position + Vector3(0.0, tuning.player_height * 0.5, 0.0)
	if region.has_point(body_center):
		complete = true
		event_course_completed = true
