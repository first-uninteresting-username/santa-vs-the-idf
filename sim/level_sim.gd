class_name LevelSim
extends RefCounted
## Fixed 60 Hz combat level simulation: player, weapons, style, enemies, projectiles,
## pickups, drops, encounters, checkpoints, secrets, and results.
## Presentation and UI only read this state and feed InputFrame commands.

const TICK_RATE: float = 60.0
const TICK_DELTA: float = 1.0 / TICK_RATE
const EYE_HEIGHT: float = 1.65
const PARRY_REACH: float = 1.75
const MELEE_RANGE: float = 2.4
const MELEE_COOLDOWN_TIME: float = 0.5
const PICKUP_POOL_SIZE: int = 64
const ABSOLUTE_ENEMY_CAP: int = 16
const MAX_DAMAGE_LOG: int = 32
const SPAWN_SAFE_DISTANCE: float = 3.0
const VIEW_DOT_LIMIT: float = 0.55
const AMMO_DROP_AMOUNT: int = 15
const HEALTH_DROP_SMALL: int = 10
const ARMOR_DROP_SMALL: int = 10
const HEALTH_PITY_THRESHOLD: float = 30.0
const MAX_PENDING_SPAWNS_PER_TICK: int = 4
const ARENA_SEED_STRIDE: int = 1009
const PARRY_PROJECTILE_ID: String = "WPN-PARRY"
const MELEE_ID: String = "MELEE"

var registry: AssetRegistry
var level_def: LevelDef
var difficulty_id: String = "normal"
var difficulty: Dictionary = {}
var tuning: MovementTuning
var world: CollisionWorld
var motor: PlayerMotor
var weapons: WeaponController
var style: StyleMeter
var projectiles: ProjectilePool
var pickups: Array[Pickup] = []
var enemies: Array[EnemyAI] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var tick_count: int = 0
var complete: bool = false
var final_time_seconds: float = 0.0

# Encounter state
var arena_active: bool = false
var arena_cleared: Array[bool] = []
var current_arena_index: int = -1
var waves_spawned: int = 0
var wave_delay_left: float = -1.0
var pending_spawns: Array[Dictionary] = []
var checkpoint_position: Vector3 = Vector3.ZERO
var checkpoint_yaw: float = 0.0
var checkpoint_armor: float = 0.0
var arena_entry_snapshot_armor: float = 0.0
var enemy_uid_counter: int = 0
var attack_slots: Dictionary = {}
var attack_commitments_ranged: int = 0
var attack_commitments_melee: int = 0
var arena_restarts: int = 0
var melee_cooldown_left: float = 0.0
var endless_round: int = 0
var rush_waves: Array[Dictionary] = []

# Results statistics
var kills: int = 0
var parries: int = 0
var deaths: int = 0
var kills_without_supply: int = 0
var drops_spawned: int = 0
var forced_pity_drops: int = 0
var secrets_found: Dictionary = {}
var damage_log: Array[Dictionary] = []

# Per-tick events (cleared at the start of every step)
var frame_events: Array[Dictionary] = []
var event_weapon_fired: bool = false
var event_no_ammo: bool = false
var event_player_hit: bool = false
var event_player_died: bool = false
var event_enemy_hit: bool = false
var event_enemy_killed: bool = false
var event_enemy_telegraph: bool = false
var event_parry_success: bool = false
var event_pickup: bool = false
var event_arena_started: bool = false
var event_arena_cleared: bool = false
var event_level_completed: bool = false
var event_secret_found: bool = false
var event_boss_phase: bool = false
var event_shield_broken: bool = false
var event_melee_swing: bool = false
var event_endless_wave: bool = false

var last_weapon_fired_id: String = ""
var last_damage_amount: float = 0.0
var last_damage_source: String = ""
var last_damage_source_pos: Vector3 = Vector3.ZERO
var last_hit_enemy_uid: int = -1
var last_hit_weak_point: bool = false
var last_hit_blocked: bool = false
var last_hit_damage: float = 0.0
var last_killed_def: EnemyDef = null
var last_killed_uid: int = -1
var last_parry_source: String = ""
var last_pickup_kind: String = ""
var last_pickup_amount: int = 0
var last_arena_id: String = ""
var last_secret_id: String = ""
var last_boss_phase_uid: int = -1
var last_boss_phase_index: int = 0
var last_telegraph_enemy_id: String = ""
var last_telegraph_kind: String = ""
var last_telegraph_caption_key: String = ""
var last_shield_broken_uid: int = -1


func _init(p_registry: AssetRegistry, p_level: LevelDef, p_difficulty_id: String = "normal", p_tuning: MovementTuning = null) -> void:
	registry = p_registry
	level_def = p_level
	difficulty_id = p_difficulty_id
	difficulty = registry.difficulties.get_difficulty(difficulty_id) if registry.difficulties != null else {}
	difficulty_id = String(difficulty.get("id", p_difficulty_id))
	tuning = p_tuning if p_tuning != null else MovementTuning.new()
	world = CollisionWorld.new()
	for box: LevelDef.BoxDef in level_def.boxes:
		world.add_box(box.aabb)
	motor = PlayerMotor.new(tuning, level_def.spawn_position, level_def.spawn_yaw)
	weapons = WeaponController.new(registry, registry.owned_weapons_through(level_def.id))
	style = StyleMeter.new(registry.style)
	projectiles = ProjectilePool.new(ProjectilePool.DEFAULT_CAPACITY)
	for _i: int in PICKUP_POOL_SIZE:
		pickups.append(Pickup.new())
	arena_cleared.resize(level_def.arenas.size())
	for _i: int in level_def.secrets.size():
		secrets_found[String(level_def.secrets[_i].get("id", ""))] = false
	restart_level()


func restart_level() -> void:
	_clear_events()
	enemies.clear()
	pending_spawns.clear()
	projectiles.clear()
	for pickup: Pickup in pickups:
		pickup.reset()
	for i: int in level_def.boxes.size():
		var box: LevelDef.BoxDef = level_def.boxes[i]
		world.set_box_solid(i, not box.is_barrier)
	arena_active = false
	current_arena_index = -1
	waves_spawned = 0
	wave_delay_left = -1.0
	for i: int in arena_cleared.size():
		arena_cleared[i] = false
	attack_slots.clear()
	attack_commitments_ranged = 0
	attack_commitments_melee = 0
	arena_restarts = 0
	melee_cooldown_left = 0.0
	endless_round = 0
	rush_waves.clear()
	enemy_uid_counter = 0
	checkpoint_position = level_def.spawn_position
	checkpoint_yaw = level_def.spawn_yaw
	checkpoint_armor = 0.0
	arena_entry_snapshot_armor = 0.0
	motor.spawn_position = level_def.spawn_position
	motor.spawn_yaw = level_def.spawn_yaw
	motor.respawn()
	motor.health = tuning.health_cap
	motor.armor = 0.0
	motor.dead = false
	weapons.refill_all()
	weapons.reset_for_respawn()
	weapons.current_index = 0
	style.reset()
	tick_count = 0
	complete = false
	final_time_seconds = 0.0
	kills = 0
	parries = 0
	deaths = 0
	kills_without_supply = 0
	drops_spawned = 0
	forced_pity_drops = 0
	damage_log.clear()
	for secret: Dictionary in level_def.secrets:
		secrets_found[String(secret.get("id", ""))] = false
	rng.seed = level_def.seed
	for pickup_def: Dictionary in level_def.initial_pickups:
		spawn_pickup(
			String(pickup_def.get("kind", "health")),
			int(pickup_def.get("amount", 10)),
			pickup_def.get("position", Vector3.ZERO), false, false
		)


