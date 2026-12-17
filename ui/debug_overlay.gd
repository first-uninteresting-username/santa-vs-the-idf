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
