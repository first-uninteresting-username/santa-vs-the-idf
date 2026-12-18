extends SceneTree
## Headless scene integration tests: main menu, options/credits, combat game scene,
## input paths, pause/settings, death/restart, debug tools, results, and campaign saves.
## Run with: godot --headless --path . --script res://tests/game_scene_test.gd

const DT: float = 1.0 / 60.0
const USER_FILES: PackedStringArray = [
	"user://profile.json", "user://profile.json.bak", "user://profile.json.tmp",
	"user://settings.json", "user://settings.json.bak", "user://settings.json.tmp",
]

var _failures: PackedStringArray = []
var _checks: int = 0
var _user_backup: Dictionary = {}


func _initialize() -> void:
	_run()


func _ok(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func _run() -> void:
	_backup_user_files()
	await process_frame
	await _test_main_menu()
	await _test_game_scene_m2()
	await _test_weapon_switching_and_campaign_save()
	await _test_menu_to_game_flow()
	current_scene = null
	for child: Node in root.get_children():
		child.queue_free()
	await _wait_frames(3)
	_restore_user_files()
	_finish()


func _backup_user_files() -> void:
	for path: String in USER_FILES:
		if FileAccess.file_exists(path):
			_user_backup[path] = FileAccess.get_file_as_bytes(path)
		else:
			_user_backup[path] = null


func _restore_user_files() -> void:
	for path: String in USER_FILES:
		var data: Variant = _user_backup.get(path, null)
		if data == null:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file != null:
				file.store_buffer(data as PackedByteArray)
				file.close()


func _wait_frames(count: int = 2) -> void:
	for _i: int in count:
		await process_frame


func _wait_physics(count: int = 2) -> void:
	for _i: int in count:
		await physics_frame


func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _send_mouse(button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)


func _test_main_menu() -> void:
	var packed := load("res://ui/main_menu.tscn") as PackedScene
	_ok(packed != null, "main menu scene loads")
	if packed == null:
		return
	var menu: Control = packed.instantiate() as Control
	root.add_child(menu)
	await _wait_frames(2)
	_ok(menu.get("_registry") != null and (menu.get("_registry") as AssetRegistry).is_valid(), "main menu loads valid registry")
	_ok(menu.get("_campaign_button") != null and menu.get("_level_select_button") != null, "main menu builds Campaign and Level Select")
	_ok(menu.get("_workshop_button") != null and menu.get("_boss_rush_button") != null, "main menu builds Workshop Rush and Boss Rush")
	_ok(menu.get("_options_button") != null and menu.get("_credits_button") != null and menu.get("_quit_button") != null, "main menu builds Options, Credits, Quit")
	_ok(menu.get("_arena_button") != null and menu.get("_course_button") != null, "main menu builds prototype entries")
	var main_panel: Control = menu.get("_main_panel") as Control
	_ok(main_panel.visible, "main panel is visible on boot")
	(menu.call("_open_level_select"))
	await _wait_frames(1)
	var level_panel: Control = menu.get("_level_select_panel") as Control
	var level_list: VBoxContainer = menu.get("_level_list") as VBoxContainer
	var difficulty_ids: Array = menu.get("_difficulty_ids")
	_ok(level_panel.visible and not main_panel.visible, "Level Select opens as a menu panel")
	_ok(difficulty_ids.size() == 4, "Level Select offers all four difficulties")
	_ok(level_list.get_child_count() == 7, "Level Select lists all seven campaign levels")
	if level_list.get_child_count() >= 2:
		var first_button: Button = level_list.get_child(0).get_child(0) as Button
		var second_button: Button = level_list.get_child(1).get_child(0) as Button
		_ok(not first_button.disabled, "LVL-1-1 is selectable on a clean profile")
		_ok(second_button.disabled, "LVL-1-2 starts locked on a clean profile")
	menu.call("_open_credits")
	await _wait_frames(1)
	var credits_panel: Control = menu.get("_credits_panel") as Control
	_ok(credits_panel.visible, "Credits panel opens")
	var credits_text: String = _find_label_text(credits_panel)
	_ok(credits_text.contains("Raven Vector (TheRavenVector)") and credits_text.contains("MIT License"), "Credits panel shows artist credit and MIT notice")
	_ok(credits_text.contains("Santa VS the IDF official ost - Jewist Space Laser Bossfight"), "Credits panel includes the required exact sensitive track title")
	_ok(credits_text.contains(CreditsService.COPYRIGHT_LINE), "Credits panel includes adopted copyright line")
	menu.call("_open_settings")
	await _wait_frames(1)
	var settings_menu: SettingsMenu = menu.get("_settings_menu") as SettingsMenu
	_ok(settings_menu.visible, "Options opens the settings overlay")
	_ok(not main_panel.visible, "main panel hides behind settings")
	settings_menu.close()
	await _wait_frames(1)
	_ok(not settings_menu.visible and main_panel.visible, "closing settings returns to main panel")
	menu.call("_show_main_panel")
	menu.queue_free()
	await _wait_frames(2)


func _find_label_text(node: Node) -> String:
	var text: String = ""
	if node is Label:
		text += (node as Label).text + "\n"
	for child: Node in node.get_children():
		text += _find_label_text(child)
	return text


func _test_game_scene_m2() -> void:
	GameLaunch.start_level("M2_ARENA", "normal", "m2_arena", false)
	var packed := load("res://presentation/game.tscn") as PackedScene
	_ok(packed != null, "game scene loads")
	if packed == null:
		return
	var game: Node3D = packed.instantiate() as Node3D
	root.add_child(game)
	await _wait_frames(2)
	await _wait_physics(3)
	var sim: LevelSim = game.get("_sim") as LevelSim
	var service: InputService = game.get("_input_service") as InputService
	var hud: CombatHud = game.get_node("HUDLayer/HUD") as CombatHud
	var pause_menu: PauseMenu = game.get_node("HUDLayer/PauseMenu") as PauseMenu
	var results_screen: ResultsScreen = game.get_node("HUDLayer/ResultsScreen") as ResultsScreen
	var settings_menu: SettingsMenu = game.get_node("HUDLayer/SettingsMenu") as SettingsMenu
	var touch: TouchControls = game.get_node("HUDLayer/TouchControls") as TouchControls
	var weapon_view: WeaponView = game.get("_weapon_view") as WeaponView
	_ok(sim != null and service != null and hud != null and pause_menu != null and results_screen != null and settings_menu != null, "game scene constructs simulation, input, HUD, and overlays")
	if sim == null or service == null or hud == null:
		game.queue_free()
		return
	_ok(sim.level_def.id == "M2_ARENA" and sim.difficulty_id == "normal", "game scene uses requested level and difficulty")
	_ok(weapon_view != null and weapon_view.weapon_id == "WPN-CARBINE", "weapon viewmodel builds for the starter Carbine")
	_ok(game.get("_projectile_nodes").size() == 128 and (game.get("_pickup_nodes") as Array).size() == 64, "projectile and pickup visual pools are preallocated")
	_ok(touch.combat_enabled, "touch controls enable combat buttons in game scene")
	# Keyboard movement through InputService -> LevelSim.
	_send_key(KEY_W, true)
	await _wait_physics(4)
	_ok(service.last_device == InputService.DEVICE_KBM, "keyboard movement switches device to keyboard/mouse")
	_ok(sim.motor.velocity.z < -0.5, "keyboard W drives forward movement in the game scene")
	_send_key(KEY_W, false)
	await _wait_physics(2)
	# Enter the arena trigger and verify barriers, spawns, visuals, and HUD state.
	sim.motor.position = sim.level_def.arenas[0].entry_position
	sim.motor.velocity = Vector3.ZERO
	await _wait_physics(3)
	_ok(sim.arena_active and sim.current_arena_index == 0, "entering arena trigger starts the encounter")
	_ok(game.get("_gate_meshes") != null and (game.get("_gate_meshes") as Dictionary).size() >= 2, "barrier visuals are built from level data")
	await _wait_frames(2)
	var entry_gate_index: int = sim.level_def.box_index("gate_entry")
	var gate_mesh: MeshInstance3D = (game.get("_gate_meshes") as Dictionary).get(entry_gate_index, null) as MeshInstance3D
	_ok(gate_mesh != null and gate_mesh.visible, "locked arena barrier becomes visible")
	await _wait_physics(8)
	_ok(sim.alive_enemies() > 0, "first arena wave spawns enemies")
	_ok((game.get("_enemy_visuals") as Dictionary).size() > 0, "enemy procedural visuals instantiate")
	var enemy_root: Node3D = game.get("_enemy_root") as Node3D
	_ok(enemy_root.get_child_count() > 0, "enemy visuals are attached to the scene")
	await _wait_frames(2)
	_ok(not hud.get("_objective_label").get("text").is_empty(), "HUD objective text is populated")
	_ok(hud.get("_ammo_label").get("text").contains("/ 240"), "HUD shows current weapon reserve")
	# Primary fire through mouse input; tracer VFX and ammo consumption.
	var ammo_before: int = sim.weapons.current_ammo()
	_send_mouse(MOUSE_BUTTON_LEFT, true)
	await _wait_physics(2)
	_send_mouse(MOUSE_BUTTON_LEFT, false)
	await _wait_frames(2)
	_ok(sim.weapons.current_ammo() < ammo_before, "left mouse fires the Carbine and consumes ammo")
	_ok((game.get("_transient_vfx") as Array).size() > 0 or sim.event_weapon_fired, "weapon fire creates presentation feedback")
	await _wait_physics(10)
	# Touch combat fire button feeds the same InputService path.
	var service_ammo_before: int = sim.weapons.current_ammo()
	touch._handle_press(30, touch.get("_fire_rect").get_center())
	await _wait_physics(3)
	touch._handle_release(30)
	await _wait_physics(2)
	_ok(sim.weapons.current_ammo() < service_ammo_before, "touch FIRE button fires through InputService")
	# Pause via Esc/action, verify simulation freezes, then resume.
	_send_key(KEY_ESCAPE, true)
	await _wait_frames(2)
	_send_key(KEY_ESCAPE, false)
	await _wait_frames(1)
	_ok(bool(game.get("_paused")) and pause_menu.visible, "Escape opens the pause menu")
	var tick_before_pause: int = sim.tick_count
	await _wait_physics(3)
	_ok(sim.tick_count == tick_before_pause, "simulation is frozen while paused")
	# Pause -> Options -> Back returns to pause menu.
	pause_menu.options_requested.emit()
	await _wait_frames(1)
	_ok(settings_menu.visible and not pause_menu.visible, "pause Options opens settings overlay")
	settings_menu.close()
	await _wait_frames(1)
	_ok(pause_menu.visible and not settings_menu.visible, "closing settings returns to the pause menu")
	pause_menu.resume_requested.emit()
	await _wait_frames(2)
	_ok(not bool(game.get("_paused")) and not pause_menu.visible, "Resume closes pause and resumes simulation")
	await _wait_physics(2)
	_ok(sim.tick_count > tick_before_pause, "simulation advances after resume")
	# Death overlay and one-input restart.
	sim.motor.god_mode = false
	sim.damage_player(999.0, sim.motor.position, "ranged")
	await _wait_frames(2)
	_ok(sim.motor.dead and bool(hud.get("_dead")), "lethal damage shows death state in HUD")
	_ok((hud.get("_death_title") as Label).visible and (hud.get("_death_hint") as Label).visible, "death overlay title and retry prompt are visible")
	service.press_touch_fire()
	await _wait_physics(3)
	_ok(not sim.motor.dead and sim.motor.health > 99.0, "one fire input restarts the encounter instantly")
	_ok(sim.arena_active and sim.current_arena_index == 0, "restart resets the active arena")
	await _wait_physics(8)
	_ok((game.get("_enemy_visuals") as Dictionary).size() > 0, "restart repopulates enemy visuals")
	# Debug keys (debug builds only).
	if OS.is_debug_build():
		_send_key(KEY_F1, true)
		await _wait_frames(1)
		_send_key(KEY_F1, false)
		await _wait_frames(2)
		_ok(bool(game.get("_debug_overlay_on")), "F1 enables debug overlay")
		var overlay: DebugOverlay = game.get_node("HUDLayer/DebugOverlay") as DebugOverlay
		_ok(overlay.visible and overlay.text.contains("entities:"), "debug overlay displays combat state and entity counts")
		_send_key(KEY_F4, true)
		await _wait_frames(2)
		_send_key(KEY_F4, false)
		await _wait_frames(1)
		_ok(bool(game.get("_show_hitboxes")), "F4 toggles hitbox/spawn debug visuals")
		_send_key(KEY_F2, true)
		await _wait_frames(2)
		_send_key(KEY_F2, false)
		await _wait_frames(1)
		_ok(sim.motor.noclip, "F2 toggles debug no-clip")
		_send_key(KEY_F2, true)
		await _wait_frames(2)
		_send_key(KEY_F2, false)
		await _wait_frames(1)
		_ok(not sim.motor.noclip, "F2 toggles debug no-clip off")
		_send_key(KEY_F5, true)
		await _wait_frames(2)
		_send_key(KEY_F5, false)
		await _wait_frames(1)
		_ok(sim.motor.god_mode, "F5 toggles god mode")
		var alive_before_spawn: int = sim.alive_enemies()
		_send_key(KEY_F6, true)
		await _wait_frames(2)
		_send_key(KEY_F6, false)
		await _wait_physics(2)
		await _wait_frames(1)
		_ok(sim.alive_enemies() > alive_before_spawn, "F6 spawns a debug enemy")
		_ok((game.get("_enemy_visuals") as Dictionary).size() >= sim.alive_enemies(), "debug-spawned enemy receives a visual")
		# F7 skips the arena and should trigger completion/results on the single-arena M2 level.
		_send_key(KEY_F7, true)
		await _wait_frames(2)
		_send_key(KEY_F7, false)
		await _wait_physics(4)
		await _wait_frames(3)
		_ok(sim.complete and bool(game.get("_results_open")), "F7 skip arena leads to level completion and results")
		_ok(results_screen.visible, "Results overlay is visible after completion")
		var results_text: String = _find_label_text(results_screen)
		_ok(results_text.contains(tr("UI_RESULTS_GRADE")) and results_text.contains(tr("UI_RESULTS_SCORE")), "Results overlay displays grade and score fields")
		(results_screen.retry_requested.emit())
		await _wait_frames(2)
		await _wait_physics(2)
		_ok(not results_screen.visible and not bool(game.get("_results_open")) and not sim.complete, "Results Retry restarts the level")
	game.queue_free()
	await _wait_frames(2)


func _test_weapon_switching_and_campaign_save() -> void:
	# Remove default profile for this run to verify unlock persistence deterministically.
	for path: String in ["user://profile.json", "user://profile.json.bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	GameLaunch.start_level("LVL-1-3", "normal", "campaign", false)
	var packed := load("res://presentation/game.tscn") as PackedScene
	if packed == null:
		return
	var game: Node3D = packed.instantiate() as Node3D
	root.add_child(game)
	await _wait_frames(2)
	await _wait_physics(2)
	var sim: LevelSim = game.get("_sim") as LevelSim
	var weapon_view: WeaponView = game.get("_weapon_view") as WeaponView
	var touch: TouchControls = game.get_node("HUDLayer/TouchControls") as TouchControls
	var results_screen: ResultsScreen = game.get_node("HUDLayer/ResultsScreen") as ResultsScreen
	_ok(sim != null and sim.level_def.id == "LVL-1-3", "LVL-1-3 vertical slice scene loads")
	if sim == null:
		game.queue_free()
		return
	_ok(sim.weapons.weapon_ids.size() == 3 and sim.weapons.has_weapon("WPN-CARBINE") and sim.weapons.has_weapon("WPN-SHOTGUN") and sim.weapons.has_weapon("WPN-LAUNCHER"), "LVL-1-3 owns Carbine, Coalburst, and Reindeer Launcher")
	# Direct slot key 2 -> heater switch within 0.10 s.
	_send_key(KEY_2, true)
	await _wait_physics(2)
	_send_key(KEY_2, false)
	await _wait_frames(2)
	_ok(sim.weapons.current_id() == "WPN-SHOTGUN", "key 2 switches to Coalburst")
	_ok(weapon_view.weapon_id == "WPN-SHOTGUN", "weapon viewmodel updates to Coalburst silhouette")
	_send_key(KEY_3, true)
	await _wait_physics(2)
	_send_key(KEY_3, false)
	await _wait_frames(2)
	_ok(sim.weapons.current_id() == "WPN-LAUNCHER" and weapon_view.weapon_id == "WPN-LAUNCHER", "key 3 switches to Reindeer Launcher and updates viewmodel")
	# Alternate fire through E.
	await _wait_physics(6)
	var ammo_before_alt: int = sim.weapons.current_ammo()
	_send_key(KEY_E, true)
	await _wait_physics(2)
	_send_key(KEY_E, false)
	await _wait_frames(2)
	_ok(sim.weapons.current_ammo() == ammo_before_alt - 1, "E triggers alternate fire and spends one rocket")
	_ok(sim.projectiles.active_count() > 0, "alternate fire spawns a pooled projectile visual")
	# Touch weapon-swap button cycles back to the Carbine.
	touch._handle_press(31, touch.get("_swap_rect").get_center())
	await _wait_physics(2)
	touch._handle_release(31)
	await _wait_frames(2)
	_ok(sim.weapons.current_id() == "WPN-CARBINE" and weapon_view.weapon_id == "WPN-CARBINE", "touch SWAP cycles weapons")
	_ok(sim.weapons.weapon_ids.size() == 3, "touch swap keeps owned weapon count")
	# Clear all arenas through debug skip to exercise campaign results and save profile.
	for _attempt: int in 10:
		if bool(game.get("_results_open")):
			break
		sim.debug_skip_arena()
		game.call("_sync_interpolation")
		game.call("_clear_enemy_visuals")
		await _wait_frames(1)
		await _wait_physics(3)
	_ok(sim.complete and bool(game.get("_results_open")), "LVL-1-3 completion through all arenas shows results")
	_ok(results_screen.visible, "campaign results overlay visible")
	_ok(String(game.get("_next_level_id")) == "LVL-2-1" and bool(game.get("_has_next_level")), "LVL-1-3 results point to next level LVL-2-1")
	var profile := SaveService.new()
	_ok(profile.load_from_file(), "campaign results save profile")
	_ok(profile.is_level_unlocked("LVL-2-1"), "completing LVL-1-3 unlocks LVL-2-1 in saved profile")
	_ok(not profile.best_result("LVL-1-3", "normal").is_empty(), "LVL-1-3 best result is saved per difficulty")
	_ok(int(profile.best_result("LVL-1-3", "normal").get("secrets_total", 0)) == 2, "saved result records secret total")
	game.queue_free()
	await _wait_frames(2)


func _test_menu_to_game_flow() -> void:
	GameLaunch.start_level("M2_ARENA", "normal", "m2_arena", false)
	var packed := load("res://ui/main_menu.tscn") as PackedScene
	if packed == null:
		return
	var menu: Control = packed.instantiate() as Control
	root.add_child(menu)
	await _wait_frames(2)
	menu.call("_on_arena_pressed")
	await _wait_frames(4)
	var game_node: Node = null
	for child: Node in root.get_children():
		if child.name == "Game" or child.has_method("_show_results"):
			game_node = child
			break
	_ok(game_node != null, "prototype Combat Arena button launches the game scene")
	if game_node != null:
		var sim: LevelSim = game_node.get("_sim") as LevelSim
		_ok(sim != null and sim.level_def.id == "M2_ARENA", "menu-launched game scene runs the requested level")
		game_node.queue_free()
	menu.queue_free()
	await _wait_frames(3)


func _finish() -> void:
	if _failures.is_empty():
		print("PASS: game scene integration tests (%d checks)" % _checks)
		quit(0)
	else:
		for failure: String in _failures:
			push_error("FAIL: %s" % failure)
			print("FAIL: %s" % failure)
		print("FAIL: game scene integration tests (%d failures, %d checks)" % [_failures.size(), _checks])
		quit(1)
