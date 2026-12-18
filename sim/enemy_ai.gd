class_name EnemyAI
extends RefCounted
## Fixed-tick enemy and boss logic (docs/GAME_SPEC.md Section 9).
## State machine: spawn -> engage -> telegraph -> attack -> recover -> stagger -> dead.
## Bosses use the same states; phase transitions occur during recover with invulnerability <= 3 s.

const STATE_SPAWN: StringName = &"spawn"
const STATE_ENGAGE: StringName = &"engage"
const STATE_TELEGRAPH: StringName = &"telegraph"
const STATE_ATTACK: StringName = &"attack"
const STATE_RECOVER: StringName = &"recover"
const STATE_STAGGER: StringName = &"stagger"
const STATE_DEAD: StringName = &"dead"

const SPAWN_TIME: float = 0.6
const BOSS_SPAWN_TIME: float = 1.0
const PARRY_STAGGER_TIME: float = 1.1
const HEAVY_STAGGER_TIME: float = 1.2
const WEAK_POINT_EXPOSE_TIME: float = 3.5
const POUNCE_ATTACK_TIME: float = 0.35
const ENEMY_CONTACT_RADIUS_EXTRA: float = 0.25
const IRON_DOME_GAP_HALF_ANGLE: float = 0.55
const IRON_DOME_ROTATION_SPEED: float = 0.85

var uid: int = -1
var def: EnemyDef = null
var position: Vector3 = Vector3.ZERO
var home_position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var knockback_velocity: Vector3 = Vector3.ZERO
var facing_dir: Vector3 = Vector3.FORWARD
var yaw: float = 0.0

var health: float = 100.0
var max_health: float = 100.0
var shield: float = 0.0
var max_shield: float = 0.0
var shield_broken: bool = false

var state: StringName = STATE_SPAWN
var state_timer: float = 0.0
var attack_cooldown: float = 0.0
var attack_kind: String = ""
var attack_pattern: int = 0
var attack_slot_kind: String = ""
var has_attack_slot: bool = false
var attack_target_pos: Vector3 = Vector3.ZERO
var attack_radius: float = 0.0
var zone_centers: Array[Vector3] = []
var shot_index: int = 0
var shot_timer: float = 0.0
var attack_velocity: Vector3 = Vector3.ZERO
var attack_hit_done: bool = false
var strafe_sign: float = 1.0
var strafe_timer: float = 0.0
var spawn_duration: float = SPAWN_TIME

var stagger_cooldown: float = 0.0
var damage_since_stagger: float = 0.0
var weak_point_exposed_left: float = 0.0
var invulnerable: bool = false

# Boss state
var phase_index: int = 0
var phase_transition_left: float = 0.0
var vent_expose_left: float = 0.0
var shield_rotation: float = 0.0
var plates_remaining: int = 0
var plate_healths: Array[float] = []
var core_exposed: bool = false
var plate_events: Array[String] = []

var targeting_active: bool = true


func _init(p_uid: int, p_def: EnemyDef, spawn_position: Vector3, health_multiplier: float = 1.0) -> void:
	uid = p_uid
	def = p_def
	position = spawn_position
	home_position = spawn_position
	max_health = def.health * health_multiplier
	health = max_health
	if def.shield > 0.0:
		max_shield = def.shield * health_multiplier
		shield = max_shield
	spawn_duration = BOSS_SPAWN_TIME if def.is_boss else SPAWN_TIME
	if def.flying and def.min_altitude > 0.0:
		position.y = spawn_position.y + lerpf(def.min_altitude, def.max_altitude, 0.4)
	state = STATE_SPAWN
	state_timer = spawn_duration
	invulnerable = true
	attack_cooldown = 0.0
	attack_radius = def.attack_radius
	strafe_sign = 1.0
	strafe_timer = 1.0
	plates_remaining = def.armor_plates
	plate_healths.clear()
	for _i: int in def.armor_plates:
		plate_healths.append(def.armor_plate_health)


func is_dead() -> bool:
	return state == STATE_DEAD or health <= 0.0


func is_boss() -> bool:
	return def.is_boss


func is_targetable() -> bool:
	return not is_dead() and state != STATE_SPAWN and phase_transition_left <= 0.0


func body_center() -> Vector3:
	return position + Vector3(0.0, def.height * 0.5, 0.0)


func top_of_body() -> Vector3:
	return position + Vector3(0.0, def.height, 0.0)