func step(delta: float, input: InputFrame) -> void:
	_clear_events()
	if complete or motor.dead:
		return
	tick_count += 1
	melee_cooldown_left = maxf(0.0, melee_cooldown_left - delta)
	motor.dash_recharge_rate_multiplier = style.dash_recharge_rate()
	motor.step(delta, input, world)
	if motor.dead:
		_on_player_died()
		return
	if motor.event_parry_denied and not motor.can_parry() and melee_cooldown_left <= 0.0:
		_perform_melee_swing()
		melee_cooldown_left = MELEE_COOLDOWN_TIME
	style.step(delta)

	# Weapons and attack resolution.
	weapons.step(delta, input)
	if weapons.event_no_ammo:
		event_no_ammo = true
		frame_events.append({"type": "no_ammo"})
	if weapons.pending_attack.get("fired", false):
		event_weapon_fired = true
		last_weapon_fired_id = String(weapons.pending_attack.get("weapon_id", ""))
		frame_events.append({
			"type": "weapon_fire",
			"weapon_id": last_weapon_fired_id,
			"label": String(weapons.pending_attack.get("label", "primary")),
		})
		_resolve_attack(weapons.pending_attack)

	_step_projectiles(delta)
	_step_enemies(delta)
	_update_encounter(delta)
	_update_pickups(delta)
	_update_secrets()
	_check_exit()
	if style.event_occurred:
		frame_events.append({
			"type": "style_popup",
			"key": style.event_key,
			"points": style.event_points,
		})
	_remove_dead_enemies()


func _clear_events() -> void:
	frame_events.clear()
	event_weapon_fired = false
	event_no_ammo = false
	event_player_hit = false
	event_player_died = false
	event_enemy_hit = false
	event_enemy_killed = false
	event_enemy_telegraph = false
	event_parry_success = false
	event_pickup = false
	event_arena_started = false
	event_arena_cleared = false
	event_level_completed = false
	event_secret_found = false
	event_boss_phase = false
	event_shield_broken = false
	event_melee_swing = false
	event_endless_wave = false
	last_weapon_fired_id = ""
	last_damage_amount = 0.0
	last_damage_source = ""
	last_damage_source_pos = Vector3.ZERO
	last_hit_enemy_uid = -1
	last_hit_weak_point = false
	last_hit_blocked = false
	last_hit_damage = 0.0
	last_killed_def = null
	last_killed_uid = -1
	last_parry_source = ""
	last_pickup_kind = ""
	last_pickup_amount = 0
	last_arena_id = ""
	last_secret_id = ""
	last_boss_phase_uid = -1
	last_boss_phase_index = 0
	last_telegraph_enemy_id = ""
	last_telegraph_kind = ""
	last_telegraph_caption_key = ""
	last_shield_broken_uid = -1


func time_seconds() -> float:
	return float(tick_count) / TICK_RATE


func player_eye_position() -> Vector3:
	return motor.position + Vector3(0.0, EYE_HEIGHT, 0.0)


func player_body_center() -> Vector3:
	return motor.position + Vector3(0.0, tuning.player_height * 0.55, 0.0)


func player_ground_position() -> Vector3:
	var y: float = current_arena().entry_position.y if current_arena() != null else level_def.spawn_position.y
	return Vector3(motor.position.x, y, motor.position.z)


## Returns the nearest living target directly under the crosshair (for read-only UI states).
func get_target_in_crosshair(max_range: float = 60.0) -> EnemyAI:
	var origin: Vector3 = player_eye_position()
	var dir: Vector3 = motor.aim_direction()
	var world_hit: Dictionary = world.raycast(origin, dir, max_range)
	var world_dist: float = float(world_hit["distance"]) if bool(world_hit.get("hit", false)) else max_range
	var best: EnemyAI = null
	var best_t: float = world_dist
	for enemy: EnemyAI in enemies:
		if enemy.is_dead() or not enemy.is_targetable():
			continue
		var t: float = CollisionWorld.ray_aabb(origin, dir, _enemy_hitbox(enemy), world_dist)
		if t < best_t:
			best_t = t
			best = enemy
	return best


func current_arena() -> LevelDef.ArenaDef:
	if current_arena_index >= 0 and current_arena_index < level_def.arenas.size():
		return level_def.arenas[current_arena_index]
	return null


func next_arena() -> LevelDef.ArenaDef:
	var idx: int = current_arena_index + 1
	if idx >= 0 and idx < level_def.arenas.size() and (idx == 0 or arena_cleared[idx - 1]):
		return level_def.arenas[idx]
	return null


func wave_total() -> int:
	var arena: LevelDef.ArenaDef = current_arena()
	if arena == null:
		return 0
	return _arena_wave_count(arena)


func alive_enemies() -> int:
	var count: int = 0
	for enemy: EnemyAI in enemies:
		if not enemy.is_dead():
			count += 1
	return count


func active_pickups() -> int:
	var count: int = 0
	for pickup: Pickup in pickups:
		if pickup.active:
			count += 1
	return count


func secrets_found_count() -> int:
	var count: int = 0
	for secret: Dictionary in level_def.secrets:
		if bool(secrets_found.get(String(secret.get("id", "")), false)):
			count += 1
	return count


func secrets_total() -> int:
	return level_def.secrets.size()


func all_arenas_cleared() -> bool:
	for cleared: bool in arena_cleared:
		if not cleared:
			return false
	return not arena_cleared.is_empty()


func result_summary() -> Dictionary:
	return {
		"level_id": level_def.id,
		"difficulty_id": difficulty_id,
		"time_seconds": final_time_seconds if complete else time_seconds(),
		"score": style.score_display(),
		"peak_rank_id": style.peak_rank_id(),
		"peak_points": style.peak_points_display(),
		"kills": kills,
		"parries": parries,
		"secrets_found": secrets_found_count(),
		"secrets_total": secrets_total(),
		"deaths": deaths,
		"grade_id": String(style.grade().get("id", "D")),
		"complete": complete,
		"mode": level_def.mode,
		"endless_round": endless_round,
	}


func _on_player_died() -> void:
	deaths += 1
	event_player_died = true
	_clear_attack_slots()
	set_meta("last_death_tick", tick_count)


func _clear_attack_slots() -> void:
	attack_slots.clear()
	attack_commitments_ranged = 0
	attack_commitments_melee = 0
	for enemy: EnemyAI in enemies:
		enemy.has_attack_slot = false
		enemy.attack_slot_kind = ""


## Instant arena checkpoint retry (REQ-HEALTH-003/004). Keeps level time and cumulative results,
## restores 100 health, the arena-entry armor snapshot, and minimum ammo reserves.
func restart_encounter() -> void:
	_clear_events()
	_clear_attack_slots()
	enemies.clear()
	pending_spawns.clear()
	projectiles.clear()
	for pickup: Pickup in pickups:
		pickup.reset()
	style.reset()
	melee_cooldown_left = 0.0
	weapons.top_up_minimum_reserves()
	weapons.reset_for_respawn()
	var arena_idx: int = current_arena_index
	if arena_idx < 0:
		motor.spawn_position = level_def.spawn_position
		motor.spawn_yaw = level_def.spawn_yaw
		motor.respawn()
		motor.health = tuning.health_cap
		motor.armor = clampf(checkpoint_armor, 0.0, motor.max_armor)
		motor.dead = false
		return
	var arena: LevelDef.ArenaDef = level_def.arenas[arena_idx]
	arena_restarts += 1
	arena_cleared[arena_idx] = false
	arena_active = true
	waves_spawned = 0
	wave_delay_left = -1.0
	rush_waves.clear()
	endless_round = 0
	kills_without_supply = 0
	rng.seed = level_def.seed + arena_idx * ARENA_SEED_STRIDE
	checkpoint_position = arena.entry_position
	checkpoint_yaw = arena.entry_yaw
	motor.spawn_position = arena.entry_position
	motor.spawn_yaw = arena.entry_yaw
	motor.respawn()
	motor.health = tuning.health_cap
	motor.armor = clampf(checkpoint_armor, 0.0, motor.max_armor)
	motor.dead = false
	_set_arena_barriers(arena, true)
	_clear_events()
	_queue_wave(0)


func _set_arena_barriers(arena: LevelDef.ArenaDef, locked: bool) -> void:
	for barrier_index: int in arena.barrier_indices:
		world.set_box_solid(barrier_index, locked)


