extends SceneTree
## M3/M4 boss, campaign progression, and rush mode tests.
## Run with: godot --headless --path . --script res://tests/m3_boss_campaign_test.gd

const DT: float = 1.0 / 60.0

var _registry: AssetRegistry
var _failures: PackedStringArray = []
var _checks: int = 0


func _initialize() -> void:
	_run()


func _ok(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func _approx(a: float, b: float, eps: float = 0.01) -> bool:
	return absf(a - b) <= eps


func _run() -> void:
	_registry = AssetRegistry.load_default()
	_ok(_registry.is_valid(), "asset registry validates all campaign and mode data (errors=%d)" % _registry.errors.size())
	for error: String in _registry.errors:
		print("  registry error: %s" % error)
	if not _registry.is_valid():
		_finish()
		return
	_test_boss_negasanta()
	_test_boss_irondome()
	_test_boss_orbitallance()
	_test_campaign_levels()
	_test_campaign_completion_and_unlocks()
	_test_boss_rush()
	_test_workshop_rush()
	_finish()


func _make_sim_for_level(level_id: String, difficulty_id: String = "normal") -> LevelSim:
	var level: LevelDef = _registry.get_level(level_id)
	return LevelSim.new(_registry, level, difficulty_id, MovementTuning.new())


func _make_boss_sim(difficulty_id: String = "normal") -> LevelSim:
	var sim := _make_sim_for_level("M2_ARENA", difficulty_id)
	sim.current_arena_index = 0
	sim.arena_active = true
	sim.waves_spawned = sim.wave_total()
	sim.motor.position = Vector3(0.0, 0.0, 12.5)
	return sim


func _spawn_boss(sim: LevelSim, boss_id: String, pos: Vector3 = Vector3(0.0, 0.05, 4.0)) -> EnemyAI:
	var def: EnemyDef = _registry.get_enemy(boss_id)
	var health_mult: float = float(sim.difficulty.get("enemy_health_multiplier", 1.0))
	var enemy := EnemyAI.new(sim.enemy_uid_counter, def, pos, health_mult)
	sim.enemy_uid_counter += 1
	enemy.debug_skip_spawn()
	sim.enemies.append(enemy)
	return enemy


func _step(sim: LevelSim, ticks: int, frame: InputFrame = null) -> void:
	for _i: int in ticks:
		sim.step(DT, frame if frame != null else InputFrame.new())


func _damage_info(attacker_pos: Vector3, damage_type: String = "bullet", weapon_id: String = "WPN-CARBINE") -> Dictionary:
	return {
		"weapon_id": weapon_id,
		"weapon_factor": 1.0,
		"damage_type": damage_type,
		"attacker_pos": attacker_pos,
		"breaks_shields": false,
		"reflected": false,
	}


func _test_boss_negasanta() -> void:
	var def: EnemyDef = _registry.get_enemy("BOSS-NEGA-SANTA")
	_ok(def.is_boss and _approx(def.health, 1400.0) and def.phase_count() == 2, "NEGA-Santa definition has 1400 health and two phases")
	_ok(def.transition_time <= 3.0 and _approx(def.weak_point_multiplier, 1.5), "NEGA-Santa transition <=3 s and weak-point multiplier 1.5")
	var sim := _make_boss_sim("normal")
	sim.motor.god_mode = true
	var boss := _spawn_boss(sim, "BOSS-NEGA-SANTA")
	boss.attack_cooldown = 0.0
	# Arm shot -> parry -> weak point exposed and stagger.
	var arm_telegraph: bool = false
	for _i: int in 30:
		sim.step(DT, InputFrame.new())
		if sim.event_enemy_telegraph and boss.attack_kind == "arm_shot":
			arm_telegraph = true
			break
	_ok(arm_telegraph and _approx(boss.def.telegraph_time, 0.50, 0.001), "NEGA-Santa arm shot telegraphs for 0.5 s")
	var arm_projectile: Projectile = null
	for _i: int in 80:
		sim.step(DT, InputFrame.new())
		for item: Projectile in sim.projectiles.items:
			if item.active and item.owner == "enemy" and item.source_id == "BOSS-NEGA-SANTA":
				arm_projectile = item
				break
		if arm_projectile != null:
			break
	_ok(arm_projectile != null and arm_projectile.parryable and arm_projectile.visual == "arm_shot", "NEGA-Santa fires a parryable arm shot")
	if arm_projectile != null:
		# Place the arm shot right next to the player and open a parry window.
		arm_projectile.position = sim.player_body_center() + Vector3(0.0, 0.0, -1.2)
		sim.motor.aim_at(boss.body_center())
		var parry_input := InputFrame.new()
		parry_input.parry_pressed = true
		sim.step(DT, parry_input)
		_ok(sim.parries >= 1, "parried arm shot counts as a parry")
		_ok(boss.state == EnemyAI.STATE_STAGGER, "parrying an arm shot staggers NEGA-Santa")
		_ok(boss.is_weak_point_exposed(), "parrying an arm shot exposes NEGA-Santa's weak point")
		_ok(arm_projectile.owner == "player" and arm_projectile.reflected, "arm shot is reflected toward the player's aim")
	# Jumpable shockwave through the sim helper and via telegraph cycle.
	sim.motor.god_mode = false
	sim.motor.health = 100.0
	sim.motor.armor = 0.0
	sim.motor.grounded = true
	var hit_grounded: bool = sim.resolve_jumpable_shockwave(boss, Vector3(sim.motor.position.x, 0.05, sim.motor.position.z), 4.5, 16.0)
	_ok(hit_grounded and _approx(sim.motor.health, 84.0), "grounded player takes shockwave damage")
	sim.motor.grounded = false
	sim.motor.health = 100.0
	sim.motor.velocity = Vector3(0.0, 4.0, 0.0)
	_step(sim, 1)
	sim.motor.grounded = false
	var hit_airborne: bool = sim.resolve_jumpable_shockwave(boss, Vector3(sim.motor.position.x, 0.05, sim.motor.position.z), 4.5, 16.0)
	_ok(not hit_airborne and _approx(sim.motor.health, 100.0), "airborne player avoids the shockwave")
	# Weak point + heavy stagger multiplier.
	var hit_sim := _make_boss_sim("normal")
	hit_sim.motor.god_mode = true
	var hit_boss := _spawn_boss(hit_sim, "BOSS-NEGA-SANTA")
	var info: Dictionary = _damage_info(Vector3(0.0, 1.0, 12.0))
	hit_boss.take_damage(hit_sim, 150.0, info)
	_ok(_approx(hit_boss.health, hit_boss.max_health - 150.0), "heavy stagger threshold takes 150 damage before weak-point bonus")
	_ok(hit_boss.state == EnemyAI.STATE_STAGGER and hit_boss.is_weak_point_exposed(), "150 damage triggers heavy stagger and reveals the weak point")
	hit_boss.take_damage(hit_sim, 100.0, info)
	_ok(_approx(hit_boss.health, hit_boss.max_health - 150.0 - 150.0), "weak-point hits take 1.5x damage")
	# Phase transition at 50% health with invulnerability and phase-two adds.
	var phase_sim := _make_boss_sim("normal")
	phase_sim.motor.god_mode = true
	var phase_boss := _spawn_boss(phase_sim, "BOSS-NEGA-SANTA")
	var phase_info: Dictionary = _damage_info(Vector3(0.0, 1.0, 12.0))
	phase_boss.attack_cooldown = 999.0
	phase_boss.take_damage(phase_sim, 800.0, phase_info)
	_ok(phase_boss.phase_index == 1 and _approx(phase_boss.health, 700.0), "boss clamps at the 50% phase threshold instead of dying")
	_ok(phase_boss.invulnerable and phase_boss.phase_transition_left <= 3.0 and phase_boss.phase_transition_left > 0.0, "phase transition grants at most 3 s of invulnerability")
	_ok(phase_sim.event_boss_phase and phase_boss.has_attack_slot == false, "phase transition emits event and releases attack slot")
	var blocked_result: Dictionary = phase_boss.take_damage(phase_sim, 500.0, phase_info)
	_ok(bool(blocked_result["blocked"]) and _approx(phase_boss.health, 700.0), "boss is invulnerable during transition")
	_ok(phase_sim.pending_spawns.size() == 2, "phase two queues two adds")
	_step(phase_sim, 130)
	_ok(not phase_boss.invulnerable and phase_boss.phase_transition_left <= 0.0, "phase transition ends after 2 seconds")
	_ok(phase_sim.enemies.size() >= 3, "phase-two adds are spawned after transition")
	phase_boss.take_damage(phase_sim, 99999.0, phase_info)
	_ok(phase_boss.is_dead() and phase_sim.kills >= 1, "final-phase NEGA-Santa can be killed")


func _test_boss_irondome() -> void:
	var def: EnemyDef = _registry.get_enemy("BOSS-IRON-DOME")
	_ok(def.is_boss and _approx(def.health, 2200.0) and def.phase_count() == 3, "Iron Dome has 2200 health and three phases")
	var sim := _make_boss_sim("normal")
	sim.motor.god_mode = true
	var boss := _spawn_boss(sim, "BOSS-IRON-DOME")
	boss.shield_rotation = 0.0
	_ok(boss.is_vulnerable_from(Vector3(8.0, 1.0, 4.0)), "Iron Dome shield gap is vulnerable along the rotating opening")
	_ok(not boss.is_vulnerable_from(Vector3(-8.0, 1.0, 4.0)), "Iron Dome shield sectors block damage in the opposite direction")
	var info: Dictionary = _damage_info(Vector3(-8.0, 1.0, 4.0))
	_ok(bool(boss.take_damage(sim, 100.0, info)["blocked"]) and _approx(boss.health, 2200.0), "shielded Iron Dome takes no damage")
	var start_rotation: float = boss.shield_rotation
	_step(sim, 30)
	_ok(not is_equal_approx(boss.shield_rotation, start_rotation), "Iron Dome shield sectors rotate over time")
	# Vent opens after its attack cycle.
	boss.shield_rotation = PI
	boss.state = EnemyAI.STATE_ENGAGE
	boss.state_timer = 0.0
	boss.vent_expose_left = 0.0
	sim.release_attack_slot(boss)
	boss.has_attack_slot = false
	boss.attack_slot_kind = ""
	boss.attack_pattern = 0
	boss.attack_cooldown = 0.0
	var telegraphed: bool = false
	for _i: int in 25:
		sim.step(DT, InputFrame.new())
		if sim.event_enemy_telegraph and boss.attack_kind == "artillery":
			telegraphed = true
			break
	_ok(telegraphed and _approx(boss.def.telegraph_time, 1.0, 0.001), "Iron Dome artillery telegraphs for 1.0 s")
	_ok(boss.zone_centers.size() >= 2, "Iron Dome marks multiple artillery rings")
	_step(sim, 62)
	_ok(boss.vent_expose_left > 0.0 and boss.is_weak_point_exposed(), "Iron Dome exposes its heat vent during recovery")
	var vent_info: Dictionary = _damage_info(Vector3(-8.0, 1.0, 4.0))
	var before_health: float = boss.health
	boss.take_damage(sim, 100.0, vent_info)
	_ok(_approx(before_health - boss.health, 150.0), "damage to exposed vent takes 1.5x damage regardless of shield angle")
	# Phase transitions at 66% and 33% with invulnerability and shield summons.
	boss.vent_expose_left = 20.0
	boss.take_damage(sim, 2000.0, vent_info)
	_ok(boss.phase_index == 1 and _approx(boss.health, 2200.0 * 0.66), "Iron Dome clamps at the first phase threshold")
	_ok(boss.invulnerable and boss.phase_transition_left <= 3.0, "first Iron Dome transition is invulnerable for <=3 s")
	_ok(sim.pending_spawns.size() >= 1, "first transition summons Riot Shield support")
	var pending_after_first: int = sim.pending_spawns.size()
	_step(sim, 130)
	_ok(not boss.invulnerable, "first Iron Dome transition completes")
	boss.vent_expose_left = 20.0
	boss.take_damage(sim, 2000.0, vent_info)
	_ok(boss.phase_index == 2 and _approx(boss.health, 2200.0 * 0.33), "Iron Dome clamps at the second phase threshold")
	_ok(sim.pending_spawns.size() + _shield_count(sim) > pending_after_first or sim.pending_spawns.size() >= 1, "second transition summons additional shield support")
	_step(sim, 130)
	_ok(not boss.invulnerable, "second Iron Dome transition completes")
	boss.vent_expose_left = 20.0
	boss.take_damage(sim, 99999.0, vent_info)
	_ok(boss.is_dead(), "Iron Dome can be defeated after third phase begins")


func _shield_count(sim: LevelSim) -> int:
	var count: int = 0
	for enemy: EnemyAI in sim.enemies:
		if not enemy.is_dead() and enemy.def.id == "EN-SHIELD":
			count += 1
	return count


func _test_boss_orbitallance() -> void:
	var def: EnemyDef = _registry.get_enemy("BOSS-ORBITAL-LANCE")
	_ok(def.is_boss and _approx(def.health, 3000.0) and def.phase_count() == 3 and def.armor_plates == 3, "Orbital Lance has 3000 health, three phases, and three armor plates")
	var sim := _make_boss_sim("normal")
	sim.motor.god_mode = true
	var boss := _spawn_boss(sim, "BOSS-ORBITAL-LANCE")
	boss.attack_cooldown = 999.0
	var info: Dictionary = _damage_info(Vector3(0.0, 1.0, 12.0), "bullet", "WPN-CARBINE")
	var first_plate_result: Dictionary = boss.take_damage(sim, 100.0, info)
	_ok(bool(first_plate_result["plate_hit"]) and _approx(boss.health, 3000.0) and boss.plates_remaining == 3, "damage hits the active armor plate before boss health")
	_ok(_approx(boss.plate_healths[2], 20.0), "armor plate tracks its own health")
	boss.take_damage(sim, 50.0, info)
	_ok(boss.plates_remaining == 2 and _approx(boss.health, 3000.0), "breaking one plate advances to the next while core stays protected")
	boss.take_damage(sim, 999.0, info)
	boss.take_damage(sim, 999.0, info)
	_ok(boss.plates_remaining == 0 and boss.core_exposed, "breaking all three armor plates exposes the core")
	_ok(boss.is_weak_point_exposed(), "exposed core is a weak point")
	var result: Dictionary = boss.take_damage(sim, 100.0, info)
	_ok(bool(result["weak_point"]) and _approx(boss.health, 2850.0), "core hits take 1.5x damage")
	# Phase transitions and turret summons.
	var phase_sim := _make_boss_sim("normal")
	phase_sim.motor.god_mode = true
	var phase_boss := _spawn_boss(phase_sim, "BOSS-ORBITAL-LANCE")
	phase_boss.attack_cooldown = 999.0
	phase_boss.take_damage(phase_sim, 9999.0, info)
	phase_boss.take_damage(phase_sim, 9999.0, info)
	phase_boss.take_damage(phase_sim, 9999.0, info)
	_ok(phase_boss.core_exposed and phase_sim.event_boss_phase, "core exposure emits a boss phase event")
	phase_boss.take_damage(phase_sim, 900.0, info)
	_ok(phase_boss.phase_index == 1 and _approx(phase_boss.health, 3000.0 * 0.66), "Orbital Lance clamps at the 66% phase threshold")
	_ok(phase_boss.invulnerable and phase_boss.phase_transition_left <= 3.0, "Orbital phase transition is invulnerable and <=3 s")
	_ok(phase_sim.pending_spawns.size() == 2, "phase transition queues two floating turrets")
	_step(phase_sim, 130)
	_ok(not phase_boss.invulnerable, "first Orbital transition completes")
	phase_boss.take_damage(phase_sim, 1500.0, info)
	_ok(phase_boss.phase_index == 2 and _approx(phase_boss.health, 3000.0 * 0.33), "Orbital Lance clamps at the 33% phase threshold")
	_ok(phase_boss.invulnerable, "second Orbital transition is invulnerable")
	_step(phase_sim, 130)
	_ok(not phase_boss.invulnerable, "second Orbital transition completes")
	# Final phase reflectable projectile sequence.
	phase_boss.attack_pattern = 0
	phase_boss.attack_cooldown = 0.0
	phase_boss.vent_expose_left = 0.0
	for enemy: EnemyAI in phase_sim.enemies:
		if enemy != phase_boss and not enemy.is_dead():
			enemy.attack_cooldown = 999.0
	var reflect_telegraph: bool = false
	for _i: int in 40:
		phase_sim.step(DT, InputFrame.new())
		if phase_sim.event_enemy_telegraph and phase_boss.attack_kind == "reflect_burst":
			reflect_telegraph = true
			break
	_ok(reflect_telegraph, "final phase begins a reflectable projectile sequence")
	var boss_orbs: int = 0
	var parryable_boss_orbs: bool = false
	for _i: int in 120:
		phase_sim.step(DT, InputFrame.new())
		for item: Projectile in phase_sim.projectiles.items:
			if item.active and item.owner == "enemy" and item.source_uid == phase_boss.uid:
				boss_orbs += 1
				if item.parryable:
					parryable_boss_orbs = true
		if parryable_boss_orbs:
			break
	_ok(parryable_boss_orbs, "final phase fires parryable reflectable projectiles")
	phase_boss.take_damage(phase_sim, 99999.0, info)
	_ok(phase_boss.is_dead(), "Orbital Lance can be defeated in phase three")
	# Beam pattern in earlier phase.
	var beam_sim := _make_boss_sim("normal")
	beam_sim.motor.god_mode = true
	var beam_boss := _spawn_boss(beam_sim, "BOSS-ORBITAL-LANCE")
	beam_boss.attack_cooldown = 0.0
	var beam_telegraph: bool = false
	for _i: int in 30:
		beam_sim.step(DT, InputFrame.new())
		if beam_sim.event_enemy_telegraph and beam_boss.attack_kind == "beam":
			beam_telegraph = true
			break
	_ok(beam_telegraph and beam_boss.zone_centers.size() >= 1, "Orbital Lance marks a beam sweep zone with a telegraph")


func _test_campaign_levels() -> void:
	_ok(_registry.campaign_level_ids.size() == 7, "campaign has seven levels")
	var expected_weapon_counts: Dictionary = {"LVL-1-1": 1, "LVL-1-2": 2, "LVL-1-3": 3, "LVL-2-1": 4, "LVL-2-2": 4, "LVL-3-1": 4, "LVL-3-2": 4}
	var expected_bosses: Dictionary = {"LVL-1-3": "BOSS-NEGA-SANTA", "LVL-2-2": "BOSS-IRON-DOME", "LVL-3-2": "BOSS-ORBITAL-LANCE"}
	var seen_music: Dictionary = {}
	for level_id: String in _registry.campaign_level_ids:
		var level: LevelDef = _registry.get_level(level_id)
		_ok(level != null and level.is_valid(), "%s loads and validates" % level_id)
		if level == null:
			continue
		_ok(level.arenas.size() >= 3 and level.arenas.size() <= 5, "%s has 3-5 combat arenas" % level_id)
		_ok(level.secrets.size() >= 2 and level.secrets.size() <= 3, "%s has 2-3 secrets" % level_id)
		_ok(level.music_id == _expected_music_for_level(level_id), "%s maps to its assigned cleared track" % level_id)
		seen_music[level.music_id] = true
		_ok(not seen_music.has("main_menu"), "level %s does not use the menu track" % level_id)
		for arena: LevelDef.ArenaDef in level.arenas:
			_ok(arena.traversal_lanes >= 2 and not arena.vertical_option.is_empty(), "%s/%s has two lanes and a vertical option" % [level_id, arena.id])
			_ok(arena.barrier_ids.size() >= 1, "%s/%s locks exit barriers" % [level_id, arena.id])
			for wave: Dictionary in arena.waves:
				var count: int = 0
				for enemy_entry: Dictionary in wave.get("enemies", []):
					count += int(enemy_entry.get("count", 0))
				_ok(count >= 1 and count <= 12, "%s/%s wave stays within the Normal enemy budget" % [level_id, arena.id])
		var sim := LevelSim.new(_registry, level, "normal", MovementTuning.new())
		_ok(sim.weapons.weapon_ids.size() == int(expected_weapon_counts[level_id]), "%s grants %d weapons in campaign order" % [level_id, int(expected_weapon_counts[level_id])])
		var boss_id: String = String(expected_bosses.get(level_id, ""))
		var found_boss: bool = false
		for arena: LevelDef.ArenaDef in level.arenas:
			for wave: Dictionary in arena.waves:
				for entry: Dictionary in wave.get("enemies", []):
					if String(entry.get("id", "")) == boss_id and not boss_id.is_empty():
						found_boss = true
					var def: EnemyDef = _registry.get_enemy(String(entry.get("id", "")))
					_ok(def != null, "%s references a valid enemy" % level_id)
		if not boss_id.is_empty():
			_ok(found_boss, "%s includes its boss encounter %s" % [level_id, boss_id])
		else:
			_ok(not _contains_any_boss(level), "%s is a non-boss level" % level_id)
	# Vertical slice roster scope: LVL-1-3 uses Trooper, Riot Shield, Snowdrone + boss only.
	var slice_level: LevelDef = _registry.get_level("LVL-1-3")
	var slice_enemy_ids: Dictionary = {}
	for arena: LevelDef.ArenaDef in slice_level.arenas:
		for wave: Dictionary in arena.waves:
			for entry: Dictionary in wave.get("enemies", []):
				slice_enemy_ids[String(entry.get("id", ""))] = true
	_ok(slice_enemy_ids.has("EN-TROOPER") and slice_enemy_ids.has("EN-SHIELD") and slice_enemy_ids.has("EN-DRONE"), "LVL-1-3 includes the three vertical-slice enemies")
	_ok(not slice_enemy_ids.has("EN-HOUND") and not slice_enemy_ids.has("EN-MORTAR") and not slice_enemy_ids.has("EN-OFFICER"), "LVL-1-3 excludes enemies outside the vertical-slice scope")
	_ok(slice_enemy_ids.has("BOSS-NEGA-SANTA"), "LVL-1-3 includes NEGA-Santa")


func _expected_music_for_level(level_id: String) -> String:
	match level_id:
		"LVL-1-1": return "claus"
		"LVL-1-2": return "third_party"
		"LVL-1-3": return "negasanta_atnas"
		"LVL-2-1": return "great_ally"
		"LVL-2-2": return "iron_dome"
		"LVL-3-1": return "idf_theme"
		"LVL-3-2": return "orbital_lance_bossfight"
	return ""


func _contains_any_boss(level: LevelDef) -> bool:
	for arena: LevelDef.ArenaDef in level.arenas:
		for wave: Dictionary in arena.waves:
			for entry: Dictionary in wave.get("enemies", []):
				var def: EnemyDef = _registry.get_enemy(String(entry.get("id", "")))
				if def != null and def.is_boss:
					return true
	return false


func _clear_level_through_simulation(level_id: String, difficulty_id: String = "normal") -> Dictionary:
	var sim := _make_sim_for_level(level_id, difficulty_id)
	sim.motor.god_mode = true
	var max_ticks: int = 60 * 600
	var ticks: int = 0
	var cleared_arenas: Array[String] = []
	var died_ids: Dictionary = {}
	while not sim.complete and ticks < max_ticks:
		var frame := InputFrame.new()
		if not sim.arena_active:
			frame.move = Vector2(0.0, 1.0)
		sim.step(DT, frame)
		for event: Dictionary in sim.frame_events:
			if String(event.get("type", "")) == "arena_cleared":
				var aid: String = String(event.get("arena_id", ""))
				if not cleared_arenas.has(aid):
					cleared_arenas.append(aid)
		if sim.arena_active:
			for enemy: EnemyAI in sim.enemies.duplicate():
				if not enemy.is_dead():
					var enemy_id: String = enemy.def.id
					enemy.take_damage(sim, 99999.0, _damage_info(sim.player_eye_position(), "rail", "WPN-RAIL"))
					if enemy.is_dead():
						died_ids[enemy_id] = int(died_ids.get(enemy_id, 0)) + 1
		ticks += 1
	return {
		"sim": sim,
		"ticks": ticks,
		"cleared_arenas": cleared_arenas,
		"died_ids": died_ids,
		"complete": sim.complete,
	}


func _test_campaign_completion_and_unlocks() -> void:
	var save := SaveService.new()
	var profile_path: String = "user://test_profile_campaign.json"
	if FileAccess.file_exists(profile_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_path))
	if FileAccess.file_exists(profile_path + ".bak"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_path + ".bak"))
	_ok(save.is_level_unlocked("LVL-1-1") and not save.is_level_unlocked("LVL-1-2"), "new profile starts with only LVL-1-1 unlocked")
	for level_id: String in _registry.campaign_level_ids:
		var start_time: int = Time.get_ticks_msec()
		var result: Dictionary = _clear_level_through_simulation(level_id, "normal")
		var elapsed_ms: int = Time.get_ticks_msec() - start_time
		var sim: LevelSim = result["sim"] as LevelSim
		_ok(bool(result["complete"]), "%s completes through normal triggers, gates, and exit" % level_id)
		_ok(int(result["ticks"]) < 60 * 600, "%s completes without timing out (%d ticks)" % [level_id, int(result["ticks"])])
		_ok((result["cleared_arenas"] as Array).size() == sim.level_def.arenas.size(), "%s clears every arena" % level_id)
		var boss_id: String = _registry.campaign_boss_for_level(level_id)
		if not boss_id.is_empty():
			_ok((result["died_ids"] as Dictionary).has(boss_id), "%s defeats its boss %s" % [level_id, boss_id])
		var summary: Dictionary = sim.result_summary()
		summary["discovered_secret_ids"] = []
		_ok(bool(summary["complete"]) and int(summary["kills"]) > 0 and int(summary["secrets_total"]) == 2, "%s results summary has kills and secret totals" % level_id)
		var improved: bool = save.record_result(level_id, "normal", summary, _registry.campaign_level_ids, false)
		_ok(improved, "%s result records as a new best" % level_id)
		var idx: int = _registry.campaign_level_ids.find(level_id)
		if idx + 1 < _registry.campaign_level_ids.size():
			_ok(save.is_level_unlocked(_registry.campaign_level_ids[idx + 1]), "%s completion unlocks the next level" % level_id)
		print("  %s cleared in %d ticks (%.1fs sim, %d ms real), kills=%d" % [level_id, int(result["ticks"]), sim.time_seconds(), elapsed_ms, sim.kills])
	_ok(save.is_level_unlocked("LVL-3-2"), "finishing the campaign unlocks the final level")
	_ok(save.save_to_file(profile_path), "profile saves atomically")
	_ok(FileAccess.file_exists(profile_path), "profile file exists after save")
	var reloaded := SaveService.new()
	_ok(reloaded.load_from_file(profile_path), "saved profile reloads")
	_ok(reloaded.is_level_unlocked("LVL-3-2"), "unlock state persists after reload")
	var best_before: Dictionary = reloaded.best_result("LVL-1-1", "normal")
	_ok(not best_before.is_empty() and int(best_before.get("kills", 0)) > 0, "best result persists per difficulty")
	# A worse result does not overwrite the best; a better result does.
	var worse: Dictionary = {"time_seconds": 9999.0, "score": 1, "grade_id": "D", "secrets_found": 0, "secrets_total": 2}
	_ok(not reloaded.record_result("LVL-1-1", "normal", worse, _registry.campaign_level_ids, false), "worse result is rejected as best")
	_ok(_approx(float(reloaded.best_result("LVL-1-1", "normal").get("score", 0.0)), float(best_before.get("score", 0.0))), "best score is preserved")
	var better: Dictionary = {"time_seconds": 60.0, "score": 99999, "grade_id": "S", "secrets_found": 2, "secrets_total": 2}
	_ok(reloaded.record_result("LVL-1-1", "normal", better, _registry.campaign_level_ids, false), "better result updates best")
	_ok(String(reloaded.best_result("LVL-1-1", "normal").get("grade_id", "")) == "S", "best grade persists per difficulty")
	# Separate difficulties keep separate bests.
	_ok(reloaded.best_result("LVL-1-1", "hard").is_empty(), "difficulty results stay separate")
	reloaded.record_result("LVL-1-1", "hard", {"time_seconds": 120.0, "score": 500, "grade_id": "C", "secrets_found": 1, "secrets_total": 2}, _registry.campaign_level_ids, false)
	_ok(not reloaded.best_result("LVL-1-1", "hard").is_empty() and String(reloaded.best_result("LVL-1-1", "normal").get("grade_id", "")) == "S", "hard result does not overwrite normal result")
	# Modified runs never overwrite best scores.
	_ok(not reloaded.record_result("LVL-1-1", "normal", {"time_seconds": 1.0, "score": 999999, "grade_id": "S"}, _registry.campaign_level_ids, true), "modified run does not submit a best score")
	_ok(_approx(float(reloaded.best_result("LVL-1-1", "normal").get("score", 0.0)), 99999.0), "modified run leaves best score untouched")
	_ok(reloaded.modified_runs_flag and not reloaded.modified_results.is_empty(), "modified run is flagged separately")