func is_weak_point_exposed() -> bool:
	if not def.is_boss:
		return false
	if def.id == "BOSS-IRON-DOME":
		return vent_expose_left > 0.0 and phase_transition_left <= 0.0
	if def.id == "BOSS-ORBITAL-LANCE":
		return core_exposed
	return weak_point_exposed_left > 0.0


func effective_cooldown(sim: RefCounted) -> float:
	var multiplier: float = 1.0
	if sim != null:
		multiplier = float(sim.difficulty.get("enemy_fire_rate_multiplier", 1.0))
	var cooldown: float = def.attack_cooldown / maxf(multiplier, 0.01)
	if def.id == "BOSS-NEGA-SANTA" and phase_index >= 1:
		cooldown *= 0.8
	return cooldown


func step(sim: RefCounted, delta: float) -> void:
	if is_dead():
		return
	targeting_active = state != STATE_SPAWN and phase_transition_left <= 0.0
	weak_point_exposed_left = maxf(0.0, weak_point_exposed_left - delta)
	vent_expose_left = maxf(0.0, vent_expose_left - delta)
	stagger_cooldown = maxf(0.0, stagger_cooldown - delta)
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	if def.id == "BOSS-IRON-DOME":
		shield_rotation = fmod(shield_rotation + IRON_DOME_ROTATION_SPEED * delta, TAU)
	_update_facing(sim)
	strafe_timer -= delta
	if strafe_timer <= 0.0:
		strafe_timer = sim.rng.randf_range(1.0, 2.2)
		strafe_sign = -strafe_sign

	match state:
		STATE_SPAWN:
			state_timer -= delta
			if state_timer <= 0.0:
				invulnerable = false
				_enter_engage(sim)
		STATE_ENGAGE:
			_step_engage(sim, delta)
		STATE_TELEGRAPH:
			state_timer -= delta
			if state_timer <= 0.0:
				_begin_attack(sim)
		STATE_ATTACK:
			_step_attack(sim, delta)
		STATE_RECOVER:
			state_timer -= delta
			if phase_transition_left > 0.0:
				phase_transition_left = maxf(0.0, phase_transition_left - delta)
				if phase_transition_left <= 0.0:
					invulnerable = false
					attack_cooldown = effective_cooldown(sim)
					state_timer = minf(state_timer, 0.05)
			if state_timer <= 0.0:
				_enter_engage(sim)
		STATE_STAGGER:
			state_timer -= delta
			if state_timer <= 0.0:
				_enter_engage(sim)
				attack_cooldown = maxf(attack_cooldown, 0.35)
		STATE_DEAD:
			pass
	_apply_knockback_and_position(sim, delta)


func _update_facing(sim: RefCounted) -> void:
	var to_player: Vector3 = sim.motor.position - position
	to_player.y = 0.0
	if to_player.length_squared() > 0.000001:
		facing_dir = to_player.normalized()
		yaw = atan2(-facing_dir.x, -facing_dir.z)


func _enter_engage(sim: RefCounted) -> void:
	state = STATE_ENGAGE
	state_timer = 0.0
	velocity = Vector3.ZERO
	if def.id == "BOSS-IRON-DOME" or def.id == "BOSS-ORBITAL-LANCE":
		attack_cooldown = minf(attack_cooldown, 0.35)


func _enter_recover(sim: RefCounted, duration: float = -1.0) -> void:
	_release_slot(sim)
	state = STATE_RECOVER
	state_timer = def.recovery_time if duration < 0.0 else duration
	attack_cooldown = effective_cooldown(sim)
	if def.id == "BOSS-IRON-DOME" and phase_transition_left <= 0.0:
		vent_expose_left = def.vent_expose_time
		state_timer = maxf(state_timer, def.vent_expose_time)


func _enter_stagger(sim: RefCounted, duration: float = PARRY_STAGGER_TIME) -> void:
	_release_slot(sim)
	state = STATE_STAGGER
	state_timer = duration
	velocity = Vector3.ZERO
	attack_velocity = Vector3.ZERO


func _release_slot(sim: RefCounted) -> void:
	if has_attack_slot:
		sim.release_attack_slot(self)
		has_attack_slot = false
		attack_slot_kind = ""