func _start_arena(arena_idx: int) -> void:
	var arena: LevelDef.ArenaDef = level_def.arenas[arena_idx]
	current_arena_index = arena_idx
	arena_active = true
	arena_cleared[arena_idx] = false
	waves_spawned = 0
	wave_delay_left = -1.0
	rush_waves.clear()
	endless_round = 0
	kills_without_supply = 0
	rng.seed = level_def.seed + arena_idx * ARENA_SEED_STRIDE
	checkpoint_position = arena.entry_position
	checkpoint_yaw = arena.entry_yaw
	checkpoint_armor = motor.armor
	arena_entry_snapshot_armor = motor.armor
	weapons.top_up_minimum_reserves()
	_set_arena_barriers(arena, true)
	_last_cleared_arena_reset()
	_clear_attack_slots()
	event_arena_started = true
	last_arena_id = arena.id
	frame_events.append({"type": "arena_started", "arena_id": arena.id})
	_queue_wave(0)


func _last_cleared_arena_reset() -> void:
	# Reserved hook for future multi-arena state; barriers are controlled per arena.
	pass


func _arena_wave_count(arena: LevelDef.ArenaDef) -> int:
	return arena.waves.size() + rush_waves.size()


func _arena_wave_at(arena: LevelDef.ArenaDef, wave_index: int) -> Dictionary:
	if wave_index < arena.waves.size():
		return arena.waves[wave_index]
	var extra_index: int = wave_index - arena.waves.size()
	if extra_index >= 0 and extra_index < rush_waves.size():
		return rush_waves[extra_index]
	return {}


func _queue_wave(wave_index: int) -> void:
	var arena: LevelDef.ArenaDef = current_arena()
	if arena == null:
		return
	var wave: Dictionary = _arena_wave_at(arena, wave_index)
	if wave.is_empty():
		return
	for enemy_entry_variant: Variant in wave.get("enemies", []):
		var enemy_entry: Dictionary = enemy_entry_variant
		var enemy_id: String = String(enemy_entry.get("id", ""))
		var count: int = int(enemy_entry.get("count", 0))
		var spawn_ids: Array = enemy_entry.get("spawn_points", [])
		for i: int in count:
			var preferred: String = ""
			if not spawn_ids.is_empty():
				preferred = String(spawn_ids[i % spawn_ids.size()])
			pending_spawns.append({
				"enemy_id": enemy_id,
				"preferred_spawn": preferred,
			})
	waves_spawned = maxi(waves_spawned, wave_index + 1)


func _process_pending_spawns(delta: float) -> void:
	var arena: LevelDef.ArenaDef = current_arena()
	if arena == null:
		return
	var spawned_this_tick: int = 0
	var attempts: int = 0
	var max_attempts: int = pending_spawns.size()
	var claimed_positions: Array[Vector3] = []
	while not pending_spawns.is_empty() and spawned_this_tick < MAX_PENDING_SPAWNS_PER_TICK and attempts < max_attempts:
		if alive_enemies() >= ABSOLUTE_ENEMY_CAP:
			break
		var entry: Dictionary = pending_spawns[0]
		var def: EnemyDef = registry.get_enemy(String(entry.get("enemy_id", "")))
		if def == null:
			pending_spawns.pop_front()
			continue
		var choice: Dictionary = _choose_spawn_position(arena, def, String(entry.get("preferred_spawn", "")), claimed_positions)
		if not bool(choice.get("ok", false)):
			pending_spawns.push_back(pending_spawns.pop_front())
			attempts += 1
			continue
		pending_spawns.pop_front()
		var spawn_pos: Vector3 = choice.get("position", arena.entry_position)
		claimed_positions.append(spawn_pos)
		var health_mult: float = float(difficulty.get("enemy_health_multiplier", 1.0))
		var enemy := EnemyAI.new(enemy_uid_counter, def, spawn_pos, health_mult)
		enemy_uid_counter += 1
		enemies.append(enemy)
		frame_events.append({
			"type": "enemy_spawn",
			"uid": enemy.uid,
			"enemy_id": def.id,
			"position": enemy.position,
			"duration": enemy.spawn_duration,
			"is_boss": def.is_boss,
		})
		spawned_this_tick += 1
		attempts += 1


func _choose_spawn_position(arena: LevelDef.ArenaDef, def: EnemyDef, preferred_id: String, claimed: Array[Vector3] = []) -> Dictionary:
	var candidates: Array[Dictionary] = []
	var claimed_candidates: Array[Dictionary] = []
	var preferred_position: Variant = null
	for spawn_point: Dictionary in arena.spawn_points:
		if String(spawn_point.get("id", "")) == preferred_id:
			preferred_position = spawn_point.get("position", Vector3.ZERO)
			break
	var ordered: Array[Dictionary] = []
	if preferred_position != null:
		ordered.append({"id": preferred_id, "position": preferred_position})
	for spawn_point: Dictionary in arena.spawn_points:
		if String(spawn_point.get("id", "")) != preferred_id:
			ordered.append(spawn_point)
	for spawn_point: Dictionary in ordered:
		var pos: Vector3 = spawn_point.get("position", Vector3.ZERO)
		var body_pos: Vector3 = pos + Vector3(0.0, def.height * 0.5, 0.0)
		var distance: float = pos.distance_to(motor.position)
		if distance < SPAWN_SAFE_DISTANCE:
			continue
		var to_spawn: Vector3 = body_pos - player_eye_position()
		if to_spawn.length_squared() > 0.0001:
			var dot: float = motor.aim_direction().dot(to_spawn.normalized())
			if dot >= VIEW_DOT_LIMIT:
				continue
		var is_claimed: bool = false
		for claimed_pos: Vector3 in claimed:
			if Vector3(pos.x, 0.0, pos.z).distance_to(Vector3(claimed_pos.x, 0.0, claimed_pos.z)) < 1.1:
				is_claimed = true
				break
		if is_claimed:
			claimed_candidates.append({"position": pos, "distance": distance})
		else:
			candidates.append({"position": pos, "distance": distance})
	if candidates.is_empty():
		candidates = claimed_candidates
	if candidates.is_empty():
		return {"ok": false, "position": Vector3.ZERO}
	var best: Dictionary = candidates[0]
	for candidate: Dictionary in candidates:
		if float(candidate["distance"]) > float(best["distance"]):
			best = candidate
	return {"ok": true, "position": best["position"]}


func request_attack_slot(enemy: EnemyAI, kind: String) -> bool:
	if attack_slots.has(enemy.uid):
		return true
	var ranged_limit: int = int(difficulty.get("attack_budget_ranged", 2))
	var melee_limit: int = int(difficulty.get("attack_budget_melee", 2))
	if kind == "melee":
		if attack_commitments_melee >= melee_limit:
			return false
		attack_commitments_melee += 1
	else:
		if attack_commitments_ranged >= ranged_limit:
			return false
		attack_commitments_ranged += 1
	attack_slots[enemy.uid] = kind
	return true


func release_attack_slot(enemy: EnemyAI) -> void:
	if not attack_slots.has(enemy.uid):
		return
	var kind: String = String(attack_slots[enemy.uid])
	attack_slots.erase(enemy.uid)
	if kind == "melee":
		attack_commitments_melee = maxi(0, attack_commitments_melee - 1)
	else:
		attack_commitments_ranged = maxi(0, attack_commitments_ranged - 1)


func request_boss_summons(_boss: EnemyAI, enemy_id: String, count: int) -> void:
	var def: EnemyDef = registry.get_enemy(enemy_id)
	if def == null or count <= 0:
		return
	var available: int = ABSOLUTE_ENEMY_CAP - (alive_enemies() + pending_spawns.size())
	var to_add: int = mini(count, maxi(available, 0))
	for _i: int in to_add:
		pending_spawns.append({"enemy_id": enemy_id, "preferred_spawn": ""})


func spawn_enemy_projectile(_enemy: EnemyAI, params: Dictionary) -> Projectile:
	return projectiles.spawn(params)


func notify_enemy_telegraph(enemy: EnemyAI) -> void:
	event_enemy_telegraph = true
	last_telegraph_enemy_id = enemy.def.id
	last_telegraph_kind = enemy.attack_kind
	last_telegraph_caption_key = _telegraph_caption_key(enemy.def, enemy.attack_kind)
	frame_events.append({
		"type": "enemy_telegraph",
		"uid": enemy.uid,
		"enemy_id": enemy.def.id,
		"kind": enemy.attack_kind,
		"caption_key": last_telegraph_caption_key,
		"telegraph_time": enemy.def.telegraph_time,
		"position": enemy.position,
		"radius": enemy.attack_radius,
		"target_pos": enemy.attack_target_pos,
	})