func _test_boss_rush() -> void:
	var level: LevelDef = _registry.get_level("MODE_BOSS_RUSH")
	_ok(level != null and level.is_valid(), "Boss Rush level validates")
	if level == null:
		return
	_ok(level.mode == "boss_rush" and level.arenas.size() == 3, "Boss Rush has three boss arenas")
	var result: Dictionary = _clear_level_through_simulation("MODE_BOSS_RUSH", "normal")
	var sim: LevelSim = result["sim"] as LevelSim
	_ok(bool(result["complete"]), "Boss Rush completes through all three boss arenas")
	var died: Dictionary = result["died_ids"]
	_ok(int(died.get("BOSS-NEGA-SANTA", 0)) == 1, "Boss Rush defeats NEGA-Santa")
	_ok(int(died.get("BOSS-IRON-DOME", 0)) == 1, "Boss Rush defeats The Iron Dome")
	_ok(int(died.get("BOSS-ORBITAL-LANCE", 0)) == 1, "Boss Rush defeats The Orbital Lance")
	_ok(sim.complete and (result["cleared_arenas"] as Array).size() == 3, "Boss Rush marks all arenas cleared")
	print("  Boss Rush cleared in %d ticks, kills=%d" % [int(result["ticks"]), sim.kills])


func _test_workshop_rush() -> void:
	var level: LevelDef = _registry.get_level("MODE_WORKSHOP_RUSH")
	_ok(level != null and level.is_valid() and level.mode == "workshop_rush", "Workshop Rush level validates")
	if level == null:
		return
	var sim := _make_sim_for_level("MODE_WORKSHOP_RUSH", "normal")
	sim.motor.god_mode = true
	var ticks: int = 0
	var max_waves_queued: int = 0
	var saw_round_two: bool = false
	while ticks < 60 * 120 and not saw_round_two:
		var frame := InputFrame.new()
		if not sim.arena_active:
			frame.move = Vector2(0.0, 1.0)
		sim.step(DT, frame)
		max_waves_queued = maxi(max_waves_queued, sim.waves_spawned)
		if sim.endless_round >= 2:
			saw_round_two = true
		if sim.arena_active:
			for enemy: EnemyAI in sim.enemies.duplicate():
				if not enemy.is_dead():
					enemy.take_damage(sim, 99999.0, _damage_info(sim.player_eye_position(), "rail", "WPN-RAIL"))
		ticks += 1
	_ok(saw_round_two, "Workshop Rush advances through escalating endless rounds")
	_ok(not sim.complete and not sim.arena_cleared[0], "Workshop Rush never unlocks an exit or completes")
	_ok(sim.arena_active, "Workshop Rush keeps the arena active between rounds")
	_ok(max_waves_queued >= 4, "Workshop Rush queues waves beyond the authored opening waves (max queued=%d)" % max_waves_queued)
	_ok(sim.kills >= 8, "Workshop Rush enemies are defeatable across rounds (kills=%d)" % sim.kills)
	_ok(sim.alive_enemies() <= 16, "Workshop Rush stays under the absolute enemy cap")
	_ok(sim.active_pickups() >= 1, "Workshop Rush drops supply pickups between rounds")
	print("  Workshop Rush reached round %d in %d ticks, kills=%d, active enemies=%d" % [sim.endless_round, ticks, sim.kills, sim.alive_enemies()])


func _finish() -> void:
	if _failures.is_empty():
		print("PASS: M3/M4 boss and campaign tests (%d checks)" % _checks)
		quit(0)
	else:
		for failure: String in _failures:
			push_error("FAIL: %s" % failure)
			print("FAIL: %s" % failure)
		print("FAIL: M3/M4 boss and campaign tests (%d failures, %d checks)" % [_failures.size(), _checks])
		quit(1)