func on_parried(sim: RefCounted) -> void:
	if is_dead():
		return
	var push_dir: Vector3 = position - sim.motor.position
	push_dir.y = 0.0
	if push_dir.length_squared() < 0.000001:
		push_dir = -facing_dir
	knockback_velocity = push_dir.normalized() * 6.0
	_enter_stagger(sim, PARRY_STAGGER_TIME)
	if def.id == "BOSS-NEGA-SANTA":
		weak_point_exposed_left = WEAK_POINT_EXPOSE_TIME
	damage_since_stagger = 0.0


func _step_engage(sim: RefCounted, delta: float) -> void:
	var to_player: Vector3 = sim.motor.position - position
	var flat: Vector3 = Vector3(to_player.x, 0.0, to_player.z)
	var dist: float = flat.length()
	var dir: Vector3 = flat.normalized() if dist > 0.0001 else facing_dir

	if def.attack_type == "aura":
		pass
	elif def.move_speed > 0.0 and def.id != "BOSS-IRON-DOME" and def.id != "BOSS-ORBITAL-LANCE":
		var desired := Vector3.ZERO
		if def.attack_type == "shield_bash":
			if dist > def.preferred_range_max * 0.75:
				desired = dir
			else:
				desired = dir.cross(Vector3.UP) * strafe_sign * 0.2
		elif dist > def.preferred_range_max:
			desired = dir
		elif dist < def.preferred_range_min:
			desired = -dir
		else:
			var tangent: Vector3 = dir.cross(Vector3.UP)
			desired = tangent * strafe_sign
		var move: Vector3 = desired * def.move_speed
		if def.flying:
			velocity.x = move.x
			velocity.z = move.z
			var target_altitude: float = home_position.y + lerpf(def.min_altitude, def.max_altitude, 0.4)
			if def.min_altitude <= 0.0:
				target_altitude = home_position.y
			position.y = move_toward(position.y, target_altitude, 2.0 * delta)
		else:
			velocity.x = move.x
			velocity.z = move.z
			velocity.y = 0.0
	else:
		velocity = Vector3.ZERO

	if def.attack_type == "aura":
		return
	if not def.is_boss and dist > def.attack_range:
		return
	if attack_cooldown > 0.0:
		return
	if def.is_boss and dist > def.attack_range:
		return
	if def.attack_type in ["burst_projectile", "slow_orb", "mortar_shell", "boss_negasanta", "boss_irondome", "boss_orbitallance"]:
		if not sim.has_line_of_sight(body_center(), sim.player_body_center()):
			return
	_try_start_telegraph(sim)


func _try_start_telegraph(sim: RefCounted) -> void:
	var kind: String = ""
	var slot: String = "ranged"
	var pattern: int = attack_pattern
	match def.attack_type:
		"burst_projectile":
			kind = "burst"
		"slow_orb":
			kind = "orb"
		"mortar_shell":
			kind = "mortar"
		"shield_bash":
			kind = "bash"
			slot = "melee"
		"pounce":
			kind = "pounce"
			slot = "melee"
		"boss_negasanta":
			if pattern % 2 == 0:
				kind = "arm_shot"
			else:
				kind = "shockwave"
		"boss_irondome":
			kind = "artillery"
		"boss_orbitallance":
			if phase_index >= 2 and pattern % 2 == 0:
				kind = "reflect_burst"
			else:
				kind = "beam"
		_:
			return
	if has_attack_slot:
		return
	if not sim.request_attack_slot(self, slot):
		return
	has_attack_slot = true
	attack_slot_kind = slot
	attack_kind = kind
	state = STATE_TELEGRAPH
	state_timer = def.telegraph_time
	zone_centers.clear()
	attack_target_pos = sim.player_ground_position()
	attack_radius = def.attack_radius
	if kind == "mortar":
		attack_radius = def.attack_radius
	elif kind == "pounce":
		var flat: Vector3 = sim.motor.position - position
		flat.y = 0.0
		attack_velocity = flat.normalized() if flat.length_squared() > 0.0001 else facing_dir
		attack_target_pos = sim.motor.position
	elif kind == "shockwave":
		attack_target_pos = position
		attack_radius = def.attack_radius
	elif kind == "artillery":
		var base: Vector3 = sim.player_ground_position()
		zone_centers.append(base)
		var ring_count: int = 1 + phase_index
		for i: int in ring_count:
			var angle: float = float(i) * (TAU / float(maxi(ring_count, 1))) + sim.rng.randf_range(0.0, TAU)
			var offset := Vector3(cos(angle), 0.0, sin(angle)) * 3.2
			zone_centers.append(sim.clamp_to_arena_floor(base + offset, 1.0))
		attack_target_pos = base
		attack_radius = def.attack_radius
	elif kind == "beam":
		var center: Vector3 = sim.player_ground_position()
		zone_centers.append(center)
		if phase_index >= 1:
			zone_centers.append(sim.clamp_to_arena_floor(center + Vector3(2.8, 0.0, 0.0), 1.0))
		attack_target_pos = center
		attack_radius = def.attack_radius
	sim.notify_enemy_telegraph(self)


