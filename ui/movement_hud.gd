class_name MovementHud
extends Control
## Read-only HUD for the M1 movement course. Consumes sim state; never mutates it.

const HIT_FEEDBACK_TIME: float = 1.6
const PARRY_FLASH_TIME: float = 0.28

var _tuning: MovementTuning
var _hint: Label
var _device: Label
var _status: Label
var _banner: Label
var _banner_hint: Label
var _gate_label: Label
var _capture_label: Label
var _hit_label: Label
var _hit_timer: float = 0.0
var _parry_flash: float = 0.0
var _device_keys: Dictionary = {
	InputService.DEVICE_KBM: "UI_DEVICE_KBM",
	InputService.DEVICE_GAMEPAD: "UI_DEVICE_GAMEPAD",
	InputService.DEVICE_TOUCH: "UI_DEVICE_TOUCH",
}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func setup(tuning: MovementTuning) -> void:
	_tuning = tuning


func reset_feedback() -> void:
	_hit_timer = 0.0
	_parry_flash = 0.0
	_hit_label.visible = false
	queue_redraw()


func on_step_events(sim: MovementCourseSim) -> void:
	if sim.event_parry_success:
		_parry_flash = PARRY_FLASH_TIME
	if sim.event_player_hit:
		_hit_timer = HIT_FEEDBACK_TIME


func update_state(
	sim: MovementCourseSim,
	input_service: InputService,
	mouse_captured: bool,
	touch_active: bool,
	delta: float
) -> void:
	if _tuning == null:
		return
	_hit_timer = maxf(0.0, _hit_timer - delta)
	_parry_flash = maxf(0.0, _parry_flash - delta)

	var max_charges: int = _tuning.dash_max_charges
	var charges: int = clampi(sim.motor.dash_charges, 0, max_charges)
	var pips: String = "●".repeat(charges) + "○".repeat(max_charges - charges)
	_hint.text = tr("UI_HUD_HINT")

	var parry_state: String
	if sim.motor.can_parry():
		parry_state = tr("UI_HUD_ACTIVE")
	elif sim.motor.parry_cooldown_left > 0.0:
		parry_state = "%s %.1f" % [tr("UI_HUD_COOLDOWN"), sim.motor.parry_cooldown_left]
	else:
		parry_state = tr("UI_HUD_READY")
	_status.text = "%s  %s      %s  %s      %s  %s" % [
		tr("UI_HUD_DASH"), pips,
		tr("UI_HUD_PARRY"), parry_state,
		tr("UI_DEVICE"), tr(String(_device_keys.get(input_service.last_device, "UI_DEVICE_KBM"))),
	]

	_device.text = tr(String(_device_keys.get(input_service.last_device, "UI_DEVICE_KBM")))
	_banner.visible = sim.complete
	_banner.text = tr("UI_COURSE_COMPLETE")
	_banner_hint.visible = sim.complete
	_banner_hint.text = tr("UI_COURSE_COMPLETE_HINT")
	_gate_label.visible = sim.gate_open and not sim.complete
	_gate_label.text = tr("UI_COURSE_GATE_OPEN")
	_capture_label.visible = not mouse_captured and not touch_active
	_capture_label.text = tr("UI_HUD_MOUSE_CAPTURE")
	_hit_label.visible = _hit_timer > 0.0
	_hit_label.text = tr("UI_HUD_HIT")
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var color := Color(0.95, 0.97, 1.0, 0.88)
	var gap: float = 5.0
	var arm: float = 10.0
	if _parry_flash > 0.0:
		color = Color(0.35, 1.0, 0.55, 1.0)
	elif _hit_timer > 0.0:
		color = Color(1.0, 0.32, 0.26, 1.0)
	elif _tuning != null:
		color = Color(0.35, 0.92, 1.0, 0.95)
	draw_line(center + Vector2(-gap - arm, 0.0), center + Vector2(-gap, 0.0), color, 2.0)
	draw_line(center + Vector2(gap, 0.0), center + Vector2(gap + arm, 0.0), color, 2.0)
	draw_line(center + Vector2(0.0, -gap - arm), center + Vector2(0.0, -gap), color, 2.0)
	draw_line(center + Vector2(0.0, gap), center + Vector2(0.0, gap + arm), color, 2.0)
	draw_circle(center, 1.8, color)
	if _parry_flash > 0.0:
		draw_arc(center, 26.0, 0.0, TAU, 32, Color(0.35, 1.0, 0.55, 0.7), 3.0)


func _build() -> void:
	_hint = _make_label(14, Color(0.86, 0.9, 0.94, 0.9))
	_hint.anchor_left = 0.0
	_hint.anchor_top = 0.0
	_hint.anchor_right = 0.72
	_hint.anchor_bottom = 0.0
	_hint.offset_left = 16.0
	_hint.offset_top = 12.0
	_hint.offset_right = 0.0
	_hint.offset_bottom = 96.0
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_device = _make_label(14, Color(0.55, 0.85, 1.0, 0.9))
	_device.anchor_left = 1.0
	_device.anchor_top = 0.0
	_device.anchor_right = 1.0
	_device.anchor_bottom = 0.0
	_device.offset_left = -360.0
	_device.offset_top = 12.0
	_device.offset_right = -16.0
	_device.offset_bottom = 40.0
	_device.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_status = _make_label(18, Color(0.95, 0.97, 1.0, 0.95))
	_status.anchor_left = 0.0
	_status.anchor_top = 1.0
	_status.anchor_right = 1.0
	_status.anchor_bottom = 1.0
	_status.offset_left = 16.0
	_status.offset_top = -54.0
	_status.offset_right = -16.0
	_status.offset_bottom = -16.0
	_status.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM

	_banner = _make_label(44, Color(0.4, 1.0, 0.62, 1.0))
	_banner.anchor_left = 0.0
	_banner.anchor_top = 0.38
	_banner.anchor_right = 1.0
	_banner.anchor_bottom = 0.5
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.visible = false

	_banner_hint = _make_label(20, Color(0.95, 0.97, 1.0, 0.9))
	_banner_hint.anchor_left = 0.0
	_banner_hint.anchor_top = 0.5
	_banner_hint.anchor_right = 1.0
	_banner_hint.anchor_bottom = 0.58
	_banner_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_hint.visible = false

	_gate_label = _make_label(22, Color(0.45, 0.95, 1.0, 0.95))
	_gate_label.anchor_left = 0.0
	_gate_label.anchor_top = 0.12
	_gate_label.anchor_right = 1.0
	_gate_label.anchor_bottom = 0.18
	_gate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gate_label.visible = false

	_capture_label = _make_label(22, Color(1.0, 0.86, 0.45, 0.95))
	_capture_label.anchor_left = 0.0
	_capture_label.anchor_top = 0.26
	_capture_label.anchor_right = 1.0
	_capture_label.anchor_bottom = 0.32
	_capture_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_hit_label = _make_label(18, Color(1.0, 0.35, 0.3, 0.95))
	_hit_label.anchor_left = 0.0
	_hit_label.anchor_top = 0.62
	_hit_label.anchor_right = 1.0
	_hit_label.anchor_bottom = 0.68
	_hit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hit_label.visible = false


func _make_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label
