class_name WeaponController
extends RefCounted
## Data-driven weapon inventory, ammo, switching, cooldowns, charge, and buffered fire intent.
## Produces attack request dictionaries for the combat simulation to resolve.

const SWITCH_TIME: float = 0.09
const INPUT_BUFFER_TIME: float = 0.12
const CARBINE_ID: String = "WPN-CARBINE"
const EMERGENCY_REGEN_INTERVAL: float = 1.0
const EMERGENCY_REGEN_CAP: int = 10

var registry: AssetRegistry
var weapon_ids: Array[String] = []
var current_index: int = 0
var ammo: Dictionary = {}
var primary_cooldowns: Dictionary = {}
var alt_cooldowns: Dictionary = {}
var switch_timer: float = 0.0
var primary_buffer: float = 0.0
var alt_buffer: float = 0.0
var rail_charging: bool = false
var rail_charge: float = 0.0
var regen_timer: float = 0.0

# Per-tick outputs (reset at start of step)
var pending_attack: Dictionary = {}
var event_switched: bool = false
var event_no_ammo: bool = false
var event_attack_denied: bool = false


func _init(p_registry: AssetRegistry, owned_ids: Array[String]) -> void:
	registry = p_registry
	weapon_ids.clear()
	for weapon_id: String in owned_ids:
		if registry.get_weapon(weapon_id) != null and not weapon_ids.has(weapon_id):
			weapon_ids.append(weapon_id)
	weapon_ids.sort_custom(_sort_by_slot)
	current_index = 0
	for weapon_id: String in weapon_ids:
		var def: WeaponDef = registry.get_weapon(weapon_id)
		ammo[weapon_id] = def.max_reserve
		primary_cooldowns[weapon_id] = 0.0
		alt_cooldowns[weapon_id] = 0.0
	if weapon_ids.is_empty():
		push_error("WeaponController initialized without owned weapons")


func _sort_by_slot(a: String, b: String) -> bool:
	var def_a: WeaponDef = registry.get_weapon(a)
	var def_b: WeaponDef = registry.get_weapon(b)
	if def_a == null or def_b == null:
		return a < b
	return def_a.slot < def_b.slot


func current_id() -> String:
	if weapon_ids.is_empty():
		return ""
	return weapon_ids[clampi(current_index, 0, weapon_ids.size() - 1)]


func current_def() -> WeaponDef:
	return registry.get_weapon(current_id())


func current_ammo() -> int:
	return int(ammo.get(current_id(), 0))


func has_weapon(weapon_id: String) -> bool:
	return weapon_ids.has(weapon_id)


func total_ammo() -> int:
	var total: int = 0
	for weapon_id: String in weapon_ids:
		total += int(ammo.get(weapon_id, 0))
	return total


func refill_all() -> void:
	for weapon_id: String in weapon_ids:
		var def: WeaponDef = registry.get_weapon(weapon_id)
		if def != null:
			ammo[weapon_id] = def.max_reserve
	regen_timer = 0.0


func top_up_minimum_reserves() -> void:
	for weapon_id: String in weapon_ids:
		var def: WeaponDef = registry.get_weapon(weapon_id)
		if def != null:
			ammo[weapon_id] = maxi(int(ammo.get(weapon_id, 0)), def.min_reserve)
	if total_ammo() > 0:
		regen_timer = 0.0


func add_ammo_fraction(fraction: float) -> void:
	for weapon_id: String in weapon_ids:
		var def: WeaponDef = registry.get_weapon(weapon_id)
		if def == null:
			continue
		var gain: int = maxi(1, int(ceil(float(def.max_reserve) * fraction)))
		ammo[weapon_id] = mini(def.max_reserve, int(ammo.get(weapon_id, 0)) + gain)
	if total_ammo() > 0:
		regen_timer = 0.0


func reset_for_respawn() -> void:
	switch_timer = 0.0
	primary_buffer = 0.0
	alt_buffer = 0.0
	rail_charging = false
	rail_charge = 0.0
	pending_attack = {}
	event_switched = false
	event_no_ammo = false
	event_attack_denied = false
	for weapon_id: String in weapon_ids:
		primary_cooldowns[weapon_id] = 0.0
		alt_cooldowns[weapon_id] = 0.0
	regen_timer = 0.0


func charge_progress() -> float:
	if rail_charging and not weapon_ids.is_empty():
		var def: WeaponDef = current_def()
		if def != null and String(def.primary.get("type", "")) == "charge_hitscan":
			var charge_time: float = float(def.primary.get("charge_time", 0.45))
			if charge_time > 0.0:
				return clampf(rail_charge / charge_time, 0.0, 1.0)
	return 0.0


func is_rail_charged() -> bool:
	var def: WeaponDef = current_def()
	if def == null or String(def.primary.get("type", "")) != "charge_hitscan":
		return false
	return rail_charging and rail_charge >= float(def.primary.get("charge_time", 0.45)) - 0.000001


