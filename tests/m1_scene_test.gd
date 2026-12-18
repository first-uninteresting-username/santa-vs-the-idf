extends SceneTree
## Headless scene integration test for presentation/movement_course.tscn:
## scene boot, touch controls -> InputService -> fixed-tick sim, and debug overlay toggle.
## Run with: godot --headless --path . --script res://tests/m1_scene_test.gd

const FIXED_DT: float = 1.0 / 60.0

var _failures: PackedStringArray = []
var _checks: int = 0


func _initialize() -> void:
	_run()


func _ok(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func _run() -> void:
	await process_frame
	var packed: PackedScene = load("res://presentation/movement_course.tscn") as PackedScene
	_ok(packed != null, "movement course scene loads")
	if packed == null:
		_finish()
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var sim: MovementCourseSim = scene.get("_sim")
	var service: InputService = scene.get("_input_service")
	var touch_controls: TouchControls = scene.get_node("HUDLayer/TouchControls") as TouchControls
	var debug_overlay: DebugOverlay = scene.get_node("HUDLayer/DebugOverlay") as DebugOverlay
	var hud: MovementHud = scene.get_node("HUDLayer/HUD") as MovementHud
	_ok(sim != null, "course scene constructs the simulation")
	_ok(service != null, "course scene constructs InputService")
	_ok(touch_controls != null, "course scene has TouchControls")
	_ok(debug_overlay != null, "course scene has DebugOverlay")
	_ok(hud != null, "course scene has MovementHud")
	if sim == null or service == null or touch_controls == null or debug_overlay == null:
		_finish()
		return

	# Input.parse_input_event takes window coordinates; the headless window is scaled
	# relative to the logical canvas, so convert logical control positions first.
	var logical_size: Vector2 = touch_controls.size

	# Touch stick: hidden controls must still wake on the first touch.
	var stick_origin := Vector2(logical_size.x * 0.18, logical_size.y * 0.72)
	var touch_down := InputEventScreenTouch.new()
	touch_down.index = 0
	touch_down.position = root.get_final_transform() * stick_origin
	touch_down.pressed = true
	Input.parse_input_event(touch_down)
	await process_frame
	_ok(touch_controls.visible, "first touch reveals touch controls")
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = root.get_final_transform() * (stick_origin + Vector2(0.0, -70.0))
	Input.parse_input_event(drag)
	await physics_frame
	await physics_frame
	await physics_frame
	_ok(service.touch_move.y > 0.7, "touch stick drag sets forward move (got %s)" % str(service.touch_move))
	_ok(sim.motor.velocity.z < -0.5, "touch stick drives forward movement in sim (vz=%.2f)" % sim.motor.velocity.z)

	var touch_up := InputEventScreenTouch.new()
	touch_up.index = 0
	touch_up.position = root.get_final_transform() * (stick_origin + Vector2(0.0, -70.0))
	touch_up.pressed = false
	Input.parse_input_event(touch_up)
	await physics_frame
	await physics_frame

	# Touch jump button.
	var jump_rect: Rect2 = touch_controls.get("_jump_rect")
	var jump_touch := InputEventScreenTouch.new()
	jump_touch.index = 1
	jump_touch.position = root.get_final_transform() * jump_rect.get_center()
	jump_touch.pressed = true
	Input.parse_input_event(jump_touch)
	await physics_frame
	await physics_frame
	_ok(sim.motor.position.y > 0.1 or sim.motor.velocity.y > 0.0, "touch jump button jumps in sim (y=%.2f)" % sim.motor.position.y)
	var jump_release := InputEventScreenTouch.new()
	jump_release.index = 1
	jump_release.position = root.get_final_transform() * jump_rect.get_center()
	jump_release.pressed = false
	Input.parse_input_event(jump_release)
	await physics_frame

	# Touch restart button resets the course simulation.
	var restart_rect: Rect2 = touch_controls.get("_restart_rect")
	_ok(restart_rect.size.x > 0.0 and restart_rect.size.y > 0.0, "touch restart button has a layout rect")
	var menu_rect: Rect2 = touch_controls.get("_menu_rect")
	_ok(menu_rect.size.x > 0.0 and menu_rect.size.y > 0.0, "touch menu button has a layout rect")
	_ok(sim.tick_count > 5, "simulation has advanced before restart button test")
	var restart_touch := InputEventScreenTouch.new()
	restart_touch.index = 2
	restart_touch.position = root.get_final_transform() * restart_rect.get_center()
	restart_touch.pressed = true
	Input.parse_input_event(restart_touch)
	await physics_frame
	await physics_frame
	_ok(sim.tick_count < 5, "touch restart button restarts the course sim (tick=%d)" % sim.tick_count)
	_ok(sim.motor.position.distance_to(sim.def.spawn_position) < 0.5, "touch restart returns the player to spawn")
	var restart_release := InputEventScreenTouch.new()
	restart_release.index = 2
	restart_release.position = root.get_final_transform() * restart_rect.get_center()
	restart_release.pressed = false
	Input.parse_input_event(restart_release)
	await physics_frame

	# Keyboard + mouse events drive the same InputService path as touch.
	_send_key(KEY_W, true)
	await physics_frame
	await physics_frame
	await physics_frame
	_ok(service.last_device == InputService.DEVICE_KBM, "keyboard press switches last device back to keyboard/mouse")
	_ok(sim.motor.velocity.z < -0.5, "keyboard W drives forward movement in sim (vz=%.2f)" % sim.motor.velocity.z)
	_send_key(KEY_W, false)
	await physics_frame

	_send_key(KEY_SPACE, true)
	await physics_frame
	await physics_frame
	_ok(sim.motor.position.y > 0.1 or sim.motor.velocity.y > 0.0, "keyboard Space jumps in sim (y=%.2f)" % sim.motor.position.y)
	_send_key(KEY_SPACE, false)
	await physics_frame

	var dash_before: int = sim.motor.dash_charges
	_send_key(KEY_SHIFT, true)
	await physics_frame
	await physics_frame
	_ok(sim.motor.dash_charges < dash_before, "keyboard Shift spends a dash charge (charges=%d)" % sim.motor.dash_charges)
	_send_key(KEY_SHIFT, false)
	await physics_frame

	_send_key(KEY_F, true)
	await physics_frame
	await physics_frame
	_ok(sim.motor.parry_window_left > 0.0, "keyboard F opens the parry window (window=%.2f)" % sim.motor.parry_window_left)
	_send_key(KEY_F, false)
	await physics_frame

	# Keyboard restart action resets the course before gamepad checks.
	_send_key(KEY_R, true)
	await physics_frame
	await physics_frame
	_ok(sim.tick_count < 5, "keyboard R restarts the course sim (tick=%d)" % sim.tick_count)
	_send_key(KEY_R, false)
	await physics_frame

	# Gamepad stick, A, B, and right-stick look.
	_send_joy_axis(JOY_AXIS_LEFT_Y, -1.0)
	await physics_frame
	await physics_frame
	await physics_frame
	_ok(service.last_device == InputService.DEVICE_GAMEPAD, "gamepad stick switches last device to gamepad")
	_ok(sim.motor.velocity.z < -0.5, "gamepad left stick drives forward movement in sim (vz=%.2f)" % sim.motor.velocity.z)
	_send_joy_axis(JOY_AXIS_LEFT_Y, 0.0)
	await physics_frame

	_send_joy_button(JOY_BUTTON_A, true)
	await physics_frame
	await physics_frame
	_ok(sim.motor.position.y > 0.1 or sim.motor.velocity.y > 0.0, "gamepad A jumps in sim (y=%.2f)" % sim.motor.position.y)
	_send_joy_button(JOY_BUTTON_A, false)
	await physics_frame

	dash_before = sim.motor.dash_charges
	_send_joy_button(JOY_BUTTON_B, true)
	await physics_frame
	await physics_frame
	_ok(sim.motor.dash_charges < dash_before, "gamepad B spends a dash charge (charges=%d)" % sim.motor.dash_charges)
	_send_joy_button(JOY_BUTTON_B, false)
	await physics_frame

	var yaw_before: float = sim.motor.yaw
	_send_joy_axis(JOY_AXIS_RIGHT_X, 1.0)
	await physics_frame
	await physics_frame
	_ok(sim.motor.yaw < yaw_before - 0.01, "gamepad right stick turns the view (yaw %.3f -> %.3f)" % [yaw_before, sim.motor.yaw])
	_send_joy_axis(JOY_AXIS_RIGHT_X, 0.0)
	await physics_frame

	# Keyboard must switch device prompts back after gamepad use.
	_send_key(KEY_W, true)
	await physics_frame
	await physics_frame
	_ok(service.last_device == InputService.DEVICE_KBM, "keyboard press after gamepad restores keyboard/mouse device")
	_send_key(KEY_W, false)
	await physics_frame

	# Debug overlay toggles on F1 in debug builds.
	if OS.is_debug_build():
		var f1 := InputEventKey.new()
		f1.keycode = KEY_F1
		f1.physical_keycode = KEY_F1
		f1.pressed = true
		Input.parse_input_event(f1)
		await process_frame
		await process_frame
		await process_frame
		_ok(bool(scene.get("_debug_overlay_on")), "F1 enables debug overlay in debug builds")
		_ok(debug_overlay.visible, "debug overlay becomes visible")
		var f1_up := InputEventKey.new()
		f1_up.keycode = KEY_F1
		f1_up.physical_keycode = KEY_F1
		f1_up.pressed = false
		Input.parse_input_event(f1_up)
		await process_frame
		Input.parse_input_event(f1)
		await process_frame
		await process_frame
		_ok(not bool(scene.get("_debug_overlay_on")), "F1 toggles debug overlay off again")

	# Debug no-clip toggle (F2) and restart (F3).
	if OS.is_debug_build():
		var f2 := InputEventKey.new()
		f2.keycode = KEY_F2
		f2.physical_keycode = KEY_F2
		f2.pressed = true
		Input.parse_input_event(f2)
		await process_frame
		await process_frame
		_ok(sim.motor.noclip, "F2 toggles no-clip in debug builds")
		Input.parse_input_event(f2)
		await process_frame
		await process_frame
		_ok(not sim.motor.noclip, "F2 toggles no-clip back off")

	scene.queue_free()
	await process_frame
	_finish()


func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _send_joy_button(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)


func _send_joy_axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)


func _finish() -> void:
	if _failures.is_empty():
		print("PASS: M1 scene integration tests (%d checks)" % _checks)
		quit(0)
	else:
		for failure: String in _failures:
			push_error("FAIL: %s" % failure)
			print("FAIL: %s" % failure)
		print("FAIL: M1 scene integration tests (%d failures, %d checks)" % [_failures.size(), _checks])
		quit(1)