func _begin_attack(sim: RefCounted) -> void:
	state = STATE_ATTACK
	shot_index = 0
	attack_hit_done = false
	match attack_kind:
		"burst":
			shot_timer = 0.0
			_fire_burst_shot(sim)
		"orb":
			_fire_enemy_orb(sim, attack_kind)
			attack_pattern += 1
			_enter_recover(sim)
		"arm_shot":
			_fire_enemy_orb(sim, attack_kind)
			attack_pattern += 1
			_enter_recover(sim)
		"reflect_burst":
			shot_timer = 0.0
			shot_index = 0
			_fire_burst_shot(sim)
		"mortar":
			for center: Vector3 in zone_centers:
				sim.resolve_area_attack(self, center, attack_radius, def.attack_damage, "mortar")
			if zone_centers.is_empty():
				sim.resolve_area_attack(self, attack_target_pos, attack_radius, def.attack_damage, "mortar")
			attack_pattern += 1
			_enter_recover(sim)
		"artillery":
			for center: Vector3 in zone_centers:
				sim.resolve_area_attack(self, center, attack_radius, def.attack_damage, "artillery")
			attack_pattern += 1
			_enter_recover(sim)
		"beam":
			for center: Vector3 in zone_centers:
				sim.resolve_area_attack(self, center, attack_radius, def.beam_damage, "beam")
			attack_pattern += 1
			_enter_recover(sim)
		"shockwave":
			sim.resolve_jumpable_shockwave(self, position, attack_radius, def.shockwave_damage)
			attack_pattern += 1
			_enter_recover(sim)
		"bash":
			var result: String = sim.resolve_enemy_melee_attack(self, def.attack_damage, attack_radius, true)
			attack_pattern += 1
			if result == "parried":
				on_parried(sim)
			else:
				_enter_recover(sim)
		"pounce":
			state_timer = POUNCE_ATTACK_TIME
			attack_velocity = attack_velocity.normalized() * def.pounce_speed if attack_velocity.length_squared() > 0.0001 else facing_dir * def.pounce_speed
		_:
			_enter_recover(sim)


func _step_attack(sim: RefCounted, delta: float) -> void:
	match attack_kind:
		"burst", "reflect_burst":
			shot_timer -= delta
			if shot_timer <= 0.0:
				if shot_index < def.burst_count:
					_fire_burst_shot(sim)
				else:
					attack_pattern += 1
					_enter_recover(sim)
		"pounce":
			state_timer -= delta
			var move_delta: Vector3 = attack_velocity * delta
			var result: Dictionary = sim.world.move_foot_box(position, def.radius, def.height, move_delta)
			position = result["position"]
			var flat_to_player: Vector3 = sim.motor.position - position
			flat_to_player.y = 0.0
			if not attack_hit_done and flat_to_player.length() <= def.attack_radius + sim.motor.tuning.player_radius + ENEMY_CONTACT_RADIUS_EXTRA:
				attack_hit_done = true
				var melee_result: String = sim.resolve_enemy_melee_attack(self, def.attack_damage, def.attack_radius, true)
				attack_pattern += 1
				if melee_result == "parried":
					on_parried(sim)
				else:
					_enter_recover(sim)
				return
			if state_timer <= 0.0:
				attack_pattern += 1
				_enter_recover(sim)
		_:
			_enter_recover(sim)


func _fire_burst_shot(sim: RefCounted) -> void:
	var fire_rate: float = maxf(float(sim.difficulty.get("enemy_fire_rate_multiplier", 1.0)), 0.01)
	shot_index += 1
	var kind: String = attack_kind
	_fire_enemy_orb(sim, kind)
	if shot_index >= def.burst_count:
		shot_timer = 0.0001
	else:
		shot_timer = def.burst_interval / fire_rate


