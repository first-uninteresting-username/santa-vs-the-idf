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