func _telegraph_caption_key(def: EnemyDef, kind: String) -> String:
	match def.attack_type:
		"burst_projectile":
			return "UI_CAPTION_TROOPER_BURST"
		"shield_bash":
			return "UI_CAPTION_SHIELD_BASH"
		"slow_orb":
			return "UI_CAPTION_DRONE_ORB"
		"mortar_shell":
			return "UI_CAPTION_MORTAR_SHELL"
		"pounce":
			return "UI_CAPTION_HOUND_POUNCE"
		"boss_negasanta":
			return "UI_CAPTION_BOSS_ARM_SHOT" if kind == "arm_shot" else "UI_CAPTION_BOSS_SHOCKWAVE"
		"boss_irondome":
			return "UI_CAPTION_BOSS_ARTILLERY"
		"boss_orbitallance":
			return "UI_CAPTION_BOSS_REFLECT_BURST" if kind == "reflect_burst" else "UI_CAPTION_BOSS_BEAM"
	return "UI_CAPTION_ENEMY_ATTACK"


func notify_shield_broken(enemy: EnemyAI, _by_slug: bool) -> void:
	event_shield_broken = true
	last_shield_broken_uid = enemy.uid
	frame_events.append({"type": "shield_broken", "uid": enemy.uid, "position": enemy.body_center()})


func notify_boss_phase(enemy: EnemyAI) -> void:
	event_boss_phase = true
	last_boss_phase_uid = enemy.uid
	last_boss_phase_index = enemy.phase_index
	frame_events.append({
		"type": "boss_phase",
		"uid": enemy.uid,
		"enemy_id": enemy.def.id,
		"phase": enemy.phase_index,
		"invulnerable_time": enemy.phase_transition_left,
	})


func on_enemy_damaged(enemy: EnemyAI, result: Dictionary, _damage_info: Dictionary) -> void:
	var blocked: bool = bool(result.get("blocked", false))
	event_enemy_hit = true
	last_hit_enemy_uid = enemy.uid
	last_hit_weak_point = bool(result.get("weak_point", false))
	last_hit_blocked = blocked
	last_hit_damage = float(result.get("applied", 0.0))
	frame_events.append({
		"type": "enemy_hit",
		"uid": enemy.uid,
		"position": enemy.body_center(),
		"blocked": blocked,
		"weak_point": last_hit_weak_point,
		"damage": last_hit_damage,
		"shield_hit": bool(result.get("shield_hit", false)),
		"plate_hit": bool(result.get("plate_hit", false)),
	})
	_log_damage("enemy:%d %s dmg=%.1f blocked=%s" % [enemy.uid, enemy.def.id, last_hit_damage, str(blocked)])


func on_enemy_killed(enemy: EnemyAI, damage_info: Dictionary) -> void:
	kills += 1
	event_enemy_killed = true
	last_killed_def = enemy.def
	last_killed_uid = enemy.uid
	var weapon_id: String = String(damage_info.get("weapon_id", "WPN-CARBINE"))
	var weapon_factor: float = float(damage_info.get("weapon_factor", 1.0))
	var reflected: bool = bool(damage_info.get("reflected", false))
	style.register_kill(weapon_factor, weapon_id, not motor.grounded, reflected, enemy.def.style_kill_factor)
	frame_events.append({
		"type": "enemy_died",
		"uid": enemy.uid,
		"enemy_id": enemy.def.id,
		"position": enemy.body_center(),
		"killed_by": weapon_id,
		"reflected": reflected,
	})
	_log_damage("kill:%d %s by=%s" % [enemy.uid, enemy.def.id, weapon_id])
	roll_enemy_drops(enemy)


func effective_drop_chances(def: EnemyDef) -> Dictionary:
	var drop_chances: Dictionary = def.drops
	var drop_mult: float = float(difficulty.get("drop_chance_multiplier", 1.0))
	return {
		"ammo": clampf(float(drop_chances.get("ammo", 0.0)) * drop_mult + style.ammo_drop_bonus(), 0.0, 1.0),
		"health": clampf(float(drop_chances.get("health", 0.0)) * drop_mult + style.health_drop_bonus(), 0.0, 1.0),
		"armor": clampf(float(drop_chances.get("armor", 0.0)) * drop_mult, 0.0, 1.0),
	}


func roll_enemy_drops(enemy: EnemyAI) -> Dictionary:
	var dropped: Dictionary = {"ammo": false, "health": false, "armor": false, "pity": "", "kinds": []}
	var chances: Dictionary = effective_drop_chances(enemy.def)
	var ammo_chance: float = float(chances["ammo"])
	var health_chance: float = float(chances["health"])
	var armor_chance: float = float(chances["armor"])
	var pos: Vector3 = _drop_ground_position(enemy.position)
	var ammo_drop: bool = ammo_chance > 0.0 and rng.randf() < ammo_chance
	var health_drop: bool = health_chance > 0.0 and rng.randf() < health_chance
	var armor_drop: bool = armor_chance > 0.0 and rng.randf() < armor_chance
	if ammo_drop:
		_spawn_drop("ammo", AMMO_DROP_AMOUNT, _offset_drop_position(pos))
		dropped["ammo"] = true
		(dropped["kinds"] as Array).append("ammo")
	if health_drop:
		_spawn_drop("health", HEALTH_DROP_SMALL, _offset_drop_position(pos))
		dropped["health"] = true
		(dropped["kinds"] as Array).append("health")
	if armor_drop:
		_spawn_drop("armor", ARMOR_DROP_SMALL, _offset_drop_position(pos))
		dropped["armor"] = true
		(dropped["kinds"] as Array).append("armor")
	var had_supply: bool = ammo_drop or health_drop
	if had_supply:
		kills_without_supply = 0
	else:
		if kills_without_supply >= 6:
			var forced_kind: String = "health" if motor.health <= HEALTH_PITY_THRESHOLD else "ammo"
			var forced_amount: int = HEALTH_DROP_SMALL if forced_kind == "health" else AMMO_DROP_AMOUNT
			_spawn_drop(forced_kind, forced_amount, _offset_drop_position(pos))
			dropped[forced_kind] = true
			dropped["pity"] = forced_kind
			(dropped["kinds"] as Array).append(forced_kind)
			forced_pity_drops += 1
			kills_without_supply = 0
		else:
			kills_without_supply += 1
	dropped["kills_without_supply"] = kills_without_supply
	return dropped


func _drop_ground_position(pos: Vector3) -> Vector3:
	var arena: LevelDef.ArenaDef = current_arena()
	var floor_y: float = arena.entry_position.y if arena != null else level_def.spawn_position.y
	var x: float = pos.x
	var z: float = pos.z
	if arena != null:
		x = clampf(x, arena.bounds_min.x + 0.6, arena.bounds_max.x - 0.6)
		z = clampf(z, arena.bounds_min.z + 0.6, arena.bounds_max.z - 0.6)
	return Vector3(x, floor_y + 0.20, z)


func _offset_drop_position(pos: Vector3) -> Vector3:
	return pos + Vector3(rng.randf_range(-0.65, 0.65), 0.0, rng.randf_range(-0.65, 0.65))


func _spawn_drop(kind: String, amount: int, pos: Vector3) -> void:
	if spawn_pickup(kind, amount, pos, true, false) != null:
		drops_spawned += 1


func spawn_pickup(kind: String, amount: int, pos: Vector3, from_drop: bool = false, guaranteed: bool = false) -> Pickup:
	for pickup: Pickup in pickups:
		if not pickup.active:
			pickup.configure(kind, amount, pos, from_drop, guaranteed)
			return pickup
	return null


func get_aura_damage_multiplier(target: EnemyAI) -> float:
	var multiplier: float = 1.0
	for other: EnemyAI in enemies:
		if other == target or other.is_dead() or not other.is_targetable():
			continue
		if other.def.attack_type != "aura":
			continue
		var flat: Vector3 = other.position - target.position
		flat.y = 0.0
		if flat.length() <= other.def.aura_radius:
			multiplier = minf(multiplier, other.def.aura_damage_multiplier)
	return multiplier