func _fire_enemy_orb(sim: RefCounted, kind: String) -> void:
	var origin: Vector3 = body_center()
	var target: Vector3 = sim.player_body_center()
	var direction: Vector3 = (target - origin)
	if direction.length_squared() < 0.000001:
		direction = facing_dir
	direction = direction.normalized()
	var params: Dictionary = {
		"owner": "enemy",
		"source_uid": uid,
		"source_id": def.id,
		"position": origin,
		"velocity": direction * def.projectile_speed,
		"radius": def.projectile_radius,
		"damage": def.attack_damage,
		"lifetime": 6.0,
		"parryable": true,
		"visual": "orb" if kind == "orb" else ("arm_shot" if kind == "arm_shot" else ("beam_orb" if kind == "reflect_burst" else "round")),
		"enemy_style_factor": def.style_kill_factor,
	}
	if kind == "arm_shot":
		params["damage"] = def.attack_damage
		params["velocity"] = direction * def.projectile_speed
	elif kind == "reflect_burst":
		params["damage"] = def.attack_damage
		params["radius"] = maxf(def.projectile_radius, 0.34)
		params["velocity"] = direction * 13.0
	sim.spawn_enemy_projectile(self, params)


func _apply_knockback_and_position(sim: RefCounted, delta: float) -> void:
	if state == STATE_SPAWN:
		return
	var total_velocity: Vector3 = velocity + knockback_velocity
	if def.flying and def.id != "BOSS-ORBITAL-LANCE":
		position += Vector3(total_velocity.x, 0.0, total_velocity.z) * delta
		position = sim.clamp_enemy_position(self, position)
	elif def.id == "BOSS-IRON-DOME" or def.id == "BOSS-ORBITAL-LANCE" or def.move_speed <= 0.0:
		position = sim.clamp_enemy_position(self, position)
	elif state != STATE_ATTACK or attack_kind != "pounce":
		if total_velocity.length_squared() > 0.000001:
			var move_delta := Vector3(total_velocity.x, 0.0, total_velocity.z) * delta
			var result: Dictionary = sim.world.move_foot_box(position, def.radius, def.height, move_delta)
			position = result["position"]
			if bool(result["hit_x"]) or bool(result["hit_z"]):
				strafe_sign = -strafe_sign
	knockback_velocity = knockback_velocity.move_toward(Vector3.ZERO, 18.0 * delta)


func is_vulnerable_from(attacker_position: Vector3) -> bool:
	if def.id != "BOSS-IRON-DOME":
		return true
	if vent_expose_left > 0.0 and phase_transition_left <= 0.0:
		return true
	var to_attacker: Vector3 = attacker_position - position
	to_attacker.y = 0.0
	if to_attacker.length_squared() < 0.000001:
		return true
	var angle: float = atan2(to_attacker.z, to_attacker.x)
	var diff: float = absf(wrapf(angle - shield_rotation, -PI, PI))
	return diff <= IRON_DOME_GAP_HALF_ANGLE


