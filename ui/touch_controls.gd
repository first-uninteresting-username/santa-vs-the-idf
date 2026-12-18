class_name TouchControls
extends Control
## On-screen touch controls for phones: left virtual stick, right-side look drag,
## and movement/combat buttons. Feeds InputService; never mutates simulation state.

const JOY_RADIUS: float = 72.0
const JOY_KNOB_RADIUS: float = 28.0
const BUTTON_WIDTH: float = 92.0
const BUTTON_HEIGHT: float = 68.0
const EDGE_MARGIN: float = 24.0
const BOTTOM_MARGIN: float = 32.0
const BUTTON_GAP: float = 12.0

signal restart_requested
signal menu_requested

var input_service: InputService = null
var combat_enabled: bool = false
var mirrored: bool = false

var _move_touch_id: int = -1
var _move_origin: Vector2 = Vector2.ZERO
var _move_vector: Vector2 = Vector2.ZERO
var _look_touch_id: int = -1
var _look_last: Vector2 = Vector2.ZERO
var _button_touches: Dictionary = {}
var _default_joy_center: Vector2 = Vector2.ZERO
var _jump_rect: Rect2 = Rect2()
var _dash_rect: Rect2 = Rect2()
var _parry_rect: Rect2 = Rect2()
var _restart_rect: Rect2 = Rect2()
var _menu_rect: Rect2 = Rect2()
var _fire_rect: Rect2 = Rect2()
var _alt_rect: Rect2 = Rect2()
var _swap_rect: Rect2 = Rect2()
var _labels: Array[Label] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process_input(true)
	resized.connect(_layout)
	CreateLabels()


func setup(p_combat_enabled: bool = false) -> void:
	combat_enabled = p_combat_enabled
	_layout()


func reveal() -> void:
	if not visible:
		visible = true
	_layout()
	queue_redraw()


func CreateLabels() -> void:
	_labels.clear()
	for key: String in [
		"UI_TOUCH_JUMP", "UI_TOUCH_DASH", "UI_TOUCH_PARRY",
		"UI_TOUCH_MOVE", "UI_TOUCH_LOOK", "UI_TOUCH_RESTART", "UI_TOUCH_MENU",
		"UI_TOUCH_FIRE", "UI_TOUCH_ALT", "UI_TOUCH_SWAP",
	]:
		var label := Label.new()
		label.text = tr(key)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 0.92))
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
		label.add_theme_constant_override("outline_size", 4)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		_labels.append(label)
	_layout()


func _layout() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var right: float = size.x
	var bottom: float = size.y
	_restart_rect = Rect2(right - EDGE_MARGIN - 108.0, 44.0, 108.0, 40.0)
	_menu_rect = Rect2(right - EDGE_MARGIN - 224.0, 44.0, 108.0, 40.0)
	if combat_enabled:
		var col0: float = (EDGE_MARGIN if mirrored else right - EDGE_MARGIN - BUTTON_WIDTH)
		var col_step: float = (BUTTON_WIDTH + BUTTON_GAP) * (1.0 if mirrored else -1.0)
		var col1: float = col0 + col_step
		var col2: float = col1 + col_step
		var row0: float = bottom - BOTTOM_MARGIN - BUTTON_HEIGHT
		var row1: float = row0 - BUTTON_HEIGHT - BUTTON_GAP
		_fire_rect = Rect2(col0, row0, BUTTON_WIDTH, BUTTON_HEIGHT)
		_jump_rect = Rect2(col0, row1, BUTTON_WIDTH, BUTTON_HEIGHT)
		_parry_rect = Rect2(col1, row0, BUTTON_WIDTH, BUTTON_HEIGHT)
		_dash_rect = Rect2(col1, row1, BUTTON_WIDTH, BUTTON_HEIGHT)
		_alt_rect = Rect2(col2, row0, BUTTON_WIDTH, BUTTON_HEIGHT)
		_swap_rect = Rect2(col2, row1, BUTTON_WIDTH, BUTTON_HEIGHT)
	else:
		_fire_rect = Rect2()
		_alt_rect = Rect2()
		_swap_rect = Rect2()
		_parry_rect = Rect2(right - EDGE_MARGIN - BUTTON_WIDTH, bottom - BOTTOM_MARGIN - BUTTON_HEIGHT, BUTTON_WIDTH, BUTTON_HEIGHT)
		_jump_rect = Rect2(right - EDGE_MARGIN - BUTTON_WIDTH, bottom - BOTTOM_MARGIN - BUTTON_HEIGHT * 2.0 - BUTTON_GAP, BUTTON_WIDTH, BUTTON_HEIGHT)
		_dash_rect = Rect2(right - EDGE_MARGIN - BUTTON_WIDTH * 2.0 - BUTTON_GAP, bottom - BOTTOM_MARGIN - BUTTON_HEIGHT, BUTTON_WIDTH, BUTTON_HEIGHT)
	_default_joy_center = Vector2(
		(right - JOY_RADIUS - 38.0) if (combat_enabled and mirrored) else (JOY_RADIUS + 38.0),
		bottom - JOY_RADIUS - 46.0
	)
	if _labels.size() >= 10:
		_place_label(_labels[0], _jump_rect)
		_place_label(_labels[1], _dash_rect)
		_place_label(_labels[2], _parry_rect)
		_place_label(_labels[3], Rect2(_default_joy_center.x - 60.0, _default_joy_center.y + JOY_RADIUS + 4.0, 120.0, 24.0))
		var look_label_x: float = 12.0 if (combat_enabled and mirrored) else right * 0.5 + 12.0
		_place_label(_labels[4], Rect2(look_label_x, size.y * 0.36, right * 0.5 - 24.0, 24.0))
		_place_label(_labels[5], _restart_rect)
		_place_label(_labels[6], _menu_rect)
		_place_label(_labels[7], _fire_rect)
		_place_label(_labels[8], _alt_rect)
		_place_label(_labels[9], _swap_rect)
		for index: int in range(7, 10):
			_labels[index].visible = combat_enabled
	queue_redraw()