func has_line_of_sight(from: Vector3, to: Vector3) -> bool:
	var delta_vec: Vector3 = to - from
	var dist: float = delta_vec.length()
	if dist <= 0.0001:
		return true
	var hit: Dictionary = world.raycast(from, delta_vec / dist, dist)
	return not bool(hit.get("hit", false))


func clamp_enemy_position(enemy: EnemyAI, pos: Vector3) -> Vector3:
	var arena: LevelDef.ArenaDef = current_arena()
	if arena == null and not level_def.arenas.is_empty():
		arena = level_def.arenas[0]
	if arena == null:
		return pos
	var margin: float = enemy.def.radius + 0.25
	return Vector3(
		clampf(pos.x, arena.bounds_min.x + margin, arena.bounds_max.x - margin),
		pos.y,
		clampf(pos.z, arena.bounds_min.z + margin, arena.bounds_max.z - margin)
	)


func clamp_to_arena_floor(pos: Vector3, margin: float) -> Vector3:
	var arena: LevelDef.ArenaDef = current_arena()
	if arena == null and not level_def.arenas.is_empty():
		arena = level_def.arenas[0]
	if arena == null:
		return Vector3(pos.x, level_def.spawn_position.y, pos.z)
	return Vector3(
		clampf(pos.x, arena.bounds_min.x + margin, arena.bounds_max.x - margin),
		arena.entry_position.y,
		clampf(pos.z, arena.bounds_min.z + margin, arena.bounds_max.z - margin)
	)


func damage_player(amount: float, source_pos: Vector3, source_kind: String, from_enemy: bool = true, bypass_invulnerability: bool = false) -> Dictionary:
	var scaled: float = amount
	if from_enemy:
		scaled *= float(difficulty.get("incoming_damage_multiplier", 1.0))
	var result: Dictionary = motor.take_damage(scaled, bypass_invulnerability)
	if float(result.get("applied", 0.0)) <= 0.0:
		return result
	style.apply_damage()
	event_player_hit = true
	last_damage_amount = float(result.get("applied", 0.0))
	last_damage_source = source_kind
	last_damage_source_pos = source_pos
	frame_events.append({
		"type": "player_hit",
		"amount": last_damage_amount,
		"source": source_kind,
		"source_pos": source_pos,
		"armor_damage": float(result.get("armor", 0.0)),
		"health_damage": float(result.get("health", 0.0)),
	})
	_log_damage("player dmg=%.1f (%s) armor=%.1f health=%.1f" % [last_damage_amount, source_kind, float(result.get("armor", 0.0)), float(result.get("health", 0.0))])
	if motor.dead:
		_on_player_died()
	return result


func resolve_enemy_melee_attack(enemy: EnemyAI, damage: float, radius: float, parryable: bool) -> String:
	var flat: Vector3 = motor.position - enemy.position
	flat.y = 0.0
	if absf(motor.position.y - enemy.position.y) > 2.2 or flat.length() > radius + tuning.player_radius + 0.2:
		return "miss"
	if parryable and motor.can_parry():
		motor.register_parry_success()
		style.register_parry()
		parries += 1
		event_parry_success = true
		last_parry_source = "melee"
		frame_events.append({"type": "parry", "source": "melee", "enemy_id": enemy.def.id, "position": player_body_center()})
		return "parried"
	damage_player(damage, enemy.position, "melee", true)
	return "hit"


func resolve_jumpable_shockwave(enemy: EnemyAI, center: Vector3, radius: float, damage: float) -> bool:
	var flat: Vector3 = Vector3(motor.position.x - center.x, 0.0, motor.position.z - center.z)
	var hit: bool = flat.length() <= radius and motor.grounded
	frame_events.append({
		"type": "shockwave",
		"position": center,
		"radius": radius,
		"hit": hit,
		"enemy_id": enemy.def.id,
	})
	if hit:
		damage_player(damage, center, "shockwave", true)
	return hit


func resolve_area_attack(enemy: EnemyAI, center: Vector3, radius: float, base_damage: float, kind: String) -> bool:
	var flat: Vector3 = Vector3(motor.position.x - center.x, 0.0, motor.position.z - center.z)
	var hit: bool = flat.length() <= radius and not motor.dead
	frame_events.append({
		"type": "explosion",
		"position": center,
		"radius": radius,
		"owner": "enemy",
		"kind": kind,
		"enemy_id": enemy.def.id,
		"hit": hit,
	})
	if hit:
		damage_player(base_damage, center, kind, true)
	return hit


func _perform_melee_swing() -> void:
	event_melee_swing = true
	var best_enemy: EnemyAI = null
	var best_dist: float = MELEE_RANGE
	for enemy: EnemyAI in enemies:
		if enemy.is_dead() or not enemy.is_targetable():
			continue
		var flat: Vector3 = enemy.position - motor.position
		flat.y = 0.0
		var dist: float = flat.length() - enemy.def.radius
		if dist <= best_dist:
			best_dist = dist
			best_enemy = enemy
	if best_enemy != null:
		var info: Dictionary = {
			"weapon_id": MELEE_ID,
			"weapon_factor": 1.0,
			"damage_type": "melee",
			"attacker_pos": player_body_center(),
			"breaks_shields": false,
			"reflected": false,
		}
		best_enemy.take_damage(self, tuning.melee_damage, info)
	frame_events.append({
		"type": "melee_swing",
		"hit_uid": best_enemy.uid if best_enemy != null else -1,
	})


func _resolve_attack(pending: Dictionary) -> void:
	var attack: Dictionary = pending.get("attack", {})
	var def: WeaponDef = pending.get("weapon_def", null) as WeaponDef
	if def == null or attack.is_empty():
		return
	var attack_type: String = String(attack.get("type", ""))
	if attack_type == "hitscan" or attack_type == "charge_hitscan":
		_resolve_hitscan_attack(def, String(pending.get("label", "primary")), attack)
	elif attack_type == "projectile":
		_spawn_player_projectile(def, attack)


func _spread_direction(base_dir: Vector3, spread_deg: float) -> Vector3:
	if spread_deg <= 0.0:
		return base_dir
	var up_ref: Vector3 = Vector3.UP
	if absf(base_dir.dot(up_ref)) > 0.95:
		up_ref = Vector3.RIGHT
	var right: Vector3 = base_dir.cross(up_ref).normalized()
	var up: Vector3 = right.cross(base_dir).normalized()
	var max_radius: float = tan(deg_to_rad(spread_deg))
	var radius: float = sqrt(rng.randf()) * max_radius
	var theta: float = rng.randf() * TAU
	var dir: Vector3 = (base_dir + right * cos(theta) * radius + up * sin(theta) * radius).normalized()
	return dir


func _hitscan_damage_multiplier(attack: Dictionary, distance: float) -> float:
	if not attack.has("min_damage_multiplier"):
		return 1.0
	var start: float = float(attack.get("falloff_start", 0.0))
	var end: float = float(attack.get("falloff_end", start))
	var min_mult: float = float(attack.get("min_damage_multiplier", 1.0))
	if end <= start:
		return min_mult if distance > start else 1.0
	if distance <= start:
		return 1.0
	if distance >= end:
		return min_mult
	return lerpf(1.0, min_mult, (distance - start) / (end - start))


func _muzzle_position() -> Vector3:
	return motor.position + Vector3(0.0, EYE_HEIGHT - 0.12, 0.0) + motor.forward() * 0.55 + motor.right() * 0.18


func _enemy_hitbox(enemy: EnemyAI) -> AABB:
	return AABB(
		enemy.position - Vector3(enemy.def.radius, 0.0, enemy.def.radius),
		Vector3(enemy.def.radius * 2.0, enemy.def.height, enemy.def.radius * 2.0)
	)