func take_damage(sim: RefCounted, amount: float, damage_info: Dictionary) -> Dictionary:
	var result: Dictionary = {"applied": 0.0, "blocked": false, "killed": false, "weak_point": false, "shield_hit": false, "plate_hit": false}
	if is_dead() or amount <= 0.0:
		result["blocked"] = true
		return result
	if invulnerable:
		result["blocked"] = true
		sim.on_enemy_damaged(self, result, damage_info)
		return result
	if def.id == "BOSS-IRON-DOME" and not is_vulnerable_from(damage_info.get("attacker_pos", sim.motor.position)):
		result["blocked"] = true
		sim.on_enemy_damaged(self, result, damage_info)
		return result
	var incoming: float = amount
	if not def.is_boss:
		incoming *= sim.get_aura_damage_multiplier(self)
	var weak_point: bool = is_weak_point_exposed()
	if weak_point:
		incoming *= def.weak_point_multiplier
		result["weak_point"] = true

	# Orbital Lance armor plates absorb damage before the core is exposed.
	if def.id == "BOSS-ORBITAL-LANCE" and plates_remaining > 0:
		var plate_index: int = plates_remaining - 1
		var plate_damage: float = incoming
		plate_healths[plate_index] = maxf(0.0, plate_healths[plate_index] - plate_damage)
		result["applied"] = plate_damage
		result["plate_hit"] = true
		sim.on_enemy_damaged(self, result, damage_info)
		if plate_healths[plate_index] <= 0.0:
			plates_remaining -= 1
			plate_events.append("plate_broken")
			if plates_remaining <= 0:
				core_exposed = true
				plate_events.append("core_exposed")
				sim.notify_boss_phase(self)
		return result

	var damage_type: String = String(damage_info.get("damage_type", "bullet"))
	var health_damage: float = incoming
	# Riot Shield frontal absorption: 80% to shield, 20% passes through until broken.
	if def.id == "EN-SHIELD" and shield > 0.0 and _is_frontal_to(damage_info.get("attacker_pos", sim.motor.position)):
		var shield_share: float = incoming * 0.8
		health_damage = incoming * 0.2
		if damage_type == "dense_slug":
			shield_share *= 2.0
		elif damage_type == "explosion":
			shield_share *= 1.5
		var shield_applied: float = minf(shield, shield_share)
		shield -= shield_applied
		result["shield_hit"] = true
		result["shield_damage"] = shield_applied
		if shield <= 0.0:
			shield = 0.0
			shield_broken = true
			sim.notify_shield_broken(self, bool(damage_info.get("breaks_shields", false)))

	var new_health: float = health - health_damage
	# Bosses stop at the next phase threshold, transition with invulnerability, then resume.
	if def.is_boss and phase_index + 1 < def.phase_thresholds.size():
		var next_threshold: float = def.phase_thresholds[phase_index + 1]
		if new_health <= max_health * next_threshold:
			var clamped_health: float = max_health * next_threshold
			result["applied"] = maxf(0.0, health - clamped_health)
			health = clamped_health
			phase_index += 1
			_start_phase_transition(sim)
			_handle_phase_enter(sim)
			sim.on_enemy_damaged(self, result, damage_info)
			return result

	health = maxf(0.0, new_health)
	result["applied"] = health_damage
	damage_since_stagger += health_damage
	sim.on_enemy_damaged(self, result, damage_info)
	if health <= 0.0:
		_die(sim, damage_info)
		result["killed"] = true
		return result

	# Heavy stagger for bosses with a stagger threshold (parry stagger always applies separately).
	if def.is_boss and def.stagger_threshold > 0.0 and stagger_cooldown <= 0.0 and damage_since_stagger >= def.stagger_threshold and state != STATE_STAGGER:
		damage_since_stagger = 0.0
		stagger_cooldown = def.stagger_cooldown
		weak_point_exposed_left = WEAK_POINT_EXPOSE_TIME
		_enter_stagger(sim, HEAVY_STAGGER_TIME)
	return result


func _is_frontal_to(attacker_position: Vector3) -> bool:
	var to_attacker: Vector3 = attacker_position - position
	to_attacker.y = 0.0
	if to_attacker.length_squared() < 0.000001:
		return true
	return facing_dir.dot(to_attacker.normalized()) > 0.1


func _start_phase_transition(sim: RefCounted) -> void:
	var duration: float = minf(def.transition_time, 3.0)
	phase_transition_left = duration
	invulnerable = true
	_release_slot(sim)
	state = STATE_RECOVER
	state_timer = duration
	vent_expose_left = 0.0
	velocity = Vector3.ZERO
	attack_velocity = Vector3.ZERO
	damage_since_stagger = 0.0
	sim.notify_boss_phase(self)


func _handle_phase_enter(sim: RefCounted) -> void:
	if def.id == "BOSS-NEGA-SANTA" and phase_index >= 1:
		sim.request_boss_summons(self, "EN-TROOPER", 2)
	elif def.id == "BOSS-IRON-DOME":
		if def.summon_enemy.is_empty():
			return
		sim.request_boss_summons(self, def.summon_enemy, def.summon_count)
	elif def.id == "BOSS-ORBITAL-LANCE":
		if def.turret_enemy.is_empty():
			return
		sim.request_boss_summons(self, def.turret_enemy, def.turret_count)


func _die(sim: RefCounted, damage_info: Dictionary) -> void:
	_release_slot(sim)
	state = STATE_DEAD
	health = 0.0
	velocity = Vector3.ZERO
	attack_velocity = Vector3.ZERO
	invulnerable = false
	sim.on_enemy_killed(self, damage_info)


func debug_force_phase(sim: RefCounted, phase: int) -> void:
	if phase <= phase_index:
		return
	phase_index = clampi(phase, 0, def.phase_count() - 1)
	_start_phase_transition(sim)
	_handle_phase_enter(sim)


func debug_skip_spawn() -> void:
	spawn_duration = 0.0
	state_timer = 0.0
	invulnerable = false
	state = STATE_ENGAGE