func _place_label(label: Label, rect: Rect2) -> void:
	label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	label.offset_left = rect.position.x
	label.offset_top = rect.position.y
	label.offset_right = rect.end.x
	label.offset_bottom = rect.end.y


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_handle_press(touch.index, touch.position)
		else:
			_handle_release(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _move_touch_id:
			_update_move(drag.position)
			get_viewport().set_input_as_handled()
		elif drag.index == _look_touch_id:
			if input_service != null:
				input_service.add_touch_look(drag.position - _look_last)
			_look_last = drag.position
			get_viewport().set_input_as_handled()


func _handle_press(index: int, pos: Vector2) -> void:
	if input_service == null:
		return
	var handled: bool = false
	var pressed_action: StringName = &""
	if _restart_rect.has_point(pos):
		_button_touches[index] = &"restart"
		pressed_action = &"restart"
		handled = true
	elif _menu_rect.has_point(pos):
		_button_touches[index] = &"menu"
		pressed_action = &"menu"
		handled = true
	elif combat_enabled and _fire_rect.has_point(pos):
		_button_touches[index] = &"fire"
		input_service.press_touch_fire()
		handled = true
	elif combat_enabled and _alt_rect.has_point(pos):
		_button_touches[index] = &"alt"
		input_service.press_touch_alt_fire()
		handled = true
	elif combat_enabled and _swap_rect.has_point(pos):
		_button_touches[index] = &"swap"
		input_service.press_touch_weapon_cycle()
		handled = true
	elif _jump_rect.has_point(pos):
		_button_touches[index] = &"jump"
		input_service.press_touch_jump()
		handled = true
	elif _dash_rect.has_point(pos):
		_button_touches[index] = &"dash"
		input_service.press_touch_dash()
		handled = true
	elif _parry_rect.has_point(pos):
		_button_touches[index] = &"parry"
		input_service.press_touch_parry()
		handled = true
	elif _stick_zone(pos):
		_move_touch_id = index
		_move_origin = pos
		_update_move(pos)
		handled = true
	elif _look_zone(pos):
		_look_touch_id = index
		_look_last = pos
		handled = true
	if handled:
		input_service.set_device_touch()
		if pressed_action == &"restart":
			restart_requested.emit()
		elif pressed_action == &"menu":
			menu_requested.emit()
		get_viewport().set_input_as_handled()


func _stick_zone(pos: Vector2) -> bool:
	if pos.y <= size.y * 0.35:
		return false
	return pos.x >= size.x * 0.55 if (combat_enabled and mirrored) else pos.x < size.x * 0.45


func _look_zone(pos: Vector2) -> bool:
	return pos.x <= size.x * 0.55 if (combat_enabled and mirrored) else pos.x >= size.x * 0.45


func _handle_release(index: int) -> void:
	if _button_touches.has(index):
		var action: StringName = _button_touches[index]
		_button_touches.erase(index)
		if input_service != null and action == &"jump":
			input_service.set_touch_jump_held(false)
		elif input_service != null and action == &"fire":
			input_service.set_touch_fire_held(false)
		get_viewport().set_input_as_handled()
	elif index == _move_touch_id:
		_move_touch_id = -1
		_move_vector = Vector2.ZERO
		if input_service != null:
			input_service.set_touch_move(Vector2.ZERO)
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif index == _look_touch_id:
		_look_touch_id = -1
		get_viewport().set_input_as_handled()


func _update_move(pos: Vector2) -> void:
	var offset: Vector2 = pos - _move_origin
	if offset.length() > JOY_RADIUS:
		offset = offset.normalized() * JOY_RADIUS
	_move_vector = Vector2(offset.x / JOY_RADIUS, -offset.y / JOY_RADIUS).limit_length(1.0)
	if input_service != null:
		input_service.set_touch_move(_move_vector)
	queue_redraw()


func _draw() -> void:
	if not visible or size.x <= 0.0 or size.y <= 0.0:
		return
	var button_bg := Color(0.08, 0.1, 0.14, 0.55)
	var button_border := Color(0.78, 0.84, 0.9, 0.6)
	var rects: Array[Rect2] = [_jump_rect, _dash_rect, _parry_rect, _restart_rect, _menu_rect]
	if combat_enabled:
		rects.append_array([_fire_rect, _alt_rect, _swap_rect])
	for rect: Rect2 in rects:
		draw_rect(rect, button_bg, true)
		draw_rect(rect, button_border, false, 2.0)
	var center: Vector2 = _move_origin if _move_touch_id >= 0 else _default_joy_center
	draw_circle(center, JOY_RADIUS, Color(0.1, 0.13, 0.18, 0.4))
	draw_arc(center, JOY_RADIUS, 0.0, TAU, 40, Color(0.8, 0.85, 0.9, 0.55), 2.0)
	var knob: Vector2 = center + Vector2(_move_vector.x, -_move_vector.y) * JOY_RADIUS
	draw_circle(knob, JOY_KNOB_RADIUS, Color(0.85, 0.88, 0.92, 0.7))
	# Look-zone hint on the side opposite the virtual stick.
	var hint_center := Vector2(size.x * 0.78, size.y * 0.55)
	if combat_enabled and mirrored:
		hint_center.x = size.x * 0.22
	draw_arc(hint_center, 34.0, 0.0, TAU, 32, Color(0.8, 0.85, 0.9, 0.3), 2.0)
	draw_circle(hint_center, 5.0, Color(0.8, 0.85, 0.9, 0.35))