func _resolve_hitscan_attack(def: WeaponDef, label: String, attack: Dictionary) -> void:
	var origin: Vector3 = player_eye_position()
	var base_dir: Vector3 = motor.aim_direction()
	var pellets: int = maxi(1, int(attack.get("pellets", 1)))
	var spread_deg: float = float(attack.get("spread_deg", 0.0))
	var max_range: float = float(attack.get("range", 60.0))
	var pierce: int = int(attack.get("pierce", 0))
	var damage_type: String = "bullet"
	if bool(attack.get("breaks_shields", false)):
		damage_type = "dense_slug"
	elif String(attack.get("type", "")) == "charge_hitscan":
		damage_type = "rail"

	for _pellet: int in pellets:
		var dir: Vector3 = _spread_direction(base_dir, spread_deg)
		var world_hit: Dictionary = world.raycast(origin, dir, max_range)
		var world_dist: float = float(world_hit["distance"]) if bool(world_hit.get("hit", false)) else max_range
		var candidates: Array[Dictionary] = []
		for enemy: EnemyAI in enemies:
			if enemy.is_dead() or not enemy.is_targetable():
				continue
			var enemy_t: float = CollisionWorld.ray_aabb(origin, dir, _enemy_hitbox(enemy), world_dist)
			if enemy_t < INF:
				candidates.append({"t": enemy_t, "enemy": enemy})
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
		var hit_count: int = 0
		var max_hits: int = pierce if pierce > 0 else 1
		var tracer_end: Vector3 = origin + dir * world_dist
		for candidate: Dictionary in candidates:
			if hit_count >= max_hits:
				break
			var enemy: EnemyAI = candidate["enemy"]
			if enemy.is_dead() or not enemy.is_targetable():
				continue
			var t: float = float(candidate["t"])
			if t > world_dist:
				break
			var dmg: float = float(attack.get("damage", 0.0)) * _hitscan_damage_multiplier(attack, t)
			if dmg <= 0.0:
				continue
			if hit_count == 0:
				tracer_end = origin + dir * t
			var info: Dictionary = {
				"weapon_id": def.id,
				"weapon_factor": def.style_factor,
				"damage_type": damage_type,
				"attacker_pos": origin,
				"breaks_shields": bool(attack.get("breaks_shields", false)),
				"reflected": false,
			}
			enemy.take_damage(self, dmg, info)
			var knockback: float = float(attack.get("knockback", 0.0))
			if knockback > 0.0 and not enemy.is_dead():
				var flat: Vector3 = enemy.position - motor.position
				flat.y = 0.0
				if flat.length_squared() > 0.0001:
					enemy.knockback_velocity += flat.normalized() * knockback
			hit_count += 1
		frame_events.append({
			"type": "tracer",
			"from": _muzzle_position(),
			"to": tracer_end,
			"weapon_id": def.id,
			"label": label,
			"hit_enemy": hit_count > 0,
			"pierce": hit_count,
		})


func _spawn_player_projectile(def: WeaponDef, attack: Dictionary) -> void:
	var origin: Vector3 = player_eye_position() + motor.aim_direction() * 0.6 + motor.right() * 0.12
	var direction: Vector3 = motor.aim_direction()
	var speed: float = float(attack.get("projectile_speed", 20.0))
	var params: Dictionary = {
		"owner": "player",
		"weapon_id": def.id,
		"position": origin,
		"velocity": direction * speed,
		"radius": float(attack.get("projectile_radius", 0.2)),
		"damage": float(attack.get("damage", 0.0)),
		"splash_damage": float(attack.get("splash_damage", 0.0)),
		"splash_radius": float(attack.get("splash_radius", 0.0)),
		"inner_radius": float(attack.get("inner_radius", 0.0)),
		"lifetime": float(attack.get("lifetime", 4.0)),
		"gravity": float(attack.get("projectile_gravity", 0.0)),
		"self_damage_scalar": float(attack.get("self_damage_scalar", 0.0)),
		"self_knockback": float(attack.get("self_knockback", 0.0)),
		"enemy_knockback": float(attack.get("enemy_knockback", 0.0)),
		"parryable": false,
		"reflected": false,
		"cluster_count": int(attack.get("cluster_count", 0)),
		"cluster_speed": float(attack.get("cluster_speed", 0.0)),
		"cluster_radius": float(attack.get("cluster_radius", 0.0)),
		"cluster_damage": float(attack.get("cluster_damage", 0.0)),
		"hit_weapon_factor": def.style_factor,
		"visual": "cluster_rocket" if int(attack.get("cluster_count", 0)) > 0 else "rocket",
	}
	projectiles.spawn(params)


static func splash_damage_at(base_damage: float, inner_radius: float, outer_radius: float, distance: float) -> float:
	if base_damage <= 0.0 or outer_radius <= 0.0:
		return 0.0
	if distance <= inner_radius:
		return base_damage
	if distance > outer_radius:
		return 0.0
	var t: float = (distance - inner_radius) / maxf(outer_radius - inner_radius, 0.0001)
	return lerpf(base_damage, base_damage * 0.1, clampf(t, 0.0, 1.0))


func _step_projectiles(delta: float) -> void:
	for projectile: Projectile in projectiles.items:
		if not projectile.active:
			continue
		projectile.age += delta
		if projectile.age >= projectile.lifetime:
			if projectile.owner == "player" and (projectile.splash_damage > 0.0 or projectile.cluster_count > 0):
				_explode_player_projectile(projectile, projectile.position, null)
			else:
				projectile.reset()
			continue
		if projectile.gravity != 0.0:
			projectile.velocity.y -= projectile.gravity * delta
		var prev: Vector3 = projectile.position
		var next: Vector3 = prev + projectile.velocity * delta
		if projectile.owner == "enemy":
			_step_enemy_projectile(projectile, prev, next)
		else:
			_step_player_projectile(projectile, prev, next)


func _step_enemy_projectile(projectile: Projectile, prev: Vector3, next: Vector3) -> void:
	# Parry reach is larger than hit reach so an active parry consumes the projectile first.
	if projectile.parryable and motor.can_parry() and _sphere_touches_player(next, PARRY_REACH + projectile.radius):
		_parry_projectile(projectile)
		return
	if _sphere_touches_player(next, tuning.player_radius + projectile.radius + 0.12):
		if not motor.dead:
			damage_player(projectile.damage, projectile.position, "ranged", true)
		projectile.reset()
		return
	if world.sphere_hits_solid(next, projectile.radius) or world.point_in_solid(next):
		projectile.reset()
		return
	projectile.position = next
	# Swept fallback for fast orbs: if the segment crossed the player without ending inside.
	if projectile.parryable and motor.can_parry() and _segment_touches_player(prev, next, PARRY_REACH + projectile.radius):
		_parry_projectile(projectile)
	elif _segment_touches_player(prev, next, tuning.player_radius + projectile.radius + 0.12):
		if not motor.dead:
			damage_player(projectile.damage, prev, "ranged", true)
		projectile.reset()


func _sphere_touches_player(center: Vector3, radius: float) -> bool:
	var closest_y: float = clampf(center.y, motor.position.y, motor.position.y + tuning.player_height)
	var closest := Vector3(motor.position.x, closest_y, motor.position.z)
	return center.distance_to(closest) <= radius


func _segment_touches_player(a: Vector3, b: Vector3, radius: float) -> bool:
	var closest_point: Vector3 = Geometry3D.get_closest_point_to_segment(player_body_center(), a, b)
	return _sphere_touches_player(closest_point, radius)


func _parry_projectile(projectile: Projectile) -> void:
	if not motor.register_parry_success():
		return
	style.register_parry()
	parries += 1
	event_parry_success = true
	last_parry_source = "projectile"
	var old_speed: float = projectile.velocity.length()
	var speed: float = maxf(old_speed * 1.5, 24.0)
	projectile.owner = "player"
	projectile.reflected = true
	projectile.parryable = false
	projectile.weapon_id = PARRY_PROJECTILE_ID
	projectile.hit_weapon_factor = 1.0
	projectile.velocity = motor.aim_direction() * speed
	projectile.age = 0.0
	projectile.lifetime = maxf(projectile.lifetime, 4.0)
	frame_events.append({
		"type": "parry",
		"source": "projectile",
		"position": projectile.position,
		"reflected": true,
	})
	var source_enemy: EnemyAI = _enemy_by_uid(projectile.source_uid)
	if source_enemy != null and not source_enemy.is_dead() and source_enemy.def.id == "BOSS-NEGA-SANTA":
		source_enemy.on_parried(self)


