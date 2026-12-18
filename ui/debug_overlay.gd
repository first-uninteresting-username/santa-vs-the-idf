class_name DebugOverlay
extends Label
## Development-only debug overlay (docs/GAME_SPEC.md REQ-TECH-010).
## The scene only reveals it when OS.is_debug_build() is true.

var _device_keys: Dictionary = {
	InputService.DEVICE_KBM: "UI_DEVICE_KBM",
	InputService.DEVICE_GAMEPAD: "UI_DEVICE_GAMEPAD",
	InputService.DEVICE_TOUCH: "UI_DEVICE_TOUCH",
}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(16.0, 100.0)
	size = Vector2(560.0, 420.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 13)
	add_theme_color_override("font_color", Color(0.5, 1.0, 0.62, 0.95))
	add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	add_theme_constant_override("outline_size", 4)
	visible = false


func format_state(
	sim: MovementCourseSim,
	input_service: InputService,
	fps: float,
	frame_ms: float,
	show_hitboxes: bool
) -> String:
	var motor: PlayerMotor = sim.motor
	var lines: PackedStringArray = []
	lines.append("[%s]  %s" % [tr("UI_DEBUG_TITLE"), tr("UI_DEBUG_HINT")])
	lines.append("fps %.1f   frame %.2f ms" % [fps, frame_ms])
	lines.append("sim tick %d   rate %.0f Hz   dt %.4f s" % [sim.tick_count, PlayerMotor.TICK_RATE, PlayerMotor.TICK_DELTA])
	lines.append("entities: boxes %d   orb %s   player 1" % [sim.world.boxes.size(), "active" if sim.orb_active else "idle"])
	lines.append("spawn %s   hitboxes %s" % [str(sim.def.spawn_position), "on" if show_hitboxes else "off"])
	lines.append("state: %s%s" % ["complete" if sim.complete else "running", "   gate open" if sim.gate_open else ""])
	lines.append("orb: fired %d   reflected %s   gate %s" % [sim.orb_fired_count, str(sim.orb_reflected), str(sim.gate_open)])
	lines.append("input: %s" % tr(String(_device_keys.get(input_service.last_device, "UI_DEVICE_KBM"))))
	lines.append("pos (%.2f, %.2f, %.2f)   vel (%.2f, %.2f, %.2f)" % [
		motor.position.x, motor.position.y, motor.position.z,
		motor.velocity.x, motor.velocity.y, motor.velocity.z,
	])
	lines.append("grounded %s   coyote %.3f   buffer %.3f   noclip %s   god %s" % [
		str(motor.grounded), motor.coyote_left, motor.jump_buffer_left,
		str(motor.noclip), str(motor.god_mode),
	])
	lines.append("dash: charges %d/%d   active %.3f   recharge %.3f   immunity %.3f   air used %d" % [
		motor.dash_charges, motor.tuning.dash_max_charges, motor.dash_time_left,
		motor.dash_recharge_timer, motor.invulnerability_left, motor.air_dashes_used,
	])
	lines.append("parry: window %.3f   cooldown %.3f   health %.0f" % [
		motor.parry_window_left, motor.parry_cooldown_left, motor.health,
	])
	return "\n".join(lines)


func format_combat_state(
	sim: LevelSim,
	input_service: InputService,
	fps: float,
	frame_ms: float,
	show_hitboxes: bool
) -> String:
	var motor: PlayerMotor = sim.motor
	var lines: PackedStringArray = []
	lines.append("[%s]  %s" % [tr("UI_DEBUG_TITLE"), tr("UI_DEBUG_COMBAT_HINT")])
	lines.append("fps %.1f   frame %.2f ms   tick %d @ %.0f Hz" % [fps, frame_ms, sim.tick_count, PlayerMotor.TICK_RATE])
	lines.append("state: %s   arena %s   wave %d/%d   pending %d" % [
		"complete" if sim.complete else ("dead" if motor.dead else "running"),
		sim.last_arena_id if sim.arena_active else "idle",
		sim.waves_spawned,
		sim.wave_total(),
		sim.pending_spawns.size(),
	])
	lines.append("entities: player 1  enemies %d  enemy cap %d  projectiles %d/%d  pickups %d  captures %d" % [
		sim.alive_enemies(), LevelSim.ABSOLUTE_ENEMY_CAP, sim.projectiles.active_count(), sim.projectiles.capacity,
		sim.active_pickups(), sim.projectiles.dropped_spawns,
	])
	lines.append("attack slots: ranged %d/%d  melee %d/%d" % [
		sim.attack_commitments_ranged, int(sim.difficulty.get("attack_budget_ranged", 2)),
		sim.attack_commitments_melee, int(sim.difficulty.get("attack_budget_melee", 2)),
	])
	lines.append("drops: spawned %d  pity %d  kills w/o supply %d   secrets %d/%d" % [
		sim.drops_spawned, sim.forced_pity_drops, sim.kills_without_supply, sim.secrets_found_count(), sim.secrets_total(),
	])
	lines.append("stats: kills %d  parries %d  deaths %d   style %s %.1f x%.2f  score %d" % [
		sim.kills, sim.parries, sim.deaths, sim.style.rank_id(), sim.style.points, sim.style.multiplier(), sim.style.score_display(),
	])
	lines.append("player: pos (%.2f, %.2f, %.2f)  vel (%.2f, %.2f, %.2f)" % [
		motor.position.x, motor.position.y, motor.position.z,
		motor.velocity.x, motor.velocity.y, motor.velocity.z,
	])
	lines.append("health %.1f  armor %.1f  grounded %s  noclip %s  god %s  hitboxes %s" % [
		motor.health, motor.armor, str(motor.grounded), str(motor.noclip), str(motor.god_mode), "on" if show_hitboxes else "off",
	])
	lines.append("dash %d/%d  recharge %.2f  parry window %.2f  cd %.2f  invuln %.2f" % [
		motor.dash_charges, sim.tuning.dash_max_charges, motor.dash_recharge_timer,
		motor.parry_window_left, motor.parry_cooldown_left, motor.invulnerability_left,
	])
	var current_def: WeaponDef = sim.weapons.current_def()
	lines.append("weapon %s  ammo %d/%d  charge %.2f  input %s" % [
		sim.weapons.current_id(),
		sim.weapons.current_ammo(),
		current_def.max_reserve if current_def != null else 0,
		sim.weapons.charge_progress(),
		tr(String(_device_keys.get(input_service.last_device, "UI_DEVICE_KBM"))),
	])
	lines.append("damage log:")
	var start: int = maxi(0, sim.damage_log.size() - 5)
	for i: int in range(start, sim.damage_log.size()):
		lines.append("  %s" % String(sim.damage_log[i].get("message", "")))
	return "\n".join(lines)
