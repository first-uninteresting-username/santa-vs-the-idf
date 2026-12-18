class_name InputService
extends Node
## Translates keyboard + mouse, gamepad, and touch controls into a fixed-tick InputFrame.
## TouchControls writes its state through the touch_* methods.

signal device_changed(device: StringName)

const DEVICE_KBM: StringName = &"keyboard_mouse"
const DEVICE_GAMEPAD: StringName = &"gamepad"
const DEVICE_TOUCH: StringName = &"touch"

const MOUSE_LOOK_RADIANS_PER_PIXEL: float = 0.0022
const TOUCH_LOOK_RADIANS_PER_PIXEL: float = 0.0045
const GAMEPAD_LOOK_RADIANS_PER_SECOND: float = 2.8
const GAMEPAD_LOOK_DEADZONE: float = 0.18
const MAX_LOOK_PER_TICK: float = 0.35

var last_device: StringName = DEVICE_KBM
var mouse_sensitivity: float = 1.0
var touch_sensitivity: float = 1.0
var invert_y: bool = false

# TouchControls state
var touch_move: Vector2 = Vector2.ZERO
var touch_jump_pressed: bool = false
var touch_jump_held: bool = false
var touch_dash_pressed: bool = false
var touch_parry_pressed: bool = false
var touch_fire_pressed: bool = false
var touch_fire_held: bool = false
var touch_alt_fire_pressed: bool = false
var touch_weapon_cycle_pressed: bool = false
var touch_weapon_prev_pressed: bool = false

var _mouse_delta: Vector2 = Vector2.ZERO
var _touch_look_delta: Vector2 = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			_mouse_delta += (event as InputEventMouseMotion).relative
		_set_device(DEVICE_KBM)
	elif event is InputEventMouseButton:
		_set_device(DEVICE_KBM)
	elif event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			_set_device(DEVICE_KBM)
	elif event is InputEventJoypadButton:
		_set_device(DEVICE_GAMEPAD)
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > 0.25:
			_set_device(DEVICE_GAMEPAD)
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		_set_device(DEVICE_TOUCH)