func _step_player_projectile(projectile: Projectile, prev: Vector3, next: Vector3) -> void:
	var segment: Vector3 = next - prev
	var seg_len: float = segment.length()
	if seg_len < 0.000001:
		return
	var dir: Vector3 = segment / seg_len
	var world_hit: Dictionary = world.raycast(prev, dir, seg_len + projectile.radius)
	var world_dist: float = float(world_hit["distance"]) if bool(world_hit.get("hit", false)) else INF
	var nearest_enemy: EnemyAI = null
	var nearest_t: float = INF
	for enemy: EnemyAI in enemies:
		if enemy.is_dead() or not enemy.is_targetable():
			continue
		var box: AABB = _enemy_hitbox(enemy).grow(projectile.radius)
		var t: float = CollisionWorld.ray_aabb(prev, dir, box, seg_len)
		if t < nearest_t:
			nearest_t = t
			nearest_enemy = enemy
	var hit_enemy: bool = nearest_enemy != null and nearest_t <= seg_len and nearest_t < world_dist
	var hit_world: bool = world_dist <= seg_len + projectile.radius
	if hit_enemy:
		var hit_pos: Vector3 = prev + dir * nearest_t
		if projectile.cluster_count > 0:
			_spawn_cluster_bombs(projectile, hit_pos)
			projectile.reset()
		else:
			_explode_player_projectile(projectile, hit_pos, nearest_enemy)
		return
	if hit_world:
		var travel: float = clampf(world_dist - projectile.radius, 0.0, seg_len)
		var hit_pos: Vector3 = prev + dir * travel
		var normal: Vector3 = world_hit.get("normal", Vector3.UP)
		hit_pos += normal * 0.03
		if projectile.cluster_count > 0:
			_spawn_cluster_bombs(projectile, hit_pos)
			projectile.reset()
		else:
			_explode_player_projectile(projectile, hit_pos, null)
		return
	projectile.position = next


func _spawn_cluster_bombs(parent: Projectile, pos: Vector3) -> void:
	var count: int = maxi(1, parent.cluster_count)
	var base_flat := Vector3(parent.velocity.x, 0.0, parent.velocity.z)
	if base_flat.length_squared() < 0.0001:
		base_flat = Vector3(motor.aim_direction().x, 0.0, motor.aim_direction().z)
	if base_flat.length_squared() < 0.0001:
		base_flat = Vector3.FORWARD
	base_flat = base_flat.normalized()
	for i: int in count:
		var angle: float = (-0.6 + 0.6 * float(i)) if count == 3 else (TAU * float(i) / float(count))
		var rotated: Vector3 = base_flat.rotated(Vector3.UP, angle)
		var velocity: Vector3 = rotated * parent.cluster_speed + Vector3.UP * 3.5
		projectiles.spawn({
			"owner": "player",
			"weapon_id": parent.weapon_id,
			"position": pos + Vector3(0.0, 0.18, 0.0),
			"velocity": velocity,
			"radius": parent.radius,
			"damage": 0.0,
			"splash_damage": parent.cluster_damage,
			"splash_radius": parent.cluster_radius,
			"inner_radius": parent.cluster_radius * 0.35,
			"lifetime": 1.25,
			"gravity": 10.0,
			"self_damage_scalar": parent.self_damage_scalar,
			"self_knockback": parent.self_knockback * 0.4,
			"enemy_knockback": parent.enemy_knockback,
			"parryable": false,
			"reflected": parent.reflected,
			"hit_weapon_factor": parent.hit_weapon_factor,
			"visual": "cluster",
		})


func _explode_player_projectile(projectile: Projectile, pos: Vector3, direct_enemy: EnemyAI) -> void:
	if projectile.cluster_count > 0:
		_spawn_cluster_bombs(projectile, pos)
		projectile.reset()
		return
	var outer: float = projectile.splash_radius
	var inner: float = projectile.inner_radius
	var base_splash: float = projectile.splash_damage
	var direct_damage: float = projectile.damage
	var snapshot: Array[EnemyAI] = enemies.duplicate()
	for enemy: EnemyAI in snapshot:
		if enemy.is_dead():
			continue
		var distance: float = 0.0
		if enemy != direct_enemy:
			distance = pos.distance_to(enemy.body_center())
		var splash: float = splash_damage_at(base_splash, inner, outer, distance)
		var total: float = splash + (direct_damage if enemy == direct_enemy else 0.0)
		if total <= 0.0:
			continue
		var info: Dictionary = {
			"weapon_id": projectile.weapon_id,
			"weapon_factor": projectile.hit_weapon_factor,
			"damage_type": "explosion",
			"attacker_pos": pos,
			"breaks_shields": false,
			"reflected": projectile.reflected,
		}
		enemy.take_damage(self, total, info)
		if projectile.enemy_knockback > 0.0 and not enemy.is_dead():
			var push: Vector3 = enemy.body_center() - pos
			push.y = 0.0
			if push.length_squared() < 0.0001:
				push = enemy.facing_dir
			var falloff_scale: float = 1.0 if enemy == direct_enemy else (splash / maxf(base_splash, 0.0001))
			enemy.knockback_velocity += push.normalized() * projectile.enemy_knockback * clampf(falloff_scale, 0.25, 1.0)

	if outer > 0.0 and (projectile.self_damage_scalar > 0.0 or projectile.self_knockback > 0.0):
		var player_center: Vector3 = player_body_center()
		var self_dist: float = pos.distance_to(player_center)
		var self_scale: float = splash_damage_at(1.0, inner, outer, self_dist)
		if self_scale > 0.0:
			if projectile.self_damage_scalar > 0.0 and not motor.dead:
				damage_player(base_splash * self_scale * projectile.self_damage_scalar, pos, "self", false, true)
			if projectile.self_knockback > 0.0:
				var impulse_dir: Vector3 = player_center - pos
				if impulse_dir.length_squared() < 0.0001:
					impulse_dir = Vector3.UP
				impulse_dir = impulse_dir.normalized()
				if impulse_dir.y < 0.3:
					impulse_dir.y = 0.3
					impulse_dir = impulse_dir.normalized()
				var strength: float = projectile.self_knockback * maxf(self_scale, 0.35)
				motor.velocity += impulse_dir * strength
				if impulse_dir.y > 0.05:
					motor.grounded = false
					motor.coyote_left = 0.0
	frame_events.append({
		"type": "explosion",
		"position": pos,
		"radius": outer,
		"owner": "player",
		"weapon_id": projectile.weapon_id,
		"direct": direct_enemy != null,
		"reflected": projectile.reflected,
	})
	projectile.reset()


func _step_enemies(delta: float) -> void:
	for enemy: EnemyAI in enemies.duplicate():
		if enemy.is_dead():
			continue
		enemy.step(self, delta)
		if motor.dead:
			break


func _enemy_by_uid(uid: int) -> EnemyAI:
	if uid < 0:
		return null
	for enemy: EnemyAI in enemies:
		if enemy.uid == uid:
			return enemy
	return null


func _remove_dead_enemies() -> void:
	var kept: Array[EnemyAI] = []
	for enemy: EnemyAI in enemies:
		if not enemy.is_dead():
			kept.append(enemy)
	enemies = kept


func _update_encounter(delta: float) -> void:
	if complete:
		return
	if not arena_active:
		var next: LevelDef.ArenaDef = next_arena()
		if next != null:
			var arena_idx: int = current_arena_index + 1
			var region := AABB(next.trigger_min, next.trigger_max - next.trigger_min)
			if region.has_point(player_body_center()):
				_start_arena(arena_idx)
		return
	var arena: LevelDef.ArenaDef = current_arena()
	if arena == null:
		return
	_process_pending_spawns(delta)
	if alive_enemies() == 0 and pending_spawns.is_empty():
		if waves_spawned < _arena_wave_count(arena):
			if wave_delay_left < 0.0:
				wave_delay_left = float(_arena_wave_at(arena, waves_spawned).get("delay", 1.0))
			else:
				wave_delay_left -= delta
				if wave_delay_left <= 0.0:
					_queue_wave(waves_spawned)
					wave_delay_left = -1.0
		else:
			_clear_arena(arena)