func step(delta: float, input: InputFrame) -> void:
	pending_attack = {}
	event_switched = false
	event_no_ammo = false
	event_attack_denied = false
	if weapon_ids.is_empty():
		return
	switch_timer = maxf(0.0, switch_timer - delta)
	primary_buffer = maxf(0.0, primary_buffer - delta)
	alt_buffer = maxf(0.0, alt_buffer - delta)
	for weapon_id: String in weapon_ids:
		primary_cooldowns[weapon_id] = maxf(0.0, float(primary_cooldowns.get(weapon_id, 0.0)) - delta)
		alt_cooldowns[weapon_id] = maxf(0.0, float(alt_cooldowns.get(weapon_id, 0.0)) - delta)
	_update_emergency_regen(delta)

	# Weapon selection first; switching cancels any charge and buffered shots.
	var switch_target: int = _requested_switch_index(input)
	if switch_target >= 0 and switch_target != current_index:
		current_index = switch_target
		switch_timer = SWITCH_TIME
		rail_charging = false
		rail_charge = 0.0
		primary_buffer = 0.0
		alt_buffer = 0.0
		event_switched = true
		return

	var def: WeaponDef = current_def()
	if def == null:
		return
	var primary_type: String = String(def.primary.get("type", ""))
	var can_act: bool = switch_timer <= 0.0

	# Rail-style charge attack.
	if primary_type == "charge_hitscan" and can_act:
		var charge_time: float = float(def.primary.get("charge_time", 0.45))
		if input.fire_held or input.fire_pressed:
			if not rail_charging and input.fire_pressed:
				if float(primary_cooldowns.get(def.id, 0.0)) <= 0.0 and int(ammo.get(def.id, 0)) >= int(def.primary.get("ammo_cost", 1)):
					rail_charging = true
					rail_charge = 0.0
				else:
					event_attack_denied = true
			if rail_charging:
				rail_charge = minf(charge_time, rail_charge + delta)
		else:
			if rail_charging:
				var ready: bool = rail_charge >= charge_time - 0.000001
				rail_charging = false
				rail_charge = 0.0
				if ready:
					_try_fire(def, "primary", input)
				else:
					event_attack_denied = true
	elif primary_type == "charge_hitscan" and not can_act:
		if input.fire_pressed:
			event_attack_denied = true

	if input.alt_fire_pressed:
		alt_buffer = INPUT_BUFFER_TIME
	if input.fire_pressed:
		primary_buffer = INPUT_BUFFER_TIME

	# Primary attacks (auto weapons can fire while held without a fresh press).
	if not pending_attack.has("fired"):
		var primary_wants: bool = primary_buffer > 0.0
		if bool(def.primary.get("auto", false)) and input.fire_held:
			primary_wants = true
		if primary_wants and primary_type != "charge_hitscan":
			if _try_fire(def, "primary", input):
				primary_buffer = 0.0
	# Alternate attacks are edge-triggered and buffered.
	if not pending_attack.has("fired") and alt_buffer > 0.0:
		if _try_fire(def, "alternate", input):
			alt_buffer = 0.0


func _requested_switch_index(input: InputFrame) -> int:
	if input.weapon_slot >= 1 and input.weapon_slot <= 4:
		for index: int in weapon_ids.size():
			var def: WeaponDef = registry.get_weapon(weapon_ids[index])
			if def != null and def.slot == input.weapon_slot:
				return index
		if input.weapon_slot != 0:
			event_attack_denied = true
	if input.weapon_cycle != 0 and weapon_ids.size() > 1:
		var direction: int = 1 if input.weapon_cycle > 0 else -1
		return posmod(current_index + direction, weapon_ids.size())
	return -1


func _try_fire(def: WeaponDef, label: String, _input: InputFrame) -> bool:
	var attack: Dictionary = def.primary if label == "primary" else def.alternate
	var cooldown_map: Dictionary = primary_cooldowns if label == "primary" else alt_cooldowns
	var cooldown_left: float = float(cooldown_map.get(def.id, 0.0))
	if cooldown_left > 0.0 or switch_timer > 0.0:
		event_attack_denied = true
		return false
	var cost: int = int(attack.get("ammo_cost", 1))
	var available: int = int(ammo.get(def.id, 0))
	if available < cost:
		event_no_ammo = true
		return false
	ammo[def.id] = available - cost
	cooldown_map[def.id] = float(attack.get("fire_interval", 0.1))
	if label == "primary" and String(attack.get("type", "")) == "charge_hitscan":
		rail_charging = false
		rail_charge = 0.0
	pending_attack = {
		"fired": true,
		"weapon_id": def.id,
		"label": label,
		"attack": attack,
		"weapon_def": def,
	}
	if total_ammo() > 0:
		regen_timer = 0.0
	return true


func _update_emergency_regen(delta: float) -> void:
	if not weapon_ids.has(CARBINE_ID):
		return
	var other_ammo: int = 0
	for weapon_id: String in weapon_ids:
		if weapon_id != CARBINE_ID:
			other_ammo += int(ammo.get(weapon_id, 0))
	var carbine_ammo: int = int(ammo.get(CARBINE_ID, 0))
	if other_ammo > 0 or carbine_ammo >= EMERGENCY_REGEN_CAP:
		regen_timer = 0.0
		return
	regen_timer += delta
	if regen_timer >= EMERGENCY_REGEN_INTERVAL - 0.000001:
		regen_timer -= EMERGENCY_REGEN_INTERVAL
		if int(ammo.get(CARBINE_ID, 0)) < EMERGENCY_REGEN_CAP:
			ammo[CARBINE_ID] = int(ammo.get(CARBINE_ID, 0)) + 1
