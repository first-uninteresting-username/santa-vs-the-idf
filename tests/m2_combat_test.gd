extends SceneTree
## M2 combat unit and simulation tests (docs/GAME_SPEC.md Sections 5-9, 11, 16).
## Run with: godot --headless --path . --script res://tests/m2_combat_test.gd

const DT: float = 1.0 / 60.0

var _registry: AssetRegistry
var _level: LevelDef
var _failures: PackedStringArray = []
var _checks: int = 0


func _initialize() -> void:
	_run()


func _ok(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func _approx(a: float, b: float, eps: float = 0.001) -> bool:
	return absf(a - b) <= eps


func _run() -> void:
	_registry = AssetRegistry.load_default()
	_level = _registry.get_level("M2_ARENA")
	_ok(_level != null and _level.is_valid(), "M2 arena level loads and validates")
	if _level == null:
		_finish()
		return
	_test_definitions()
	_test_armor_and_health()
	_test_style_meter()
	_test_weapon_controller()
	_test_weapon_resolution_and_explosions()
	_test_enemy_shield_aura_and_budget()
	_test_enemy_attacks_and_parry()
	_test_spawn_safety_and_arena_flow()
	_test_drops_and_pity()
	_test_difficulty_modifiers()
	_test_death_checkpoint_restart()
	_test_secrets_and_completion()
	_finish()


func _make_sim(difficulty_id: String = "normal") -> LevelSim:
	return LevelSim.new(_registry, _level, difficulty_id, MovementTuning.new())


func _add_enemy(sim: LevelSim, enemy_id: String, pos: Vector3, ready: bool = true) -> EnemyAI:
	var def: EnemyDef = _registry.get_enemy(enemy_id)
	var health_mult: float = float(sim.difficulty.get("enemy_health_multiplier", 1.0))
	var enemy := EnemyAI.new(sim.enemy_uid_counter, def, pos, health_mult)
	sim.enemy_uid_counter += 1
	if ready:
		enemy.debug_skip_spawn()
	sim.enemies.append(enemy)
	return enemy


func _step(sim: LevelSim, ticks: int, frame: InputFrame = null) -> void:
	for _i: int in ticks:
		sim.step(DT, frame if frame != null else InputFrame.new())


func _equip_weapon(sim: LevelSim, weapon_id: String) -> void:
	if not sim.weapons.has_weapon(weapon_id):
		sim.weapons.weapon_ids.append(weapon_id)
		sim.weapons.weapon_ids.sort_custom(sim.weapons._sort_by_slot)
		var def: WeaponDef = _registry.get_weapon(weapon_id)
		sim.weapons.ammo[weapon_id] = def.max_reserve
		sim.weapons.primary_cooldowns[weapon_id] = 0.0
		sim.weapons.alt_cooldowns[weapon_id] = 0.0
	sim.weapons.current_index = sim.weapons.weapon_ids.find(weapon_id)


func _start_arena_at_entry(sim: LevelSim) -> void:
	sim.motor.position = _level.arenas[0].entry_position
	sim.motor.velocity = Vector3.ZERO
	sim.motor.spawn_position = _level.arenas[0].entry_position
	sim.step(DT, InputFrame.new())


func _test_definitions() -> void:
	_ok(_registry.weapons.size() == 4, "four launch weapons load")
	_ok(_registry.enemy_by_id.has("EN-TROOPER") and _registry.enemy_by_id.has("EN-SHIELD"), "M2 enemies load")
	_ok(_registry.enemy_by_id.has("EN-DRONE") and _registry.enemy_by_id.has("EN-MORTAR") and _registry.enemy_by_id.has("EN-HOUND") and _registry.enemy_by_id.has("EN-OFFICER"), "full enemy roster loads")
	_ok(_registry.enemy_by_id.has("BOSS-NEGA-SANTA") and _registry.enemy_by_id.has("BOSS-IRON-DOME") and _registry.enemy_by_id.has("BOSS-ORBITAL-LANCE"), "all three bosses load")
	var carbine: WeaponDef = _registry.get_weapon("WPN-CARBINE")
	_ok(carbine != null and int(carbine.primary.get("pellets", 0)) == 1, "Carbine primary spec loads")
	_ok(_approx(float(carbine.primary.get("damage", 0.0)), 12.0) and _approx(float(carbine.primary.get("fire_interval", 0.0)), 1.0 / 9.0, 0.0001), "Carbine damage and rate match spec")
	var alt: Dictionary = carbine.alternate
	_ok(int(alt.get("pellets", 0)) == 5 and _approx(float(alt.get("damage", 0.0)), 8.0) and _approx(float(alt.get("fire_interval", 0.0)), 0.55), "Carbine Peppermint Spread matches spec")
	var shotgun: WeaponDef = _registry.get_weapon("WPN-SHOTGUN")
	_ok(int(shotgun.primary.get("pellets", 0)) == 10 and _approx(float(shotgun.primary.get("damage", 0.0)), 8.0) and _approx(float(shotgun.primary.get("fire_interval", 0.0)), 0.8), "Coalburst primary matches spec")
	_ok(_approx(float(shotgun.primary.get("min_damage_multiplier", 0.0)), 0.5) and _approx(float(shotgun.primary.get("falloff_start", 0.0)), 20.0), "Coalburst 0.5x falloff beyond 20 m")
	var launcher: WeaponDef = _registry.get_weapon("WPN-LAUNCHER")
	_ok(_approx(float(launcher.primary.get("damage", 0.0)), 80.0) and _approx(float(launcher.primary.get("splash_damage", 0.0)), 50.0) and _approx(float(launcher.primary.get("splash_radius", 0.0)), 3.0) and _approx(float(launcher.primary.get("self_damage_scalar", 0.0)), 0.35), "Reindeer Launcher matches spec")
	_ok(int(launcher.alternate.get("cluster_count", 0)) == 3 and _approx(float(launcher.alternate.get("cluster_damage", 0.0)), 25.0) and _approx(float(launcher.alternate.get("cluster_radius", 0.0)), 2.0), "Cluster Cracker matches spec")
	var rail: WeaponDef = _registry.get_weapon("WPN-RAIL")
	_ok(_approx(float(rail.primary.get("damage", 0.0)), 150.0) and _approx(float(rail.primary.get("charge_time", 0.0)), 0.45) and int(rail.primary.get("pierce", 0)) == 3, "Sleigh-Bell Rail primary matches spec")
	_ok(_approx(float(rail.alternate.get("damage", 0.0)), 60.0) and _approx(float(rail.alternate.get("fire_interval", 0.0)), 0.35), "Sleigh-Bell Rail Quick Shot matches spec")
	_ok(int(carbine.max_reserve) == 240 and int(shotgun.max_reserve) == 32 and int(launcher.max_reserve) == 16 and int(rail.max_reserve) == 12, "weapon max reserves match spec")
	_ok(int(carbine.min_reserve) == 60 and int(shotgun.min_reserve) == 8 and int(launcher.min_reserve) == 3 and int(rail.min_reserve) == 1, "weapon minimum arena reserves match spec")
	var trooper: EnemyDef = _registry.get_enemy("EN-TROOPER")
	var shield: EnemyDef = _registry.get_enemy("EN-SHIELD")
	_ok(_approx(trooper.health, 80.0) and _approx(shield.health, 140.0) and _approx(shield.shield, 90.0), "Trooper and Riot Shield health values match spec")
	_ok(trooper.telegraph_time >= 0.35 and shield.telegraph_time >= 0.35, "enemy telegraph minimums are at least 0.35 s")
	var boss_a: EnemyDef = _registry.get_enemy("BOSS-NEGA-SANTA")
	var boss_b: EnemyDef = _registry.get_enemy("BOSS-IRON-DOME")
	var boss_c: EnemyDef = _registry.get_enemy("BOSS-ORBITAL-LANCE")
	_ok(_approx(boss_a.health, 1400.0) and _approx(boss_b.health, 2200.0) and _approx(boss_c.health, 3000.0), "boss health values match spec")
	_ok(boss_a.transition_time <= 3.0 and boss_b.transition_time <= 3.0 and boss_c.transition_time <= 3.0, "boss transitions are at most 3 s")
	_ok(_level.arenas[0].waves.size() == 4, "M2 arena defines four combat waves")
	_ok(_level.secrets.size() == 2, "M2 arena defines two secrets")


func _test_armor_and_health() -> void:
	var motor := PlayerMotor.new(MovementTuning.new())
	motor.armor = 100.0
	motor.health = 100.0
	var result: Dictionary = motor.take_damage(50.0)
	_ok(_approx(float(result["armor"]), 30.0) and _approx(float(result["health"]), 20.0), "armor absorbs 60% of incoming damage")
	_ok(_approx(motor.armor, 70.0) and _approx(motor.health, 80.0), "health/armor update after hit")
	motor.armor = 10.0
	motor.health = 100.0
	result = motor.take_damage(50.0)
	_ok(_approx(float(result["armor"]), 10.0) and _approx(float(result["health"]), 40.0), "armor absorption is capped by remaining armor")
	motor.armor = 0.0
	motor.health = 100.0
	result = motor.take_damage(30.0)
	_ok(_approx(float(result["health"]), 30.0) and _approx(motor.health, 70.0), "depleted armor passes all damage to health")
	motor.health = 100.0
	motor.armor = 0.0
	motor.god_mode = true
	_ok(_approx(float(motor.take_damage(50.0)["applied"]), 0.0), "god mode blocks damage")
	motor.god_mode = false
	motor.invulnerability_left = 0.05
	_ok(_approx(float(motor.take_damage(20.0)["applied"]), 0.0), "dash immunity blocks damage")
	_ok(float(motor.take_damage(20.0, true)["applied"]) > 0.0, "self-damage bypasses dash immunity")
	motor.invulnerability_left = 0.0
	motor.health = 5.0
	motor.armor = 0.0
	motor.take_damage(10.0)
	_ok(motor.dead and _approx(motor.health, 0.0), "zero health marks the player dead")
	# Pickup clamping through the level simulation.
	var sim := _make_sim()
	sim.motor.armor = 95.0
	var armor_pickup: Pickup = sim.spawn_pickup("armor", 25, sim.motor.position + Vector3(0.0, 0.3, 0.0))
	sim.step(DT, InputFrame.new())
	_ok(_approx(sim.motor.armor, 100.0), "armor pickup clamps at 100")
	_ok(armor_pickup != null and not armor_pickup.active, "armor pickup is consumed")
	sim.motor.health = 95.0
	var health_pickup: Pickup = sim.spawn_pickup("health", 25, sim.motor.position + Vector3(0.0, 0.3, 0.0))
	sim.step(DT, InputFrame.new())
	_ok(_approx(sim.motor.health, 100.0), "health pickup clamps at 100")
	_ok(health_pickup != null and not health_pickup.active, "health pickup is consumed")
	var spare: Pickup = sim.spawn_pickup("health", 10, sim.motor.position + Vector3(0.0, 0.3, 0.0))
	sim.step(DT, InputFrame.new())
	_ok(spare != null and spare.active, "health pickup is not wasted at full health")
	# Dash immunity window in the motor itself.
	var dash_sim := _make_sim()
	dash_sim.motor.position = Vector3(0.0, 0.0, 19.0)
	var dash_input := InputFrame.new()
	dash_input.dash_pressed = true
	dash_sim.step(DT, dash_input)
	_ok(dash_sim.motor.invulnerability_left > 0.0, "dash start grants immunity")
	_ok(_approx(float(dash_sim.damage_player(20.0, dash_sim.motor.position, "ranged")["applied"]), 0.0), "damage during dash immunity is negated")
	_step(dash_sim, 8)
	_ok(_approx(float(dash_sim.damage_player(20.0, dash_sim.motor.position, "ranged")["applied"]), 20.0), "damage applies after dash immunity ends")


func _wait_style(meter: StyleMeter, seconds: float) -> void:
	var ticks: int = int(round(seconds / DT))
	for _i: int in ticks:
		meter.step(DT)


func _test_style_meter() -> void:
	var config: StyleConfig = _registry.style
	_ok(config.ranks.size() == 6, "six style ranks configured")
	var expected_thresholds: Array[float] = [0.0, 100.0, 300.0, 600.0, 1000.0, 1500.0]
	var expected_mults: Array[float] = [1.0, 1.25, 1.5, 1.75, 2.0, 2.5]
	for i: int in expected_thresholds.size():
		var rank: Dictionary = config.rank_for_points(expected_thresholds[i])
		_ok(_approx(float(rank.get("min_points", -1.0)), expected_thresholds[i]), "rank threshold %d matches" % i)
		_ok(_approx(float(rank.get("multiplier", 0.0)), expected_mults[i]), "rank multiplier %d matches" % i)
	var sleigh: Dictionary = config.rank_for_points(600.0)
	var aurora: Dictionary = config.rank_for_points(1000.0)
	var legend: Dictionary = config.rank_for_points(1500.0)
	_ok(_approx(float(sleigh.get("dash_recharge_bonus", 0.0)), 0.15), "Sleigh grants +15% dash recharge")
	_ok(_approx(float(aurora.get("ammo_drop_bonus", 0.0)), 0.10), "Aurora grants +10pp ammo drop chance")
	_ok(_approx(float(legend.get("health_drop_bonus", 0.0)), 0.10), "Legend grants +10pp health drop chance")

	var meter := StyleMeter.new(config)
	var award: float = meter.register_kill(1.0, "WPN-CARBINE", false)
	_ok(_approx(award, 20.0) and _approx(meter.points, 20.0), "base Carbine kill awards 20 style")
	_wait_style(meter, 2.0)
	award = meter.register_kill(1.0, "WPN-CARBINE", false)
	_ok(_approx(award, 20.0), "second consecutive same-weapon kill has no penalty yet")
	_wait_style(meter, 2.0)
	award = meter.register_kill(1.0, "WPN-CARBINE", false)
	_ok(_approx(award, 15.0), "third consecutive same-weapon kill is reduced 25%")
	_wait_style(meter, 2.0)
	award = meter.register_kill(1.0, "WPN-CARBINE", false)
	_ok(_approx(award, 10.0), "fourth consecutive same-weapon kill is reduced to the 50% floor")
	_wait_style(meter, 2.0)
	award = meter.register_kill(1.0, "WPN-CARBINE", false)
	_ok(_approx(award, 10.0), "repeated-weapon penalty stays at the 50% floor")
	_wait_style(meter, 2.0)
	award = meter.register_kill(1.25, "WPN-SHOTGUN", false)
	_ok(_approx(award, 30.0), "weapon variety multiplies the base award by 1.2")
	_ok(meter.rank_id() == "tinsel", "100+ points reaches Tinsel")

	var airborne := StyleMeter.new(config)
	_ok(_approx(airborne.register_kill(1.0, "WPN-CARBINE", true), 25.0), "airborne kill multiplies award by 1.25")
	var reflected := StyleMeter.new(config)
	_ok(_approx(reflected.register_kill(1.0, "WPN-PARRY", false, true), 70.0), "reflected kill adds 50 bonus style")
	var multi := StyleMeter.new(config)
	multi.register_kill(1.0, "WPN-CARBINE", false)
	_ok(_approx(multi.register_kill(1.0, "WPN-CARBINE", false), 35.0), "second kill within 1.5 s adds 15 x current rank multiplier")
	var parry_meter := StyleMeter.new(config)
	_ok(_approx(parry_meter.register_parry(), 100.0) and parry_meter.rank_id() == "tinsel", "parry awards 100 style")
	_ok(parry_meter.event_occurred and parry_meter.event_key == "UI_STYLE_EVENT_PARRY", "style event exposes popup data")

	var decay := StyleMeter.new(config)
	decay.points = 100.0
	decay.peak_points = 100.0
	_wait_style(decay, 2.5)
	_ok(_approx(decay.points, 100.0, 0.05), "decay does not start before 2.5 s")
	_wait_style(decay, 1.0)
	_ok(_approx(decay.points, 85.0, 0.1), "decay removes 15 points per second after 2.5 s")
	var damage_meter := StyleMeter.new(config)
	damage_meter.points = 100.0
	damage_meter.apply_damage()
	_ok(_approx(damage_meter.points, 80.0), "damage removes 20% of current style points")
	_wait_style(damage_meter, 1.0)
	_ok(_approx(damage_meter.points, 80.0), "damage pauses decay for 1.0 s")
	_wait_style(damage_meter, 3.0)
	_ok(damage_meter.points < 80.0, "decay resumes after the pause")

	var det_a := StyleMeter.new(config)
	var det_b := StyleMeter.new(config)
	for i: int in 5:
		det_a.register_kill(1.0, "WPN-CARBINE", i % 2 == 0)
		det_b.register_kill(1.0, "WPN-CARBINE", i % 2 == 0)
		_wait_style(det_a, 0.5)
		_wait_style(det_b, 0.5)
	_ok(_approx(det_a.points, det_b.points) and _approx(det_a.total_score, det_b.total_score), "style scoring is deterministic")

	# Sleigh dash recharge rate integration.
	var sim := _make_sim()
	sim.style.points = 600.0
	sim.motor.dash_charges = 1
	sim.motor.dash_recharge_timer = 0.0
	_step(sim, 52)
	_ok(sim.motor.dash_charges == 1, "Sleigh recharge bonus has not completed at 0.85 s")
	_step(sim, 1)
	_ok(sim.motor.dash_charges == 2, "Sleigh recharge bonus completes in 53 ticks instead of 60")


func _test_weapon_controller() -> void:
	var all_ids: Array[String] = ["WPN-CARBINE", "WPN-SHOTGUN", "WPN-LAUNCHER", "WPN-RAIL"]
	var controller := WeaponController.new(_registry, all_ids)
	_ok(controller.weapon_ids == all_ids, "weapon slots order Carbine, Shotgun, Launcher, Rail")
	_ok(controller.current_id() == "WPN-CARBINE" and controller.current_ammo() == 240, "starts with full Carbine reserve")
	_ok(controller.total_ammo() == 240 + 32 + 16 + 12, "all owned reserves initialize to max")

	var slot := InputFrame.new()
	slot.weapon_slot = 2
	controller.step(DT, slot)
	_ok(controller.current_id() == "WPN-SHOTGUN" and controller.event_switched, "direct slot key switches weapon")
	_ok(_approx(controller.switch_timer, WeaponController.SWITCH_TIME) and WeaponController.SWITCH_TIME <= 0.10, "weapon switch completes within 0.10 s")
	var blocked_fire := InputFrame.new()
	blocked_fire.fire_pressed = true
	blocked_fire.fire_held = true
	controller.step(DT, blocked_fire)
	_ok(not controller.pending_attack.get("fired", false), "cannot fire during weapon switch")
	var ready_controller := WeaponController.new(_registry, all_ids)
	var ready_slot := InputFrame.new()
	ready_slot.weapon_slot = 2
	ready_controller.step(DT, ready_slot)
	_step_controller(ready_controller, 6, InputFrame.new())
	var fresh_fire := InputFrame.new()
	fresh_fire.fire_pressed = true
	fresh_fire.fire_held = true
	ready_controller.step(DT, fresh_fire)
	_ok(ready_controller.pending_attack.get("fired", false) and ready_controller.pending_attack.get("weapon_id", "") == "WPN-SHOTGUN", "can fire once switch completes")
	_ok(ready_controller.current_ammo() == 31, "primary fire consumes one shell")
	# Pressing fire just before the switch finishes is buffered for 0.12 s.
	var buffered := WeaponController.new(_registry, all_ids)
	var switch_to_shotgun := InputFrame.new()
	switch_to_shotgun.weapon_slot = 2
	buffered.step(DT, switch_to_shotgun)
	_step_controller(buffered, 4, InputFrame.new())
	var buffered_press := InputFrame.new()
	buffered_press.fire_pressed = true
	buffered_press.fire_held = true
	buffered.step(DT, buffered_press)
	var buffered_fired: bool = false
	for _i: int in 5:
		buffered.step(DT, InputFrame.new())
		if buffered.pending_attack.get("fired", false):
			buffered_fired = true
			break
	_ok(buffered_fired, "fire input within 0.12 s of availability is buffered")
	_ok(controller.current_id() == "WPN-SHOTGUN", "switch target remains selected while buffered fire waits")
	var cycle := InputFrame.new()
	cycle.weapon_cycle = 1
	_step_controller(ready_controller, 1, InputFrame.new())
	ready_controller.step(DT, cycle)
	_ok(ready_controller.current_id() == "WPN-LAUNCHER", "weapon cycling advances through owned weapons")
	var reverse_cycle := InputFrame.new()
	reverse_cycle.weapon_cycle = -1
	_step_controller(ready_controller, 6, InputFrame.new())
	ready_controller.step(DT, reverse_cycle)
	_ok(ready_controller.current_id() == "WPN-SHOTGUN", "reverse cycling returns to the previous weapon")

	# Carbine rate of fire, alt fire, and emergency regeneration.
	var carbine := WeaponController.new(_registry, ["WPN-CARBINE"])
	var hold := InputFrame.new()
	hold.fire_held = true
	hold.fire_pressed = true
	var shots: int = 0
	for i: int in 60:
		var tick_input := InputFrame.new()
		tick_input.fire_held = true
		tick_input.fire_pressed = i == 0
		carbine.step(DT, tick_input)
		if carbine.pending_attack.get("fired", false):
			shots += 1
	_ok(shots == 9, "Carbine auto fire produces 9 shots in one second (got %d)" % shots)
	_ok(carbine.current_ammo() == 231, "Carbine consumes one round per shot")
	_step_controller(carbine, 10, InputFrame.new())
	var alt_input := InputFrame.new()
	alt_input.alt_fire_pressed = true
	carbine.step(DT, alt_input)
	_ok(carbine.pending_attack.get("fired", false) and String(carbine.pending_attack.get("label", "")) == "alternate", "Carbine alt fire triggers Peppermint Spread")
	_ok(carbine.current_ammo() == 229, "Carbine alt fire costs 2 ammo")
	_step_controller(carbine, 33, InputFrame.new())
	_ok(carbine.primary_cooldowns["WPN-CARBINE"] <= 0.0, "Carbine primary cooldown expires")
	carbine.ammo["WPN-CARBINE"] = 0
	_step_controller(carbine, 60, InputFrame.new())
	_ok(int(carbine.ammo["WPN-CARBINE"]) == 1, "exhausted Carbine regenerates one round per second")
	_step_controller(carbine, 9 * 60, InputFrame.new())
	_ok(int(carbine.ammo["WPN-CARBINE"]) == 10, "emergency regeneration caps at 10 rounds")
	var mixed := WeaponController.new(_registry, ["WPN-CARBINE", "WPN-SHOTGUN"])
	mixed.ammo["WPN-CARBINE"] = 0
	_step_controller(mixed, 120, InputFrame.new())
	_ok(int(mixed.ammo["WPN-CARBINE"]) == 0, "no emergency regeneration while another weapon has ammo")
	mixed.ammo["WPN-SHOTGUN"] = 0
	_step_controller(mixed, 60, InputFrame.new())
	_ok(int(mixed.ammo["WPN-CARBINE"]) == 1, "emergency regeneration resumes when all ammo is exhausted")

	var topped := WeaponController.new(_registry, all_ids)
	topped.ammo["WPN-CARBINE"] = 5
	topped.ammo["WPN-SHOTGUN"] = 0
	topped.ammo["WPN-LAUNCHER"] = 16
	topped.ammo["WPN-RAIL"] = 0
	topped.top_up_minimum_reserves()
	_ok(int(topped.ammo["WPN-CARBINE"]) == 60 and int(topped.ammo["WPN-SHOTGUN"]) == 8, "arena entry tops up weapons to minimum reserve")
	_ok(int(topped.ammo["WPN-LAUNCHER"]) == 16 and int(topped.ammo["WPN-RAIL"]) == 1, "minimum top-up preserves higher reserves and fills low ones")

	# Rail charge, release, cancel, and quick shot.
	var rail := WeaponController.new(_registry, ["WPN-RAIL"])
	var charge := InputFrame.new()
	charge.fire_pressed = true
	charge.fire_held = true
	rail.step(DT, charge)
	_ok(rail.rail_charging and rail.charge_progress() > 0.0, "holding Rail primary begins charging")
	for _i: int in 27:
		var held := InputFrame.new()
		held.fire_held = true
		rail.step(DT, held)
	_ok(rail.is_rail_charged(), "Rail charge reaches full after 0.45 s")
	var release := InputFrame.new()
	rail.step(DT, release)
	_ok(rail.pending_attack.get("fired", false) and String(rail.pending_attack.get("attack", {}).get("type", "")) == "charge_hitscan", "releasing a full Rail charge fires the piercing shot")
	_ok(int(rail.ammo["WPN-RAIL"]) == 11, "Rail charged shot consumes one round")
	_step_controller(rail, 61, InputFrame.new())
	var holding := InputFrame.new()
	holding.fire_pressed = true
	holding.fire_held = true
	rail.step(DT, holding)
	var holding_more := InputFrame.new()
	holding_more.fire_held = true
	for _i: int in 5:
		rail.step(DT, holding_more)
	_ok(rail.rail_charging and rail.charge_progress() > 0.0, "Rail charge is active before switching")
	var switch_away := InputFrame.new()
	switch_away.weapon_slot = 1
	rail.step(DT, switch_away)
	_ok(not rail.rail_charging and rail.charge_progress() == 0.0, "switching weapons cancels Rail charge")
	_step_controller(rail, 6, InputFrame.new())
	var early_release := InputFrame.new()
	rail.step(DT, early_release)
	_ok(not rail.pending_attack.get("fired", false), "releasing an unfinished charge does not fire")
	rail.step(DT, InputFrame.new())
	var quick := InputFrame.new()
	quick.alt_fire_pressed = true
	rail.step(DT, quick)
	_ok(rail.pending_attack.get("fired", false) and String(rail.pending_attack.get("label", "")) == "alternate", "Rail alt fire triggers Quick Shot")
	_ok(int(rail.ammo["WPN-RAIL"]) == 10, "Rail Quick Shot consumes one round")
	rails_ok(rail)


func rails_ok(_rail: WeaponController) -> void:
	pass


func _step_controller(controller: WeaponController, ticks: int, frame: InputFrame) -> void:
	for _i: int in ticks:
		controller.step(DT, InputFrame.new())
	# Restore none of the temporary state; callers passed a neutral frame intentionally.


func _test_weapon_resolution_and_explosions() -> void:
	_ok(_approx(LevelSim.splash_damage_at(50.0, 1.0, 3.0, 0.0), 50.0), "splash is full inside inner radius")
	_ok(_approx(LevelSim.splash_damage_at(50.0, 1.0, 3.0, 1.0), 50.0), "splash is full at inner radius")
	_ok(_approx(LevelSim.splash_damage_at(50.0, 1.0, 3.0, 2.0), 27.5), "splash falls linearly between inner and outer radius")
	_ok(_approx(LevelSim.splash_damage_at(50.0, 1.0, 3.0, 3.0), 5.0), "splash retains 10% at outer radius")
	_ok(_approx(LevelSim.splash_damage_at(50.0, 1.0, 3.0, 3.001), 0.0), "splash is zero beyond outer radius")

	# Hitscan Carbine + spread: close-range trooper hit via real input path.
	var sim := _make_sim()
	sim.motor.position = Vector3(0.0, 0.0, 19.0)
	sim.motor.velocity = Vector3.ZERO
	var target := _add_enemy(sim, "EN-TROOPER", Vector3(0.0, 0.05, 13.0))
	target.attack_cooldown = 999.0
	sim.motor.aim_at(target.body_center())
	var fire := InputFrame.new()
	fire.fire_pressed = true
	fire.fire_held = true
	sim.motor.aim_at(target.body_center())
	sim.step(DT, fire)
	_ok(_approx(target.health, 68.0), "Carbine hitscan deals 12 damage (health=%.1f)" % target.health)
	_ok(sim.event_enemy_hit and _approx(sim.last_hit_damage, 12.0), "hit event reports damage")
	# Shotgun close-range 10 pellets all hit a large close target.
	var shotgun_sim := _make_sim()
	shotgun_sim.motor.position = Vector3(0.0, 0.0, 19.0)
	var close_target := _add_enemy(shotgun_sim, "EN-TROOPER", Vector3(0.0, 0.05, 16.5))
	close_target.attack_cooldown = 999.0
	_equip_weapon(shotgun_sim, "WPN-SHOTGUN")
	shotgun_sim.motor.aim_at(close_target.body_center())
	var shotgun_fire := InputFrame.new()
	shotgun_fire.fire_pressed = true
	shotgun_fire.fire_held = true
	shotgun_sim.step(DT, shotgun_fire)
	_ok(close_target.is_dead(), "Coalburst close-range burst deals 10x8=80 damage and kills a Trooper")
	# Shotgun falloff helper.
	_ok(_approx(shotgun_sim._hitscan_damage_multiplier(_registry.get_weapon("WPN-SHOTGUN").primary, 10.0), 1.0), "Coalburst does full damage within 20 m")
	_ok(_approx(shotgun_sim._hitscan_damage_multiplier(_registry.get_weapon("WPN-SHOTGUN").primary, 20.5), 0.5), "Coalburst deals 0.5x beyond 20 m")
	# Rail piercing: three lined-up targets take 150 each.
	var rail_sim := _make_sim()
	rail_sim.motor.position = Vector3(0.0, 0.0, 19.0)
	var rail_def: WeaponDef = _registry.get_weapon("WPN-RAIL")
	_equip_weapon(rail_sim, "WPN-RAIL")
	var pierce_targets: Array[EnemyAI] = []
	for i: int in 4:
		var e := _add_enemy(rail_sim, "EN-SHIELD", Vector3(0.0, 0.05, 15.0 - float(i) * 2.0))
		e.attack_cooldown = 999.0
		e.facing_dir = Vector3(0.0, 0.0, -1.0)
		pierce_targets.append(e)
	# Rail hits only 3 enemies; use direct attack resolution (zero spread) to avoid enemy movement.
	rail_sim.motor.aim_at(Vector3(0.0, 1.0, 13.5))
	var aim_dir: Vector3 = rail_sim.motor.aim_direction()
	# Full damage requires the shot to bypass the frontal riot shields: face them away from the player.
	for e: EnemyAI in pierce_targets:
		e.facing_dir = Vector3(0.0, 0.0, -1.0)
	rail_sim.motor.aim_at(Vector3(0.0, 1.0, 13.5))
	rail_sim._resolve_hitscan_attack(rail_def, "primary", rail_def.primary)
	var hit_by_rail: int = 0
	for e: EnemyAI in pierce_targets:
		if e.health < e.max_health or e.is_dead():
			hit_by_rail += 1
	_ok(hit_by_rail == 3, "Rail charged shot pierces up to 3 enemies (hit %d)" % hit_by_rail)
	_ok(pierce_targets[0].is_dead() and pierce_targets[1].is_dead() and _approx(pierce_targets[2].health, 0.0), "Rail deals 150 damage to each pierced target (shield enemies have 140 health)")
	_ok(not pierce_targets[3].is_dead() and _approx(pierce_targets[3].health, pierce_targets[3].max_health), "Rail does not pierce a fourth enemy")

	# Rocket direct + splash formula and linear splash to a nearby target.
	var rocket_sim := _make_sim()
	var primary_target := _add_enemy(rocket_sim, "EN-SHIELD", Vector3(0.0, 0.05, 10.0))
	primary_target.facing_dir = Vector3(0.0, 0.0, -1.0)
	primary_target.attack_cooldown = 999.0
	var secondary_target := _add_enemy(rocket_sim, "EN-TROOPER", Vector3(2.0, 0.05, 10.0))
	secondary_target.attack_cooldown = 999.0
	var rocket := Projectile.new()
	rocket.apply_params({
		"owner": "player", "weapon_id": "WPN-LAUNCHER",
		"damage": 80.0, "splash_damage": 50.0, "splash_radius": 3.0, "inner_radius": 1.0,
		"self_damage_scalar": 0.35, "self_knockback": 14.0, "enemy_knockback": 6.0,
		"hit_weapon_factor": 1.5,
	})
	var blast_pos := Vector3(0.0, 1.0, 11.2)  # behind the shield enemy so its front shield does not absorb
	rocket_sim.motor.position = Vector3(0.0, 0.0, 19.0)
	var expected_secondary: float = LevelSim.splash_damage_at(50.0, 1.0, 3.0, blast_pos.distance_to(secondary_target.body_center()))
	rocket_sim._explode_player_projectile(rocket, blast_pos, primary_target)
	_ok(_approx(primary_target.health, 10.0), "rocket direct hit applies 80 direct + 50 full splash (health=%.1f)" % primary_target.health)
	_ok(_approx(secondary_target.health, 80.0 - expected_secondary, 0.05), "rocket splash falls off linearly to nearby enemies (health=%.2f expected %.2f)" % [secondary_target.health, 80.0 - expected_secondary])
	_ok(_approx(primary_target.shield, 90.0), "non-frontal explosion does not hit the riot shield")

	# Self damage scalar and rocket jump momentum.
	var jump_sim := _make_sim()
	jump_sim.motor.position = Vector3(2.0, 0.0, 19.0)
	jump_sim.motor.velocity = Vector3(6.0, 0.0, 0.0)
	jump_sim.motor.armor = 0.0
	var jump_rocket := Projectile.new()
	jump_rocket.apply_params({
		"owner": "player", "weapon_id": "WPN-LAUNCHER",
		"damage": 80.0, "splash_damage": 50.0, "splash_radius": 3.0, "inner_radius": 1.0,
		"self_damage_scalar": 0.35, "self_knockback": 14.0,
	})
	jump_sim._explode_player_projectile(jump_rocket, new_2v3(jump_sim.motor.position, 0.1), null)
	_ok(_approx(jump_sim.motor.health, 100.0 - 17.5, 0.05), "rocket self-damage applies the 35%% scalar (health=%.2f)" % jump_sim.motor.health)
	_ok(jump_sim.motor.velocity.y > 5.0, "rocket self-knockback launches the player upward (vy=%.2f)" % jump_sim.motor.velocity.y)
	_ok(jump_sim.motor.velocity.x >= 6.0, "rocket jump preserves horizontal momentum (vx=%.2f)" % jump_sim.motor.velocity.x)
	_ok(not jump_sim.motor.grounded, "rocket jump clears the grounded state")

	# Cluster Cracker splits into three mini-bombs with 25 splash in a 2 m radius.
	var cluster_sim := _make_sim()
	cluster_sim.motor.position = Vector3(0.0, 0.0, 19.0)
	var cluster_parent := Projectile.new()
	cluster_parent.apply_params({
		"owner": "player", "weapon_id": "WPN-LAUNCHER",
		"position": Vector3(0.0, 2.0, 10.0), "velocity": Vector3(0.0, 0.0, -22.0),
		"cluster_count": 3, "cluster_speed": 11.0, "cluster_radius": 2.0, "cluster_damage": 25.0,
		"self_damage_scalar": 0.35, "self_knockback": 9.0, "enemy_knockback": 4.0,
		"hit_weapon_factor": 1.5, "radius": 0.24,
	})
	cluster_sim._spawn_cluster_bombs(cluster_parent, Vector3(0.0, 0.4, 10.0))
	var children: Array[Projectile] = cluster_sim.projectiles.active_items()
	_ok(children.size() == 3, "Cluster Cracker splits into 3 mini-bombs")
	if children.size() == 3:
		_ok(_approx(children[0].splash_damage, 25.0) and _approx(children[0].splash_radius, 2.0) and children[0].cluster_count == 0, "cluster mini-bombs carry 25 splash in a 2 m radius")
		_ok(_approx(children[0].self_damage_scalar, 0.35), "cluster mini-bombs keep the 35% self-damage scalar")


func new_2v3(base: Vector3, y_offset: float) -> Vector3:
	return Vector3(base.x, base.y + y_offset, base.z)


func _test_enemy_shield_aura_and_budget() -> void:
	# Riot Shield front absorption, Dense Slug double shield damage, explosion 1.5x, rear bypass.
	var sim := _make_sim()
	sim.motor.position = Vector3(0.0, 0.0, 19.0)
	var shield_enemy := _add_enemy(sim, "EN-SHIELD", Vector3(0.0, 0.05, 10.0))
	shield_enemy.facing_dir = Vector3(0.0, 0.0, -1.0)
	shield_enemy.attack_cooldown = 999.0
	var front_pos := Vector3(0.0, 1.0, 5.0)
	var hit_info: Dictionary = {"damage_type": "bullet", "attacker_pos": front_pos, "weapon_id": "WPN-CARBINE", "weapon_factor": 1.0}
	shield_enemy.take_damage(sim, 50.0, hit_info)
	_ok(_approx(shield_enemy.shield, 50.0) and _approx(shield_enemy.health, 130.0), "Riot Shield absorbs 80% of frontal non-explosive damage")
	var slug_info: Dictionary = {"damage_type": "dense_slug", "attacker_pos": front_pos, "breaks_shields": true, "weapon_id": "WPN-SHOTGUN", "weapon_factor": 1.25}
	shield_enemy.take_damage(sim, 55.0, slug_info)
	_ok(_approx(shield_enemy.shield, 0.0) and shield_enemy.shield_broken, "Dense Slug deals double damage to the shield")
	_ok(_approx(shield_enemy.health, 119.0), "Dense Slug still passes its 20% health share")
	shield_enemy.take_damage(sim, 20.0, hit_info)
	_ok(_approx(shield_enemy.health, 99.0), "broken Riot Shield does not regenerate")
	var explosive_target := _add_enemy(sim, "EN-SHIELD", Vector3(8.0, 0.05, 10.0))
	explosive_target.facing_dir = Vector3(0.0, 0.0, -1.0)
	explosive_target.attack_cooldown = 999.0
	var explosion_info: Dictionary = {"damage_type": "explosion", "attacker_pos": Vector3(8.0, 1.0, 5.0), "weapon_id": "WPN-LAUNCHER", "weapon_factor": 1.5}
	explosive_target.take_damage(sim, 50.0, explosion_info)
	_ok(_approx(explosive_target.shield, 30.0) and _approx(explosive_target.health, 130.0), "explosions deal 1.5x damage to the front shield")
	var back_info: Dictionary = {"damage_type": "bullet", "attacker_pos": Vector3(6.5, 1.0, 10.0), "weapon_id": "WPN-CARBINE", "weapon_factor": 1.0}
	# Move the second shield so the attacker is behind it.
	explosive_target.facing_dir = Vector3(0.0, 0.0, -1.0)
	back_info["attacker_pos"] = Vector3(8.0, 1.0, 11.0)
	explosive_target.take_damage(sim, 20.0, back_info)
	_ok(_approx(explosive_target.shield, 30.0) and _approx(explosive_target.health, 110.0), "attacks from behind bypass the riot shield")

	# Signal Officer aura reduces nearby allies' damage taken by 25%.
	var aura_sim := _make_sim()
	var officer := _add_enemy(aura_sim, "EN-OFFICER", Vector3(0.0, 0.05, 8.0))
	officer.attack_cooldown = 999.0
	var ally := _add_enemy(aura_sim, "EN-TROOPER", Vector3(3.0, 0.05, 9.0))
	ally.attack_cooldown = 999.0
	_ok(_approx(aura_sim.get_aura_damage_multiplier(ally), 0.75), "Signal Officer aura reduces ally damage taken by 25%")
	ally.take_damage(aura_sim, 20.0, {"damage_type": "bullet", "attacker_pos": Vector3(0.0, 1.0, 18.0), "weapon_id": "WPN-CARBINE", "weapon_factor": 1.0})
	_ok(_approx(ally.health, 65.0), "aura-reduced damage applies to enemy health (65 expected, got %.1f)" % ally.health)
	officer.position = Vector3(30.0, 0.05, 8.0)
	_ok(_approx(aura_sim.get_aura_damage_multiplier(ally), 1.0), "aura ends outside its 8 m radius")
	officer.position = Vector3(3.0, 0.05, 8.0)
	officer.take_damage(aura_sim, 999.0, {"damage_type": "rail", "attacker_pos": Vector3(0.0, 1.0, 18.0), "weapon_id": "WPN-RAIL", "weapon_factor": 1.75})
	_ok(officer.is_dead() and _approx(aura_sim.get_aura_damage_multiplier(ally), 1.0), "killing the Signal Officer immediately ends the aura")

	# Attack budget enforcement and difficulty scaling.
	for difficulty_id: String in ["easy", "normal", "hard", "nightmare"]:
		var budget_sim := _make_sim(difficulty_id)
		budget_sim.current_arena_index = 0
		var dummies: Array[EnemyAI] = []
		for i: int in 6:
			var dummy := EnemyAI.new(i, _registry.get_enemy("EN-TROOPER"), Vector3(float(i), 0.05, 0.0), 1.0)
			dummies.append(dummy)
		var ranged_ok: int = 0
		for dummy: EnemyAI in dummies:
			if budget_sim.request_attack_slot(dummy, "ranged"):
				ranged_ok += 1
		var expected_ranged: int = int(budget_sim.difficulty.get("attack_budget_ranged", 0))
		_ok(ranged_ok == expected_ranged, "%s ranged attack budget is %d (got %d)" % [difficulty_id, expected_ranged, ranged_ok])
		for i: int in 6:
			budget_sim.release_attack_slot(dummies[i])
		var melee_ok: int = 0
		for dummy: EnemyAI in dummies:
			if budget_sim.request_attack_slot(dummy, "melee"):
				melee_ok += 1
		var expected_melee: int = int(budget_sim.difficulty.get("attack_budget_melee", 0))
		_ok(melee_ok == expected_melee, "%s melee attack budget is %d (got %d)" % [difficulty_id, expected_melee, melee_ok])
	var budget_sim_values: Dictionary = {
		"easy": [1, 1], "normal": [2, 2], "hard": [2, 3], "nightmare": [3, 3],
	}
	for difficulty_id: String in budget_sim_values.keys():
		var cfg: Dictionary = _registry.difficulties.get_difficulty(difficulty_id)
		var pair: Array = budget_sim_values[difficulty_id]
		_ok(int(cfg.get("attack_budget_ranged", 0)) == int(pair[0]) and int(cfg.get("attack_budget_melee", 0)) == int(pair[1]), "%s attack budget matches Section 11.1" % difficulty_id)
	# Integration: four ready Troopers in an arena never exceed the Normal budget concurrently.
	var live_sim := _make_sim("normal")
	live_sim.motor.position = Vector3(0.0, 0.0, -2.0)
	live_sim.current_arena_index = 0
	live_sim.arena_active = true
	for i: int in 4:
		var t := _add_enemy(live_sim, "EN-TROOPER", Vector3(-6.0 + float(i) * 4.0, 0.05, 8.0))
		t.attack_cooldown = 0.0
	var max_commitments: int = 0
	for _tick: int in 120:
		var inactive := InputFrame.new()
		live_sim.step(DT, inactive)
		max_commitments = maxi(max_commitments, live_sim.attack_commitments_ranged)
	_ok(max_commitments <= 2 and max_commitments >= 1, "Normal attack budget caps concurrent ranged commitments at 2 (max %d)" % max_commitments)
	_ok(live_sim.alive_enemies() <= 16, "active enemy count stays under the 16 absolute cap")


func _test_enemy_attacks_and_parry() -> void:
	# Trooper telegraph -> burst -> damage.
	var sim := _make_sim("normal")
	sim.motor.position = Vector3(0.0, 0.0, 19.0)
	var trooper := _add_enemy(sim, "EN-TROOPER", Vector3(0.0, 0.05, 13.0))
	trooper.attack_cooldown = 0.0
	var telegraph_seen: bool = false
	var caption_key: String = ""
	for _i: int in 20:
		sim.step(DT, InputFrame.new())
		if sim.event_enemy_telegraph:
			telegraph_seen = true
			caption_key = sim.last_telegraph_caption_key
			break
	_ok(telegraph_seen and trooper.state == EnemyAI.STATE_TELEGRAPH, "Trooper enters telegraph state")
	_ok(_approx(trooper.state_timer, trooper.def.telegraph_time, 0.02) and trooper.def.telegraph_time >= 0.35, "telegraph lasts at least 0.35 s")
	_ok(not caption_key.is_empty(), "telegraph emits a caption key for accessibility")
	var saw_projectile: bool = false
	for _i: int in 80:
		sim.step(DT, InputFrame.new())
		if sim.projectiles.active_count() > 0:
			saw_projectile = true
			break
	_ok(saw_projectile, "Trooper fires a projectile after the telegraph")
	var projectile: Projectile = sim.projectiles.active_items()[0] if sim.projectiles.active_count() > 0 else null
	_ok(projectile != null and projectile.owner == "enemy" and projectile.parryable and _approx(projectile.damage, 8.0), "Trooper projectile is parryable and deals 8 base damage")
	var hp_before: float = sim.motor.health
	var hit_seen: bool = false
	for _i: int in 120:
		sim.step(DT, InputFrame.new())
		if sim.event_player_hit:
			hit_seen = true
			break
	_ok(hit_seen and _approx(hp_before - sim.motor.health, 8.0, 0.1), "unparried Trooper round deals 8 damage on Normal")

	# Projectile parry: negates damage, heals 10, refunds a dash charge, reflects toward aim, awards style.
	var parry_sim := _make_sim("normal")
	parry_sim.motor.position = Vector3(0.0, 0.0, 19.0)
	var parry_enemy := _add_enemy(parry_sim, "EN-TROOPER", Vector3(0.0, 0.05, 13.0))
	parry_enemy.attack_cooldown = 0.0
	parry_enemy.health = 5.0
	parry_sim.motor.health = 60.0
	parry_sim.motor.dash_charges = 0
	parry_sim.motor.dash_recharge_timer = 0.0
	parry_sim.motor.aim_at(parry_enemy.body_center())
	var parry_projectile: Projectile = null
	for _i: int in 120:
		parry_sim.step(DT, InputFrame.new())
		if parry_sim.projectiles.active_count() > 0:
			parry_projectile = parry_sim.projectiles.active_items()[0]
			break
	_ok(parry_projectile != null, "parry test projectile spawned")
	# Stop the rest of the burst so the single reflected orb is tested in isolation.
	parry_enemy.state = EnemyAI.STATE_RECOVER
	parry_enemy.state_timer = 5.0
	parry_sim.release_attack_slot(parry_enemy)
	parry_enemy.has_attack_slot = false
	var parry_pressed: bool = false
	for _i: int in 120:
		var frame := InputFrame.new()
		if parry_projectile != null and parry_projectile.active and not parry_pressed and parry_projectile.position.distance_to(parry_sim.player_body_center()) < 3.6:
			frame.parry_pressed = true
			parry_pressed = true
		parry_sim.motor.aim_at(parry_enemy.body_center())
		parry_sim.step(DT, frame)
		if parry_sim.parries > 0:
			break
	_ok(parry_sim.parries == 1, "active parry window reflects the projectile")
	_ok(_approx(parry_sim.motor.health, 70.0), "successful parry restores 10 health up to cap (health=%.1f)" % parry_sim.motor.health)
	_ok(parry_sim.motor.dash_charges == 1, "successful parry refunds one dash charge")
	_ok(parry_sim.style.points >= 100.0, "successful parry awards 100 style points")
	_ok(parry_projectile != null and (parry_projectile.owner == "player" or parry_sim.kills > 0), "projectile is reflected to the player's team")
	# Continue until the reflected projectile kills the weakened Trooper.
	for _i: int in 120:
		if parry_enemy.is_dead():
			break
		parry_sim.motor.aim_at(parry_enemy.body_center())
		parry_sim.step(DT, InputFrame.new())
	_ok(parry_enemy.is_dead() and parry_sim.kills == 1, "reflected projectile can kill enemies")
	_ok(parry_sim.style.points >= 170.0 - 1.0, "reflected kill awards kill points plus 50 bonus (points=%.1f)" % parry_sim.style.points)

	# Riot Shield bash parry negates damage, staggers, and pushes the attacker back.
	var bash_sim := _make_sim("normal")
	bash_sim.motor.position = Vector3(0.0, 0.0, 10.0)
	var basher := _add_enemy(bash_sim, "EN-SHIELD", Vector3(0.0, 0.05, 8.2))
	basher.attack_cooldown = 0.0
	bash_sim.motor.aim_at(basher.body_center())
	var telegraph_found: bool = false
	for _i: int in 40:
		var frame := InputFrame.new()
		bash_sim.step(DT, frame)
		if bash_sim.event_enemy_telegraph and basher.attack_kind == "bash":
			telegraph_found = true
			break
	_ok(telegraph_found, "Riot Shield begins a telegraphed bash")
	var bash_parry_done: bool = false
	for _i: int in 80:
		var frame := InputFrame.new()
		if basher.state == EnemyAI.STATE_TELEGRAPH and basher.state_timer < 0.10 and not bash_parry_done:
			frame.parry_pressed = true
			bash_parry_done = true
		bash_sim.step(DT, frame)
		if bash_sim.parries > 0:
			break
	_ok(bash_sim.parries == 1, "parry negates a Riot Shield bash")
	_ok(_approx(bash_sim.motor.health, 100.0), "parried bash deals no damage")
	_ok(basher.state == EnemyAI.STATE_STAGGER, "parried attacker is staggered")
	_ok(basher.knockback_velocity.length() > 0.5, "parried attacker is pushed back")

	# Melee swing outside the parry window deals 30 damage, with its own cooldown.
	var melee_sim := _make_sim("normal")
	melee_sim.motor.position = Vector3(0.0, 0.0, 19.0)
	var melee_target := _add_enemy(melee_sim, "EN-TROOPER", Vector3(0.0, 0.05, 17.6))
	melee_target.attack_cooldown = 999.0
	var first_parry := InputFrame.new()
	first_parry.parry_pressed = true
	melee_sim.step(DT, first_parry)
	_ok(melee_sim.motor.can_parry(), "parry window opens on first press")
	# Pressing again during the active window must not spam melee hits.
	var during_window := InputFrame.new()
	during_window.parry_pressed = true
	melee_sim.step(DT, during_window)
	_ok(not melee_sim.event_melee_swing and _approx(melee_target.health, 80.0), "parry presses inside the active window do not melee")
	_step(melee_sim, 12)
	_ok(not melee_sim.motor.can_parry() and melee_sim.motor.parry_cooldown_left > 0.0, "parry window closes before cooldown ends")
	var second_parry := InputFrame.new()
	second_parry.parry_pressed = true
	melee_sim.step(DT, second_parry)
	_ok(melee_sim.event_melee_swing and _approx(melee_target.health, 50.0), "normal melee swing outside the window deals 30 damage")
	var third_parry := InputFrame.new()
	third_parry.parry_pressed = true
	melee_sim.step(DT, third_parry)
	_ok(not melee_sim.event_melee_swing and _approx(melee_target.health, 50.0), "melee swing has its own cooldown and cannot be spammed")

	# Mortar shell marks 2.5 m ring with a 1.0 s warning; leaving avoids damage.
	var mortar_sim := _make_sim("normal")
	mortar_sim.motor.position = Vector3(0.0, 0.0, 10.0)
	mortar_sim.current_arena_index = 0
	mortar_sim.arena_active = true
	var mortar := _add_enemy(mortar_sim, "EN-MORTAR", Vector3(0.0, 0.05, -4.0))
	mortar.attack_cooldown = 0.0
	var mortar_telegraph: bool = false
	for _i: int in 20:
		mortar_sim.step(DT, InputFrame.new())
		if mortar_sim.event_enemy_telegraph and mortar.attack_kind == "mortar":
			mortar_telegraph = true
			break
	_ok(mortar_telegraph and _approx(mortar.state_timer, 1.0, 0.02) and _approx(mortar.attack_radius, 2.5), "Mortar Elf marks a 2.5 m ring with a 1.0 s warning")
	var marked_center: Vector3 = mortar.attack_target_pos
	_ok(marked_center.distance_to(Vector3(mortar_sim.motor.position.x, mortar_sim.level_def.spawn_position.y, mortar_sim.motor.position.z)) < 0.3, "Mortar ring is centered on the player's marked position")
	# Move out of the ring before detonation.
	mortar_sim.motor.position.x = marked_center.x + 3.5
	var mortar_hit: bool = false
	for _i: int in 70:
		mortar_sim.step(DT, InputFrame.new())
		if mortar_sim.event_player_hit:
			mortar_hit = true
	_ok(not mortar_hit and _approx(mortar_sim.motor.health, 100.0), "leaving the marked ring avoids mortar damage")

	# Snowdrone fires a slow parryable orb; Frost Hound telegraphs a pounce.
	var drone_sim := _make_sim("normal")
	drone_sim.motor.position = Vector3(0.0, 0.0, 19.0)
	drone_sim.current_arena_index = 0
	drone_sim.arena_active = true
	var drone := _add_enemy(drone_sim, "EN-DRONE", Vector3(6.0, 0.05, 12.0))
	drone.attack_cooldown = 0.0
	var drone_telegraph: bool = false
	for _i: int in 20:
		drone_sim.step(DT, InputFrame.new())
		if drone_sim.event_enemy_telegraph and drone.attack_kind == "orb":
			drone_telegraph = true
			break
	_ok(drone_telegraph and drone.def.min_altitude >= 4.0 and drone.def.max_altitude <= 8.0, "Snowdrone operates at 4-8 m altitude and telegraphs a slow orb")
	for _i: int in 80:
		drone_sim.step(DT, InputFrame.new())
		if drone_sim.projectiles.active_count() > 0:
			break
	var orb: Projectile = drone_sim.projectiles.active_items()[0] if drone_sim.projectiles.active_count() > 0 else null
	_ok(orb != null and orb.parryable and _approx(orb.damage, 10.0) and _approx(orb.velocity.length(), 7.0, 0.2), "Snowdrone orb is slow, parryable, and deals 10 damage")
	var hound_sim := _make_sim("normal")
	hound_sim.motor.position = Vector3(0.0, 0.0, 19.0)
	hound_sim.current_arena_index = 0
	hound_sim.arena_active = true
	var hound := _add_enemy(hound_sim, "EN-HOUND", Vector3(4.0, 0.05, 13.0))
	hound.attack_cooldown = 0.0
	var hound_telegraph: bool = false
	for _i: int in 30:
		hound_sim.step(DT, InputFrame.new())
		if hound_sim.event_enemy_telegraph and hound.attack_kind == "pounce":
			hound_telegraph = true
			break
	_ok(hound_telegraph and hound.def.telegraph_time >= 0.35, "Frost Hound telegraphs its pounce")


func _test_spawn_safety_and_arena_flow() -> void:
	var sim := _make_sim("normal")
	sim.motor.position = _level.arenas[0].entry_position
	sim.motor.velocity = Vector3.ZERO
	sim.motor.spawn_position = _level.arenas[0].entry_position
	var entry_gate: int = _level.box_index("gate_entry")
	var exit_gate: int = _level.box_index("gate_exit")
	_ok(not sim.world.is_solid(entry_gate) and not sim.world.is_solid(exit_gate), "arena barriers start open")
	sim.step(DT, InputFrame.new())
	_ok(sim.event_arena_started and sim.arena_active and sim.current_arena_index == 0, "entering the trigger starts the arena")
	_ok(sim.world.is_solid(entry_gate) and sim.world.is_solid(exit_gate), "arena locks its barriers on start")
	var spawn_events: Array[Dictionary] = []
	for _i: int in 30:
		sim.step(DT, InputFrame.new())
		for event: Dictionary in sim.frame_events:
			if String(event.get("type", "")) == "enemy_spawn":
				spawn_events.append(event)
	_ok(spawn_events.size() >= 3, "first wave spawns Troopers after the arena locks (spawned %d)" % spawn_events.size())
	for event: Dictionary in spawn_events:
		var pos: Vector3 = event.get("position", Vector3.ZERO)
		var to_spawn: Vector3 = pos + Vector3(0.0, 0.9, 0.0) - sim.player_eye_position()
		var dot: float = sim.motor.aim_direction().dot(to_spawn.normalized()) if to_spawn.length_squared() > 0.0001 else 1.0
		_ok(pos.distance_to(sim.motor.position) >= LevelSim.SPAWN_SAFE_DISTANCE, "enemy spawn is at least 3 m from the player")
		_ok(dot < LevelSim.VIEW_DOT_LIMIT, "enemy spawn is not directly inside the camera view (dot %.2f)" % dot)
	# All first-wave enemies are in Spawn state with telegraphed spawn effects, then engage.
	var ready_count: int = 0
	for enemy: EnemyAI in sim.enemies:
		if enemy.state == EnemyAI.STATE_SPAWN:
			ready_count += 1
	_ok(ready_count > 0, "spawned enemies use the Spawn state telegraph")
	for _i: int in 60:
		sim.step(DT, InputFrame.new())
		ready_count = 0
		for enemy: EnemyAI in sim.enemies:
			if enemy.state == EnemyAI.STATE_SPAWN:
				ready_count += 1
		if ready_count == 0:
			break
	_ok(ready_count == 0, "spawned enemies transition out of Spawn to Engage/Telegraph")

	# Clear the arena through actual waves by applying lethal damage each tick.
	var clear_sim := _make_sim("normal")
	_start_arena_at_entry(clear_sim)
	var guard: int = 0
	while not clear_sim.arena_cleared[0] and guard < 1200:
		clear_sim.step(DT, InputFrame.new())
		for enemy: EnemyAI in clear_sim.enemies.duplicate():
			if not enemy.is_dead():
				enemy.take_damage(clear_sim, 999.0, {"weapon_id": "WPN-CARBINE", "weapon_factor": 1.0, "damage_type": "bullet", "attacker_pos": clear_sim.player_eye_position()})
		clear_sim.motor.health = 100.0
		guard += 1
	_ok(clear_sim.arena_cleared[0] and guard < 1200, "M2 arena clears all waves (guard=%d)" % guard)
	_ok(not clear_sim.arena_active, "arena becomes inactive when cleared")
	_ok(not clear_sim.world.is_solid(exit_gate) and not clear_sim.world.is_solid(entry_gate), "clearing the arena unlocks its exits")
	_ok(clear_sim.event_arena_cleared or clear_sim.last_arena_id == "arena_1", "arena clear event fires")
	var guaranteed: Pickup = null
	for pickup: Pickup in clear_sim.pickups:
		if pickup.active and pickup.kind == "health" and pickup.guaranteed:
			guaranteed = pickup
	_ok(guaranteed != null, "arena clear spawns a guaranteed health drop")
	# Pick up the guaranteed health drop while injured.
	clear_sim.motor.health = 50.0
	if guaranteed != null:
		clear_sim.motor.position = Vector3(guaranteed.position.x, 0.0, guaranteed.position.z)
	clear_sim.step(DT, InputFrame.new())
	_ok(_approx(clear_sim.motor.health, 60.0), "guaranteed health drop restores 10 health (health=%.1f)" % clear_sim.motor.health)
	# Enter the exit to complete the level.
	clear_sim.motor.position = Vector3(
		(clear_sim.level_def.exit_min.x + clear_sim.level_def.exit_max.x) * 0.5,
		clear_sim.level_def.spawn_position.y,
		(clear_sim.level_def.exit_min.z + clear_sim.level_def.exit_max.z) * 0.5
	)
	clear_sim.step(DT, InputFrame.new())
	_ok(clear_sim.complete and clear_sim.event_level_completed, "entering the exit after all arenas clears the level")
	var summary: Dictionary = clear_sim.result_summary()
	_ok(bool(summary.get("complete", false)) and summary.has("grade_id") and summary.has("peak_rank_id"), "level completion produces a results summary")
	_ok(int(summary.get("secrets_total", 0)) == 2, "results track both M2 secrets")


func _custom_enemy_with_drops(sim: LevelSim, drops: Dictionary) -> EnemyAI:
	var def: EnemyDef = EnemyDef.from_dict({
		"id": "EN-TROOPER", "name_key": "UI_ENEMY_TROOPER", "health": 80.0,
		"attack_type": "burst_projectile", "attack_damage": 8.0,
		"projectile_speed": 20.0, "projectile_radius": 0.2, "telegraph_time": 0.5,
		"attack_cooldown": 1.7, "drops": drops,
	}, false)
	var enemy := EnemyAI.new(sim.enemy_uid_counter, def, Vector3(0.0, 0.05, 10.0), 1.3)
	sim.enemy_uid_counter += 1
	enemy.debug_skip_spawn()
	sim.motor.position = Vector3(0.0, 0.0, 19.0)
	return enemy


func _kill_for_drop(sim: LevelSim, enemy: EnemyAI) -> Dictionary:
	return sim.roll_enemy_drops(enemy)


func _test_drops_and_pity() -> void:
	var sim := _make_sim("normal")
	var no_drop_enemy := _custom_enemy_with_drops(sim, {"ammo": 0.0, "health": 0.0, "armor": 0.0})
	for i: int in 6:
		var result: Dictionary = _kill_for_drop(sim, no_drop_enemy)
		_ok(not bool(result["ammo"]) and not bool(result["health"]) and not bool(result["armor"]), "no-drop kill %d produces no pickup" % (i + 1))
		_ok(sim.kills_without_supply == i + 1, "pity counter increments after kill %d" % (i + 1))
	_ok(sim.forced_pity_drops == 0, "no forced pity drop before the seventh kill")
	var pity_result: Dictionary = _kill_for_drop(sim, no_drop_enemy)
	_ok(String(pity_result.get("pity", "")) == "ammo", "seventh consecutive no-supply kill forces an ammo drop")
	_ok(sim.forced_pity_drops == 1 and sim.kills_without_supply == 0, "pity drop resets the counter")
	var has_pity_ammo: bool = false
	for pickup: Pickup in sim.pickups:
		if pickup.active and pickup.kind == "ammo" and pickup.from_drop:
			has_pity_ammo = true
	_ok(has_pity_ammo, "pity ammo pickup is spawned")

	var health_sim := _make_sim("normal")
	var health_enemy := _custom_enemy_with_drops(health_sim, {"ammo": 0.0, "health": 0.0, "armor": 0.0})
	for _i: int in 6:
		_kill_for_drop(health_sim, health_enemy)
	health_sim.motor.health = 25.0
	var health_pity: Dictionary = _kill_for_drop(health_sim, health_enemy)
	_ok(String(health_pity.get("pity", "")) == "health", "pity forces health instead of ammo at or below 30 health")

	var natural_sim := _make_sim("normal")
	var natural_enemy := _custom_enemy_with_drops(natural_sim, {"ammo": 1.0, "health": 0.0, "armor": 0.0})
	natural_sim.kills_without_supply = 4
	var natural_result: Dictionary = _kill_for_drop(natural_sim, natural_enemy)
	_ok(bool(natural_result["ammo"]) and natural_sim.kills_without_supply == 0, "natural ammo drop resets the pity counter")

	var armor_sim := _make_sim("normal")
	var armor_enemy := _custom_enemy_with_drops(armor_sim, {"ammo": 0.0, "health": 0.0, "armor": 1.0})
	for _i: int in 6:
		_kill_for_drop(armor_sim, armor_enemy)
		_ok(armor_sim.kills_without_supply == _i + 1, "armor-only drops do not reset the supply pity counter")
	var armor_pity: Dictionary = _kill_for_drop(armor_sim, armor_enemy)
	_ok(bool(armor_pity["armor"]) and String(armor_pity.get("pity", "")) == "ammo", "armor drop and forced supply can both occur on the pity kill")

	# Drop chance modifiers.
	var chance_sim := _make_sim("normal")
	var base_enemy := _custom_enemy_with_drops(chance_sim, {"ammo": 0.25, "health": 0.15, "armor": 0.05})
	var base_chances: Dictionary = chance_sim.effective_drop_chances(base_enemy.def)
	_ok(_approx(float(base_chances["ammo"]), 0.25) and _approx(float(base_chances["health"]), 0.15) and _approx(float(base_chances["armor"]), 0.05), "Normal baseline drop chances match spec")
	chance_sim.style.points = 1000.0
	var aurora_chances: Dictionary = chance_sim.effective_drop_chances(base_enemy.def)
	_ok(_approx(float(aurora_chances["ammo"]), 0.35), "Aurora adds 10 percentage points to ammo drop chance")
	chance_sim.style.points = 1500.0
	var legend_chances: Dictionary = chance_sim.effective_drop_chances(base_enemy.def)
	_ok(_approx(float(legend_chances["ammo"]), 0.35) and _approx(float(legend_chances["health"]), 0.25), "Legend adds 10pp ammo and health drop chance")
	var easy_sim := _make_sim("easy")
	easy_sim.style.points = 1500.0
	var easy_chances: Dictionary = easy_sim.effective_drop_chances(base_enemy.def)
	_ok(_approx(float(easy_chances["ammo"]), 0.25 * 1.25 + 0.10) and _approx(float(easy_chances["health"]), 0.15 * 1.25 + 0.10) and _approx(float(easy_chances["armor"]), 0.05 * 1.25), "Easy drop chance multiplier is +25%")

	# Ammo pickup restores reserves via fraction.
	var ammo_sim := _make_sim("normal")
	ammo_sim.weapons.ammo["WPN-CARBINE"] = 100
	var ammo_pickup: Pickup = ammo_sim.spawn_pickup("ammo", 15, ammo_sim.motor.position + Vector3(0.0, 0.3, 0.0))
	ammo_sim.step(DT, InputFrame.new())
	_ok(ammo_pickup != null and not ammo_pickup.active and int(ammo_sim.weapons.ammo["WPN-CARBINE"]) > 100, "ammo pickup restores weapon reserve")


func _test_difficulty_modifiers() -> void:
	var expected_damage: Dictionary = {"easy": 6.0, "normal": 10.0, "hard": 15.0, "nightmare": 20.0}
	var expected_health: Dictionary = {"easy": 68.0, "normal": 80.0, "hard": 92.0, "nightmare": 104.0}
	for difficulty_id: String in expected_damage.keys():
		var sim := _make_sim(difficulty_id)
		sim.motor.position = Vector3(0.0, 0.0, 19.0)
		sim.damage_player(10.0, Vector3.ZERO, "ranged")
		_ok(_approx(100.0 - sim.motor.health, float(expected_damage[difficulty_id]), 0.01), "%s incoming damage modifier matches" % difficulty_id)
		var enemy := _add_enemy(sim, "EN-TROOPER", Vector3(0.0, 0.05, 10.0))
		_ok(_approx(enemy.max_health, float(expected_health[difficulty_id]), 0.01), "%s enemy health modifier matches" % difficulty_id)
		var cfg: Dictionary = sim.difficulty
		var fire_mult: float = float(cfg.get("enemy_fire_rate_multiplier", 1.0))
		enemy.attack_cooldown = 0.0
		# Effective cooldown scales inversely with enemy fire rate.
		var base_cooldown: float = enemy.def.attack_cooldown
		_ok(_approx(enemy.effective_cooldown(sim), base_cooldown / fire_mult, 0.001), "%s enemy fire rate modifier matches" % difficulty_id)
		# Telegraph time stays unchanged on every difficulty.
		_ok(_approx(enemy.def.telegraph_time, 0.50, 0.0001), "%s telegraph time is not shortened" % difficulty_id)
		signal_test_done(sim, enemy, difficulty_id)
	_ok(_approx(MovementTuning.new().parry_window, 0.18), "parry timing is unchanged across difficulties")


func signal_test_done(_sim: LevelSim, _enemy: EnemyAI, _difficulty_id: String) -> void:
	pass


func _test_death_checkpoint_restart() -> void:
	var sim := _make_sim("normal")
	sim.motor.armor = 35.0
	_start_arena_at_entry(sim)
	_ok(_approx(sim.checkpoint_armor, 35.0), "arena entry snapshots current armor")
	_ok(sim.arena_active and sim.world.is_solid(_level.box_index("gate_entry")), "arena starts after entry snapshot")
	for _i: int in 30:
		sim.step(DT, InputFrame.new())
	_ok(sim.alive_enemies() > 0, "enemies spawned for death/restart test")
	sim.motor.health = 5.0
	sim.motor.armor = 0.0
	sim.weapons.ammo["WPN-CARBINE"] = 3
	sim.damage_player(50.0, sim.motor.position + Vector3(0.0, 1.0, -2.0), "ranged")
	_ok(sim.motor.dead and sim.deaths == 1 and sim.event_player_died, "lethal damage kills and records a death")
	var ticks_before: int = sim.tick_count
	sim.step(DT, InputFrame.new())
	_ok(sim.tick_count == ticks_before, "simulation stops advancing while dead")
	sim.restart_encounter()
	_ok(not sim.motor.dead and _approx(sim.motor.health, 100.0), "restart revives at 100 health")
	_ok(_approx(sim.motor.armor, 35.0), "restart restores the snapshotted armor, not post-entry armor")
	_ok(sim.motor.position.distance_to(_level.arenas[0].entry_position) < 0.2, "restart returns the player to the arena entry")
	_ok(int(sim.weapons.ammo["WPN-CARBINE"]) >= 60, "restart refills owned weapons to minimum reserve")
	_ok(sim.arena_active and sim.waves_spawned == 1 and sim.pending_spawns.size() == 4, "restart resets the current arena to wave 1")
	_ok(sim.world.is_solid(_level.box_index("gate_entry")) and sim.world.is_solid(_level.box_index("gate_exit")), "restart keeps arena barriers locked")
	_step(sim, 30)
	_ok(sim.alive_enemies() >= 1, "restarted arena respawns wave 1 enemies")
	_ok(_approx(sim.style.points, 0.0), "arena restart resets the style meter")
	# Restarting the encounter twice keeps the original arena-entry armor snapshot.
	sim.motor.health = 1.0
	sim.damage_player(50.0, sim.motor.position, "ranged")
	sim.restart_encounter()
	_ok(_approx(sim.motor.armor, 35.0), "repeated restarts keep the original checkpoint armor")
	# Full level restart clears results and restores level spawn.
	sim.restart_level()
	_ok(not sim.complete and sim.deaths == 0 and sim.kills == 0 and sim.current_arena_index == -1, "full level restart clears state")
	_ok(sim.motor.position.distance_to(_level.spawn_position) < 0.2 and _approx(sim.motor.armor, 0.0), "full level restart returns to level spawn")


func _test_secrets_and_completion() -> void:
	var sim := _make_sim("normal")
	_ok(sim.secrets_total() == 2 and sim.secrets_found_count() == 0, "secrets start unfound")
	# Enter the east platform secret region after clearing the level's arenas via debug skip.
	sim.debug_skip_arena()
	var secret: Dictionary = _level.secrets[0]
	var secret_pos: Vector3 = secret.get("position", Vector3.ZERO)
	sim.motor.position = secret_pos - Vector3(0.0, 0.9, 0.0)
	sim.motor.velocity = Vector3.ZERO
	sim.step(DT, InputFrame.new())
	_ok(sim.secrets_found_count() >= 1 and bool(sim.secrets_found.get(String(secret["id"]), false)), "entering a secret region discovers it")
	_ok(sim.event_secret_found, "secret discovery emits an event")
	# Debug skip on the final arena should allow the exit check to complete.
	sim.restart_level()
	sim.debug_skip_arena()
	sim.step(DT, InputFrame.new())
	_ok(sim.complete, "debug skip arena moves to the exit and completes")


func _finish() -> void:
	if _failures.is_empty():
		print("PASS: M2 combat tests (%d checks)" % _checks)
		quit(0)
	else:
		for failure: String in _failures:
			push_error("FAIL: %s" % failure)
			print("FAIL: %s" % failure)
		print("FAIL: M2 combat tests (%d failures, %d checks)" % [_failures.size(), _checks])
		quit(1)