func _clear_arena(arena: LevelDef.ArenaDef) -> void:
	if level_def.mode == "workshop_rush":
		_advance_workshop_rush(arena)
		return
	arena_active = false
	arena_cleared[current_arena_index] = true
	_set_arena_barriers(arena, false)
	_clear_attack_slots()
	for drop: Dictionary in arena.guaranteed_drops:
		spawn_pickup(
			String(drop.get("kind", "health")),
			int(drop.get("amount", 10)),
			drop.get("position", arena.entry_position),
			false,
			true
		)
	event_arena_cleared = true
	last_arena_id = arena.id
	frame_events.append({
		"type": "arena_cleared",
		"arena_id": arena.id,
		"guaranteed_drop_count": arena.guaranteed_drops.size(),
	})


func _advance_workshop_rush(arena: LevelDef.ArenaDef) -> void:
	endless_round += 1
	rush_waves.append(_build_workshop_wave(endless_round, arena))
	_clear_attack_slots()
	wave_delay_left = -1.0
	var drop_pos: Vector3 = clamp_to_arena_floor(Vector3(arena.entry_position.x, arena.entry_position.y, arena.entry_position.z - 6.0), 1.2)
	drop_pos.y = arena.entry_position.y + 0.20
	if endless_round % 2 == 1:
		spawn_pickup("ammo", AMMO_DROP_AMOUNT, drop_pos, false, true)
	else:
		spawn_pickup("health", HEALTH_DROP_SMALL, drop_pos, false, true)
	_queue_wave(waves_spawned)
	event_endless_wave = true
	last_arena_id = arena.id
	frame_events.append({
		"type": "endless_wave",
		"arena_id": arena.id,
		"round": endless_round,
	})


func _build_workshop_wave(round_number: int, arena: LevelDef.ArenaDef) -> Dictionary:
	var spawn_ids: Array[String] = []
	for spawn_point: Dictionary in arena.spawn_points:
		spawn_ids.append(String(spawn_point.get("id", "")))
	var plan: Array = [
		["EN-TROOPER", 2 + int(round_number / 2)],
		["EN-HOUND", 1 + int((round_number + 1) / 2)],
		["EN-SHIELD", 1 + int(round_number / 3)],
		["EN-DRONE", 1 + int(round_number / 3)],
		["EN-MORTAR", 1 + int(round_number / 4)],
		["EN-OFFICER", 1 if round_number >= 2 else 0],
	]
	var enemies: Array[Dictionary] = []
	var total: int = 0
	var cap: int = 10
	var slot_cursor: int = round_number
	for entry_variant: Variant in plan:
		var entry: Array = entry_variant
		var enemy_id: String = String(entry[0])
		var count: int = mini(int(entry[1]), cap - total)
		if count <= 0:
			continue
		var entry_spawns: Array[String] = []
		for _i: int in count:
			entry_spawns.append(spawn_ids[slot_cursor % maxi(spawn_ids.size(), 1)])
			slot_cursor += 1
		enemies.append({"id": enemy_id, "count": count, "spawn_points": entry_spawns})
		total += count
	return {"enemies": enemies, "delay": 1.0}


func _update_pickups(delta: float) -> void:
	if motor.dead:
		return
	var player_center: Vector3 = motor.position + Vector3(0.0, tuning.player_height * 0.5, 0.0)
	for pickup: Pickup in pickups:
		if not pickup.active:
			continue
		pickup.age += delta
		if player_center.distance_to(pickup.position) > Pickup.PICKUP_RADIUS:
			continue
		if pickup.kind == "health":
			if motor.health >= tuning.health_cap - 0.001:
				continue
			var before: float = motor.health
			motor.health = minf(tuning.health_cap, motor.health + float(pickup.amount))
			last_pickup_amount = int(round(motor.health - before))
		elif pickup.kind == "armor":
			if motor.armor >= motor.max_armor - 0.001:
				continue
			var before_armor: float = motor.armor
			motor.armor = minf(motor.max_armor, motor.armor + float(pickup.amount))
			last_pickup_amount = int(round(motor.armor - before_armor))
		elif pickup.kind == "ammo":
			var total_before: int = weapons.total_ammo()
			var max_total: int = 0
			for weapon_id: String in weapons.weapon_ids:
				var def: WeaponDef = registry.get_weapon(weapon_id)
				if def != null:
					max_total += def.max_reserve
			if total_before >= max_total:
				continue
			weapons.add_ammo_fraction(float(pickup.amount) / 100.0)
			last_pickup_amount = weapons.total_ammo() - total_before
		else:
			continue
		event_pickup = true
		last_pickup_kind = pickup.kind
		frame_events.append({"type": "pickup", "kind": pickup.kind, "amount": last_pickup_amount, "position": pickup.position})
		pickup.reset()


func _update_secrets() -> void:
	if motor.dead:
		return
	var center: Vector3 = player_body_center()
	for secret: Dictionary in level_def.secrets:
		var secret_id: String = String(secret.get("id", ""))
		if bool(secrets_found.get(secret_id, false)):
			continue
		var min_v: Vector3 = secret.get("min", Vector3.ZERO)
		var max_v: Vector3 = secret.get("max", Vector3.ZERO)
		if center.x >= min_v.x and center.x <= max_v.x and center.y >= min_v.y and center.y <= max_v.y and center.z >= min_v.z and center.z <= max_v.z:
			secrets_found[secret_id] = true
			event_secret_found = true
			last_secret_id = secret_id
			frame_events.append({
				"type": "secret_found",
				"secret_id": secret_id,
				"label_key": String(secret.get("label_key", "")),
			})


func _check_exit() -> void:
	if complete or not all_arenas_cleared() or motor.dead:
		return
	var region := AABB(level_def.exit_min, level_def.exit_max - level_def.exit_min)
	if region.has_point(player_body_center()):
		complete = true
		final_time_seconds = time_seconds()
		event_level_completed = true
		frame_events.append({"type": "level_completed", "time_seconds": final_time_seconds})


func debug_skip_arena() -> void:
	var arena_idx: int = current_arena_index
	if arena_idx < 0:
		arena_idx = 0
	if arena_idx < 0 or arena_idx >= level_def.arenas.size():
		return
	if current_arena_index < 0:
		current_arena_index = arena_idx
		arena_active = true
	var arena: LevelDef.ArenaDef = level_def.arenas[arena_idx]
	for enemy: EnemyAI in enemies:
		enemy._release_slot(self)
	enemies.clear()
	pending_spawns.clear()
	projectiles.clear()
	_clear_attack_slots()
	arena_active = false
	arena_cleared[arena_idx] = true
	_set_arena_barriers(arena, false)
	for drop: Dictionary in arena.guaranteed_drops:
		spawn_pickup(String(drop.get("kind", "health")), int(drop.get("amount", 10)), drop.get("position", arena.entry_position), false, true)
	event_arena_cleared = true
	last_arena_id = arena.id
	current_arena_index = arena_idx
	if arena_idx < level_def.arenas.size() - 1:
		var next: LevelDef.ArenaDef = level_def.arenas[arena_idx + 1]
		motor.position = next.entry_position
		motor.velocity = Vector3.ZERO
	else:
		var exit_center := Vector3(
			(level_def.exit_min.x + level_def.exit_max.x) * 0.5,
			level_def.exit_min.y + 0.05,
			(level_def.exit_min.z + level_def.exit_max.z) * 0.5
		)
		motor.position = exit_center
		motor.velocity = Vector3.ZERO


func debug_spawn_enemy(enemy_id: String) -> EnemyAI:
	var def: EnemyDef = registry.get_enemy(enemy_id)
	var arena: LevelDef.ArenaDef = current_arena()
	if def == null or arena == null:
		return null
	if alive_enemies() >= ABSOLUTE_ENEMY_CAP:
		return null
	var choice: Dictionary = _choose_spawn_position(arena, def, "")
	if not bool(choice.get("ok", false)):
		return null
	var enemy := EnemyAI.new(enemy_uid_counter, def, choice.get("position", arena.entry_position), float(difficulty.get("enemy_health_multiplier", 1.0)))
	enemy_uid_counter += 1
	enemy.debug_skip_spawn()
	enemies.append(enemy)
	return enemy


func _log_damage(message: String) -> void:
	damage_log.append({"tick": tick_count, "message": message})
	while damage_log.size() > MAX_DAMAGE_LOG:
		damage_log.pop_front()