func sample(delta: float) -> InputFrame:
	var frame := InputFrame.new()

	var poll_bound_actions: bool = last_device != DEVICE_TOUCH
	var keyboard_move := Vector2.ZERO
	if poll_bound_actions:
		keyboard_move = Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
		)
	var move: Vector2 = keyboard_move + touch_move
	if move.length() > 1.0:
		move = move.normalized()
	frame.move = move

	var sensitivity: float = clampf(mouse_sensitivity, 0.1, 5.0)
	var touch_look_sensitivity: float = clampf(touch_sensitivity, 0.1, 5.0)
	var look := Vector2.ZERO
	if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		look += Vector2(
			-_mouse_delta.x * MOUSE_LOOK_RADIANS_PER_PIXEL * sensitivity,
			-_mouse_delta.y * MOUSE_LOOK_RADIANS_PER_PIXEL * sensitivity
		)
	look += Vector2(
		-_touch_look_delta.x * TOUCH_LOOK_RADIANS_PER_PIXEL * touch_look_sensitivity,
		-_touch_look_delta.y * TOUCH_LOOK_RADIANS_PER_PIXEL * touch_look_sensitivity
	)
	var joy_x: float = Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var joy_y: float = Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(joy_x) < GAMEPAD_LOOK_DEADZONE:
		joy_x = 0.0
	if absf(joy_y) < GAMEPAD_LOOK_DEADZONE:
		joy_y = 0.0
	look += Vector2(-joy_x, -joy_y) * GAMEPAD_LOOK_RADIANS_PER_SECOND * sensitivity * delta
	if invert_y:
		look.y = -look.y
	frame.look = Vector2(
		clampf(look.x, -MAX_LOOK_PER_TICK, MAX_LOOK_PER_TICK),
		clampf(look.y, -MAX_LOOK_PER_TICK, MAX_LOOK_PER_TICK)
	)

	var key_jump_pressed: bool = poll_bound_actions and Input.is_action_just_pressed("jump")
	var key_jump_held: bool = poll_bound_actions and Input.is_action_pressed("jump")
	var key_dash_pressed: bool = poll_bound_actions and Input.is_action_just_pressed("dash")
	var key_parry_pressed: bool = poll_bound_actions and Input.is_action_just_pressed("parry")
	var key_fire_pressed: bool = poll_bound_actions and Input.is_action_just_pressed("fire")
	var key_fire_held: bool = poll_bound_actions and Input.is_action_pressed("fire")
	var key_alt_pressed: bool = poll_bound_actions and Input.is_action_just_pressed("alt_fire")
	var key_alt_held: bool = poll_bound_actions and Input.is_action_pressed("alt_fire")
	frame.jump_pressed = key_jump_pressed or touch_jump_pressed
	frame.jump_held = key_jump_held or touch_jump_held
	frame.dash_pressed = key_dash_pressed or touch_dash_pressed
	frame.parry_pressed = key_parry_pressed or touch_parry_pressed
	frame.fire_pressed = key_fire_pressed or touch_fire_pressed
	frame.fire_held = key_fire_held or touch_fire_held
	frame.alt_fire_pressed = key_alt_pressed or touch_alt_fire_pressed
	frame.alt_fire_held = key_alt_held
	if poll_bound_actions:
		for slot: int in range(1, 5):
			if Input.is_action_just_pressed("weapon_%d" % slot):
				frame.weapon_slot = slot
	var cycle: int = 0
	if poll_bound_actions:
		if Input.is_action_just_pressed("weapon_next"):
			cycle += 1
		if Input.is_action_just_pressed("weapon_prev"):
			cycle -= 1
	if touch_weapon_cycle_pressed:
		cycle += 1
	if touch_weapon_prev_pressed:
		cycle -= 1
	frame.weapon_cycle = clampi(cycle, -1, 1)

	_mouse_delta = Vector2.ZERO
	_touch_look_delta = Vector2.ZERO
	touch_jump_pressed = false
	touch_dash_pressed = false
	touch_parry_pressed = false
	touch_fire_pressed = false
	touch_alt_fire_pressed = false
	touch_weapon_cycle_pressed = false
	touch_weapon_prev_pressed = false
	return frame


func set_touch_move(value: Vector2) -> void:
	touch_move = value.limit_length(1.0)


func add_touch_look(delta_pixels: Vector2) -> void:
	_touch_look_delta += delta_pixels
	_set_device(DEVICE_TOUCH)


func press_touch_jump() -> void:
	touch_jump_pressed = true
	touch_jump_held = true
	_set_device(DEVICE_TOUCH)


func set_touch_jump_held(held: bool) -> void:
	touch_jump_held = held
	_set_device(DEVICE_TOUCH)


func press_touch_dash() -> void:
	touch_dash_pressed = true
	_set_device(DEVICE_TOUCH)


func press_touch_parry() -> void:
	touch_parry_pressed = true
	_set_device(DEVICE_TOUCH)


func press_touch_fire() -> void:
	touch_fire_pressed = true
	touch_fire_held = true
	_set_device(DEVICE_TOUCH)


func set_touch_fire_held(held: bool) -> void:
	touch_fire_held = held
	_set_device(DEVICE_TOUCH)


func press_touch_alt_fire() -> void:
	touch_alt_fire_pressed = true
	_set_device(DEVICE_TOUCH)


func press_touch_weapon_cycle() -> void:
	touch_weapon_cycle_pressed = true
	_set_device(DEVICE_TOUCH)


func set_device_touch() -> void:
	_set_device(DEVICE_TOUCH)


func clear_pending() -> void:
	_mouse_delta = Vector2.ZERO
	_touch_look_delta = Vector2.ZERO
	touch_jump_pressed = false
	touch_dash_pressed = false
	touch_parry_pressed = false
	touch_fire_pressed = false
	touch_alt_fire_pressed = false
	touch_weapon_cycle_pressed = false
	touch_weapon_prev_pressed = false


func _set_device(device: StringName) -> void:
	if last_device == device:
		return
	last_device = device
	device_changed.emit(device)
