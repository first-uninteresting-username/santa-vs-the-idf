extends Node3D
## Playable combat level scene: fixed 60 Hz LevelSim with interpolated presentation,
## pooled VFX, HUD, audio, touch controls, pause/settings/results, and debug tooling.

const FIXED_DELTA: float = 1.0 / 60.0
const MAIN_MENU_SCENE: String = "res://ui/main_menu.tscn"
const GAME_SCENE: String = "res://presentation/game.tscn"
const TUNING_PATH: String = "res://data/movement_tuning.tres"
const PROJECTILE_VISUALS: int = 128
const PICKUP_POOL: int = 64
const ZONE_RING_POOL: int = 20
const AURA_LINK_POOL: int = 24
const ENEMY_HITBOX_POOL: int = 16
const DEBUG_SPAWN_ROSTER: PackedStringArray = ["EN-TROOPER", "EN-SHIELD", "EN-DRONE", "EN-MORTAR", "EN-HOUND", "EN-OFFICER"]

@onready var _camera: CameraRig = $Camera
@onready var _sun: DirectionalLight3D = $Sun
@onready var _hud: CombatHud = $HUDLayer/HUD
@onready var _debug_overlay: DebugOverlay = $HUDLayer/DebugOverlay
@onready var _touch_controls: TouchControls = $HUDLayer/TouchControls
@onready var _pause_menu: PauseMenu = $HUDLayer/PauseMenu
@onready var _results_screen: ResultsScreen = $HUDLayer/ResultsScreen
@onready var _settings_menu: SettingsMenu = $HUDLayer/SettingsMenu

var _registry: AssetRegistry
var _level: LevelDef
var _sim: LevelSim
var _settings: SettingsService
var _save: SaveService
var _tuning: MovementTuning
var _audio: AudioService
var _input_service: InputService

var _level_root: Node3D
var _enemy_root: Node3D
var _vfx_root: Node3D
var _aura_root: Node3D
var _debug_root: Node3D
var _weapon_view: WeaponView
var _gate_meshes: Dictionary = {}
var _projectile_nodes: Array[MeshInstance3D] = []
var _projectile_materials: Dictionary = {}
var _pickup_nodes: Array[Node3D] = []
var _pickup_children: Array[Dictionary] = []
var _enemy_visuals: Dictionary = {}
var _zone_rings: Array[MeshInstance3D] = []
var _zone_labels: Array[Label3D] = []
var _zone_materials: Dictionary = {}
var _aura_rings: Dictionary = {}
var _aura_links: Array[MeshInstance3D] = []
var _transient_vfx: Array[Dictionary] = []
var _enemy_hitboxes: Array[MeshInstance3D] = []
var _player_hitbox: MeshInstance3D
var _exit_pad_mesh: MeshInstance3D
var _exit_pad_material: StandardMaterial3D
var _exit_label: Label3D
var _projectile_mesh: SphereMesh
var _debug_spawn_cycle: int = 0

var _prev_position: Vector3 = Vector3.ZERO
var _curr_position: Vector3 = Vector3.ZERO
var _prev_yaw: float = 0.0
var _curr_yaw: float = 0.0
var _prev_pitch: float = 0.0
var _curr_pitch: float = 0.0
var _visual_time: float = 0.0

var _debug_enabled: bool = false
var _debug_overlay_on: bool = false
var _show_hitboxes: bool = false
var _paused: bool = false
var _results_open: bool = false
var _settings_open: bool = false
var _settings_from_pause: bool = false
var _has_next_level: bool = false
var _next_level_id: String = ""
var _touch_mode: bool = false
var _mouse_captured: bool = false
var _frame_ms: float = 0.0
var _result_recorded: bool = false


func _ready() -> void:
	_debug_enabled = OS.is_debug_build()
	_settings = SettingsService.new()
	_settings.load_from_file()
	_settings.apply_runtime()
	_tuning = load(TUNING_PATH) as MovementTuning
	if _tuning == null:
		_tuning = MovementTuning.new()
	var tuning_errors: PackedStringArray = _tuning.validate()
	if not tuning_errors.is_empty():
		_show_load_error(tuning_errors)
		return
	_registry = AssetRegistry.load_default()
	var requested_level: String = GameLaunch.level_id if not GameLaunch.level_id.is_empty() else "M2_ARENA"
	var level: LevelDef = _registry.get_level(requested_level)
	if level == null:
		level = _registry.get_level("M2_ARENA")
	if level == null or not level.is_valid():
		var level_errors: PackedStringArray = PackedStringArray(["level: %s" % requested_level])
		if level != null:
			level_errors.append_array(level.errors)
		_show_load_error(level_errors)
		return
	_level = level
	var difficulty_id: String = GameLaunch.difficulty_id if not GameLaunch.difficulty_id.is_empty() else _settings.difficulty_id
	_sim = LevelSim.new(_registry, _level, difficulty_id, _tuning)
	_save = SaveService.new()
	_save.load_from_file()
	_audio = AudioService.new()
	_audio.name = "AudioService"
	add_child(_audio)
	var tracks: Array = _registry.music_manifest.get("tracks", []) if typeof(_registry.music_manifest.get("tracks", [])) == TYPE_ARRAY else []
	_audio.preload_music_tracks(tracks)
	_audio.play_music(_level.music_id)
	_camera.settings = _settings
	_sun.rotation_degrees = Vector3(-48.0, -34.0, 0.0)
	_apply_render_settings()
	_build_level_visuals()
	_build_combat_visuals()
	_build_debug_visuals()
	_build_weapon_view()
	_input_service = InputService.new()
	_input_service.name = "InputService"
	add_child(_input_service)
	_input_service.mouse_sensitivity = _settings.mouse_sensitivity
	_input_service.touch_sensitivity = _settings.touch_sensitivity
	_input_service.invert_y = _settings.invert_y
	_input_service.device_changed.connect(_on_device_changed)
	_touch_controls.input_service = _input_service
	_touch_controls.mirrored = _settings.touch_layout_mirrored
	_touch_controls.setup(true)
	if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
		_input_service.set_device_touch()
	_touch_controls.restart_requested.connect(_restart_encounter)
	_touch_controls.menu_requested.connect(_open_pause)
	_hud.setup(_settings, _tuning, _registry)
	_pause_menu.resume_requested.connect(_resume_from_pause)
	_pause_menu.restart_requested.connect(_on_pause_restart)
	_pause_menu.options_requested.connect(_on_pause_options)
	_pause_menu.quit_requested.connect(_on_pause_quit)
	_results_screen.retry_requested.connect(_on_results_retry)
	_results_screen.next_requested.connect(_on_results_next)
	_results_screen.level_select_requested.connect(_on_results_level_select)
	_results_screen.menu_requested.connect(_on_results_menu)
	_settings_menu.closed.connect(_on_settings_closed)
	_touch_mode = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if _touch_mode:
		_touch_controls.reveal()
	else:
		_capture_mouse()
	_sync_interpolation()
	_update_weapon_def(true)
	_update_world_static_visuals()


func _physics_process(_delta: float) -> void:
	if _sim == null or _paused or _results_open or _settings_open:
		return
	if _sim.motor.dead:
		if _sim.level_def.mode == "workshop_rush" and not _results_open:
			_show_results()
			return
		var dead_frame: InputFrame = _input_service.sample(FIXED_DELTA)
		if dead_frame.fire_pressed or dead_frame.jump_pressed or dead_frame.parry_pressed or dead_frame.dash_pressed or Input.is_action_just_pressed("restart_course"):
			_restart_encounter()
		return
	if Input.is_action_just_pressed("restart_course"):
		_restart_encounter()
		return
	var frame: InputFrame = _input_service.sample(FIXED_DELTA)
	_apply_aim_assist(frame)
	_prev_position = _curr_position
	_prev_yaw = _curr_yaw
	_prev_pitch = _curr_pitch
	_sim.step(FIXED_DELTA, frame)
	_curr_position = _sim.motor.position
	_curr_yaw = _sim.motor.yaw
	_curr_pitch = _sim.motor.pitch
	if _sim.motor.event_respawned:
		_prev_position = _curr_position
		_prev_yaw = _curr_yaw
		_prev_pitch = _curr_pitch
		_camera.on_respawn()
	if _sim.weapons.event_switched:
		_weapon_view.on_switch()
		_audio.play_sfx("weapon_switch", "SFX", -6.0)
		_update_weapon_def()
	if _sim.motor.event_dash_started:
		_camera.on_dash_started()
	if _sim.motor.event_landed:
		_camera.on_landed(_sim.motor.landed_speed)
	_handle_frame_events(_sim.frame_events)
	_hud.apply_events(_sim.frame_events, _sim)
	_sync_enemy_ticks()
	_update_weapon_def()
	if _sim.event_level_completed and not _results_open:
		_show_results()


func _process(delta: float) -> void:
	_frame_ms = lerpf(_frame_ms, delta * 1000.0, 0.1)
	_mouse_captured = Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
	if _sim == null:
		return
	_visual_time += delta
	var alpha: float = Engine.get_physics_interpolation_fraction()
	var yaw: float = lerp_angle(_prev_yaw, _curr_yaw, alpha)
	var pitch: float = lerpf(_prev_pitch, _curr_pitch, alpha)
	var horizontal_speed: float = Vector2(_sim.motor.velocity.x, _sim.motor.velocity.z).length()
	_camera.update_view(_prev_position, _curr_position, yaw, pitch, horizontal_speed, _sim.motor.grounded, alpha, delta)
	_hud.update_state(_sim, _input_service, delta)
	_update_weapon_view(delta)
	_update_enemy_visuals(alpha)
	_update_projectile_visuals()
	_update_pickup_visuals(delta)
	_update_zone_visuals()
	_update_aura_visuals()
	_update_gate_visuals()
	_update_exit_visuals()
	_update_transient_vfx(delta)
	_update_debug_overlay()
	_update_debug_visuals(alpha)


func _unhandled_input(event: InputEvent) -> void:
	if _sim == null:
		return
	if event.is_action_pressed("pause_menu"):
		if _settings_open or _results_open:
			return
		if _paused:
			_resume_from_pause()
		else:
			_open_pause()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not _mouse_captured and not _touch_mode and not _paused and not _results_open:
			_capture_mouse()
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if not _debug_enabled:
		return
	var key: Key = key_event.keycode if key_event.keycode != 0 else key_event.physical_keycode
	match key:
		KEY_F1:
			_debug_overlay_on = not _debug_overlay_on
		KEY_F2:
			_sim.motor.set_noclip(not _sim.motor.noclip)
		KEY_F3:
			_restart_encounter()
		KEY_F4:
			_show_hitboxes = not _show_hitboxes
			_debug_root.visible = _show_hitboxes
		KEY_F5:
			_sim.motor.god_mode = not _sim.motor.god_mode
		KEY_F6:
			_debug_spawn_next_enemy()
		KEY_F7:
			_sim.debug_skip_arena()
			_sync_interpolation()
			_clear_enemy_visuals()
			_hud.reset_feedback()
		_:
			return
	get_viewport().set_input_as_handled()


func _apply_aim_assist(frame: InputFrame) -> void:
	var strength: float = clampf(_settings.aim_assist_strength, 0.0, 1.0)
	if strength <= 0.0 or _sim.motor.dead:
		return
	var eye: Vector3 = _sim.player_eye_position()
	var best_angle: float = deg_to_rad(5.0)
	var best_delta := Vector2.ZERO
	for enemy: EnemyAI in _sim.enemies:
		if enemy.is_dead() or not enemy.is_targetable():
			continue
		var to_enemy: Vector3 = enemy.body_center() - eye
		if to_enemy.length_squared() < 0.0001:
			continue
		var normalized: Vector3 = to_enemy.normalized()
		var target_yaw: float = atan2(-normalized.x, -normalized.z)
		var target_pitch: float = clampf(asin(clampf(normalized.y, -1.0, 1.0)), -PlayerMotor.PITCH_LIMIT, PlayerMotor.PITCH_LIMIT)
		var delta_yaw: float = wrapf(target_yaw - _sim.motor.yaw, -PI, PI)
		var delta_pitch: float = target_pitch - _sim.motor.pitch
		var angle: float = Vector2(delta_yaw, delta_pitch).length()
		if angle < best_angle:
			best_angle = angle
			best_delta = Vector2(delta_yaw, delta_pitch)
	if best_angle < deg_to_rad(5.0):
		frame.look += best_delta * strength * 0.12


func _capture_mouse() -> void:
	if _touch_mode:
		return
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_mouse_captured = true


func _apply_render_settings() -> void:
	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.scaling_3d_scale = clampf(_settings.render_scale, 0.5, 1.0)


func _release_mouse() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_mouse_captured = false


func _sync_interpolation() -> void:
	_prev_position = _sim.motor.position
	_curr_position = _sim.motor.position
	_prev_yaw = _sim.motor.yaw
	_curr_yaw = _sim.motor.yaw
	_prev_pitch = _sim.motor.pitch
	_curr_pitch = _sim.motor.pitch


func _on_device_changed(device: StringName) -> void:
	if device == InputService.DEVICE_TOUCH:
		_touch_mode = true
		_touch_controls.reveal()


func _open_pause() -> void:
	if _sim == null or _results_open or _settings_open or _paused:
		return
	_paused = true
	_release_mouse()
	_touch_controls.visible = false
	_pause_menu.open()


func _resume_from_pause() -> void:
	_paused = false
	_pause_menu.close()
	_settings_open = false
	_touch_controls.visible = _touch_mode
	_input_service.clear_pending()
	if not _touch_mode:
		_capture_mouse()


func _on_pause_restart() -> void:
	_resume_from_pause()
	_restart_encounter()


func _on_pause_options() -> void:
	_settings_from_pause = true
	_settings_open = true
	_pause_menu.close()
	_settings_menu.open(_settings, _registry)


func _on_pause_quit() -> void:
	_on_pause_quit_direct()


func _on_pause_quit_direct() -> void:
	_audio.stop_music()
	_release_mouse()
	_go_to_menu("main")


func _on_settings_closed() -> void:
	_settings_open = false
	_input_service.mouse_sensitivity = _settings.mouse_sensitivity
	_input_service.touch_sensitivity = _settings.touch_sensitivity
	_input_service.invert_y = _settings.invert_y
	_touch_controls.mirrored = _settings.touch_layout_mirrored
	_touch_controls.setup(true)
	_apply_render_settings()
	if _settings_from_pause:
		_settings_from_pause = false
		_pause_menu.open()
	else:
		_paused = false
		_touch_controls.visible = _touch_mode
		if not _touch_mode:
			_capture_mouse()


func _go_to_menu(page: String = "main") -> void:
	GameLaunch.return_page = page
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _restart_encounter() -> void:
	if _sim == null:
		return
	_sim.restart_encounter()
	_paused = false
	_results_open = false
	_pause_menu.close()
	_results_screen.visible = false
	_result_recorded = false
	_sync_interpolation()
	_clear_enemy_visuals()
	_clear_transient_vfx()
	_hud.reset_feedback()
	_weapon_view.reset_pose()
	_input_service.clear_pending()
	_camera.on_respawn()
	_audio.play_music(_level.music_id)
	_touch_controls.visible = _touch_mode
	if not _touch_mode:
		_capture_mouse()


func _restart_level_from_results() -> void:
	_sim.restart_level()
	_paused = false
	_results_open = false
	_pause_menu.close()
	_results_screen.visible = false
	_result_recorded = false
	_sync_interpolation()
	_clear_enemy_visuals()
	_clear_transient_vfx()
	_hud.reset_feedback()
	_weapon_view.reset_pose()
	_input_service.clear_pending()
	_camera.on_respawn()
	_audio.play_music(_level.music_id)
	_touch_controls.visible = _touch_mode
	if not _touch_mode:
		_capture_mouse()


func _on_results_retry() -> void:
	_restart_level_from_results()


func _on_results_next() -> void:
	if not _has_next_level or _next_level_id.is_empty():
		return
	GameLaunch.start_level(_next_level_id, _sim.difficulty_id, GameLaunch.mode if GameLaunch.mode == "campaign" else "campaign", GameLaunch.modified)
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_results_level_select() -> void:
	_go_to_menu("level_select")


func _on_results_menu() -> void:
	_go_to_menu("main")


func _show_results() -> void:
	if _results_open or _result_recorded:
		return
	_results_open = true
	_result_recorded = true
	_release_mouse()
	_touch_controls.visible = false
	var summary: Dictionary = _sim.result_summary()
	var secret_ids: Array = []
	for secret: Dictionary in _level.secrets:
		if bool(_sim.secrets_found.get(String(secret.get("id", "")), false)):
			secret_ids.append(String(secret.get("id", "")))
	summary["discovered_secret_ids"] = secret_ids
	var campaign_index: int = _registry.campaign_level_ids.find(_level.id)
	_next_level_id = ""
	if campaign_index >= 0 and campaign_index + 1 < _registry.campaign_level_ids.size():
		_next_level_id = _registry.campaign_level_ids[campaign_index + 1]
	_has_next_level = not _next_level_id.is_empty() and _registry.level_by_id.has(_next_level_id)
	if campaign_index >= 0 and _save != null:
		_save.record_result(_level.id, _sim.difficulty_id, summary, _registry.campaign_level_ids, GameLaunch.modified)
		_save.save_to_file()
	var difficulty_cfg: Dictionary = _registry.difficulties.get_difficulty(_sim.difficulty_id)
	var difficulty_label: String = tr(String(difficulty_cfg.get("label_key", "UI_DIFF_NORMAL")))
	var title_key: String = "UI_RESULTS_TITLE"
	if _sim.level_def.mode == "workshop_rush":
		title_key = "UI_RESULTS_RUSH_TITLE"
	elif _sim.level_def.mode == "boss_rush":
		title_key = "UI_RESULTS_BOSS_RUSH_TITLE"
	_results_screen.show_results(summary, _has_next_level, tr(_level.title_key), difficulty_label, title_key)


func _handle_frame_events(events: Array[Dictionary]) -> void:
	for event: Dictionary in events:
		var type_name: String = String(event.get("type", ""))
		match type_name:
			"enemy_spawn":
				_ensure_enemy_visual(int(event.get("uid", -1)), String(event.get("enemy_id", "")), event.get("position", Vector3.ZERO))
			"enemy_hit":
				var visual: EnemyVisual = _enemy_visuals.get(int(event.get("uid", -1)), null) as EnemyVisual
				if visual != null:
					visual.flash()
				var blocked: bool = bool(event.get("blocked", false))
				_audio.play_positional("hit_blocked" if blocked else "hit", event.get("position", Vector3.ZERO), -4.0)
			"enemy_died":
				var pos: Vector3 = event.get("position", Vector3.ZERO)
				var dead_uid: int = int(event.get("uid", -1))
				var dead_visual: EnemyVisual = _enemy_visuals.get(dead_uid, null) as EnemyVisual
				if dead_visual != null:
					dead_visual.mark_dead()
					dead_visual.queue_free()
					_enemy_visuals.erase(dead_uid)
				_spawn_explosion_vfx(pos, 0.85, Color(1.0, 0.72, 0.35), 0.22)
				_audio.play_positional("enemy_death", pos, -2.0)
			"enemy_telegraph":
				_audio.play_positional("enemy_telegraph", event.get("position", Vector3.ZERO), 1.0)
				_audio.duck_music(0.7)
			"weapon_fire":
				_on_weapon_fire_event(String(event.get("weapon_id", "")), String(event.get("label", "primary")))
			"no_ammo":
				_audio.play_sfx("fire_dry", "SFX", -6.0)
			"parry":
				_audio.play_sfx("parry", "SFX", 0.0)
				_weapon_view.on_parry(true)
			"melee_swing":
				_weapon_view.on_parry(false)
				if int(event.get("hit_uid", -1)) >= 0:
					_audio.play_sfx("hit", "SFX", -4.0)
			"player_hit":
				_audio.play_sfx("player_hit", "SFX", -1.0)
				_camera.add_shake(0.4 if String(event.get("source", "")) != "self" else 0.2)
			"pickup":
				_audio.play_sfx("pickup", "SFX", -3.0)
			"explosion":
				var owner_kind: String = String(event.get("owner", "enemy"))
				var exp_color: Color = Color(1.0, 0.72, 0.32) if owner_kind == "player" else Color(1.0, 0.36, 0.22)
				_spawn_explosion_vfx(event.get("position", Vector3.ZERO), float(event.get("radius", 1.5)), exp_color, 0.25)
				if owner_kind == "player":
					_camera.add_shake(0.25)
				elif String(event.get("kind", "")) in ["mortar", "artillery"]:
					_camera.add_shake(0.35)
			"shockwave":
				_spawn_shockwave_vfx(event.get("position", Vector3.ZERO), float(event.get("radius", 4.0)))
				_camera.add_shake(0.45)
			"tracer":
				_spawn_tracer_vfx(event.get("from", Vector3.ZERO), event.get("to", Vector3.ZERO), String(event.get("weapon_id", "")), bool(event.get("hit_enemy", false)))
			"arena_started":
				_audio.duck_music(0.5)
			"arena_cleared":
				_audio.play_sfx("arena_clear", "SFX", -1.0)
			"boss_phase":
				_audio.play_sfx("boss_phase", "SFX", 0.0)
				_camera.add_shake(0.5)
				var boss_visual: EnemyVisual = _enemy_visuals.get(int(event.get("uid", -1)), null) as EnemyVisual
				if boss_visual != null:
					boss_visual.flash()
			"shield_broken":
				var shield_visual: EnemyVisual = _enemy_visuals.get(int(event.get("uid", -1)), null) as EnemyVisual
				if shield_visual != null:
					shield_visual.flash()
				_audio.play_positional("hit_blocked", event.get("position", Vector3.ZERO), 0.0)
			"secret_found":
				_audio.play_sfx("pickup", "SFX", -2.0)


func _on_weapon_fire_event(weapon_id: String, label: String) -> void:
	var is_alt: bool = label == "alternate"
	var sfx: String = "fire_carbine"
	match weapon_id:
		"WPN-CARBINE":
			sfx = "alt_fire" if is_alt else "fire_carbine"
		"WPN-SHOTGUN":
			sfx = "alt_fire" if is_alt else "fire_shotgun"
		"WPN-LAUNCHER":
			sfx = "fire_launcher"
		"WPN-RAIL":
			sfx = "alt_fire" if is_alt else "fire_rail"
	_audio.play_sfx(sfx, "SFX", -2.0 if is_alt else 0.0)
	_weapon_view.on_fire(is_alt)


func _update_weapon_def(force: bool = false) -> void:
	var def: WeaponDef = _sim.weapons.current_def()
	if def == null:
		return
	if force or def.id != _weapon_view.weapon_id:
		_weapon_view.set_weapon(def)


func _update_weapon_view(delta: float) -> void:
	if _weapon_view == null or _sim == null:
		return
	_weapon_view.set_charge(_sim.weapons.charge_progress())
	var speed: float = Vector2(_sim.motor.velocity.x, _sim.motor.velocity.z).length()
	_weapon_view.update_view(delta, speed, _sim.motor.grounded, _settings)


func _sync_enemy_ticks() -> void:
	if _sim == null:
		return
	var alive_uids: Dictionary = {}
	for enemy: EnemyAI in _sim.enemies:
		if enemy.is_dead():
			continue
		alive_uids[enemy.uid] = true
		if not _enemy_visuals.has(enemy.uid):
			_ensure_enemy_visual(enemy.uid, enemy.def.id, enemy.position)
		var visual: EnemyVisual = _enemy_visuals[enemy.uid] as EnemyVisual
		visual.push_tick(enemy)
	for uid_variant: Variant in _enemy_visuals.keys().duplicate():
		var uid: int = int(uid_variant)
		if not alive_uids.has(uid):
			var stale: EnemyVisual = _enemy_visuals[uid] as EnemyVisual
			if stale != null:
				stale.queue_free()
			_enemy_visuals.erase(uid)


func _ensure_enemy_visual(uid: int, enemy_id: String, pos: Vector3) -> EnemyVisual:
	if uid < 0 or _enemy_visuals.has(uid):
		return _enemy_visuals.get(uid, null) as EnemyVisual
	var def: EnemyDef = _registry.get_enemy(enemy_id)
	if def == null:
		return null
	var visual := EnemyVisual.new()
	visual.name = "Enemy_%d_%s" % [uid, enemy_id]
	_enemy_root.add_child(visual)
	visual.configure(def, pos)
	_enemy_visuals[uid] = visual
	return visual


func _clear_enemy_visuals() -> void:
	for uid_variant: Variant in _enemy_visuals.keys():
		var visual: EnemyVisual = _enemy_visuals[uid_variant] as EnemyVisual
		if visual != null:
			visual.queue_free()
	_enemy_visuals.clear()


func _update_enemy_visuals(alpha: float) -> void:
	for uid_variant: Variant in _enemy_visuals.keys():
		var visual: EnemyVisual = _enemy_visuals[uid_variant] as EnemyVisual
		if visual != null:
			visual.interpolate(alpha)


func _build_level_visuals() -> void:
	_level_root = Node3D.new()
	_level_root.name = "LevelGeometry"
	add_child(_level_root)
	_enemy_root = Node3D.new()
	_enemy_root.name = "Enemies"
	add_child(_enemy_root)
	_vfx_root = Node3D.new()
	_vfx_root.name = "Vfx"
	add_child(_vfx_root)
	_aura_root = Node3D.new()
	_aura_root.name = "Aura"
	add_child(_aura_root)
	for i: int in _level.boxes.size():
		var box: LevelDef.BoxDef = _level.boxes[i]
		var instance := MeshInstance3D.new()
		instance.name = box.id
		var mesh := BoxMesh.new()
		mesh.size = box.size
		var material := StandardMaterial3D.new()
		material.albedo_color = box.color
		material.roughness = 0.86
		material.metallic = 0.08
		if box.is_barrier:
			material.emission_enabled = true
			material.emission = Color(0.65, 0.12, 0.08)
			material.emission_energy_multiplier = 1.2
		mesh.material = material
		instance.mesh = mesh
		instance.position = box.center
		_level_root.add_child(instance)
		if box.is_barrier:
			_gate_meshes[i] = instance
			instance.visible = false
	# Ground lane accents give the arena readable traversal lanes without texture assets.
	var floor_y: float = _level.spawn_position.y + 0.012
	for lane_x: float in [-4.0, 4.0]:
		var lane := MeshInstance3D.new()
		var lane_mesh := BoxMesh.new()
		lane_mesh.size = Vector3(0.16, 0.02, 24.0)
		var lane_material := StandardMaterial3D.new()
		lane_material.albedo_color = Color(0.82, 0.74, 0.42)
		lane_material.roughness = 0.9
		lane_mesh.material = lane_material
		lane.mesh = lane_mesh
		lane.position = Vector3(lane_x, floor_y, -1.0)
		_level_root.add_child(lane)
	# Exit pad and world label.
	var exit_center := Vector3(
		(_level.exit_min.x + _level.exit_max.x) * 0.5,
		_level.exit_min.y + 0.04,
		(_level.exit_min.z + _level.exit_max.z) * 0.5
	)
	_exit_pad_mesh = MeshInstance3D.new()
	var pad_mesh := CylinderMesh.new()
	pad_mesh.top_radius = 1.65
	pad_mesh.bottom_radius = 1.65
	pad_mesh.height = 0.06
	pad_mesh.radial_segments = 24
	_exit_pad_material = StandardMaterial3D.new()
	_exit_pad_material.emission_enabled = true
	_exit_pad_material.emission = Color(0.6, 0.15, 0.1)
	_exit_pad_material.albedo_color = Color(0.35, 0.15, 0.12)
	_exit_pad_material.emission_energy_multiplier = 0.8
	pad_mesh.material = _exit_pad_material
	_exit_pad_mesh.mesh = pad_mesh
	_exit_pad_mesh.position = exit_center
	_level_root.add_child(_exit_pad_mesh)
	_exit_label = Label3D.new()
	_exit_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_exit_label.font_size = 64
	_exit_label.pixel_size = 0.007
	_exit_label.outline_size = 12
	_exit_label.position = exit_center + Vector3(0.0, 1.5, 0.0)
	_exit_label.text = tr("UI_WORLD_EXIT_LOCKED")
	_exit_label.modulate = Color(0.75, 0.48, 0.42)
	_level_root.add_child(_exit_label)


func _build_combat_visuals() -> void:
	_projectile_mesh = SphereMesh.new()
	_projectile_mesh.radius = 1.0
	_projectile_mesh.height = 2.0
	_projectile_mesh.radial_segments = 10
	_projectile_mesh.rings = 5
	_projectile_materials = {
		"player_rocket": _make_unshaded_material(Color(0.95, 0.62, 0.24, 0.95), true, 2.4),
		"player_cluster": _make_unshaded_material(Color(0.95, 0.86, 0.32, 0.95), true, 2.4),
		"enemy_orb": _make_unshaded_material(Color(1.0, 0.42, 0.16, 0.95), true, 2.5),
		"enemy_round": _make_unshaded_material(Color(1.0, 0.3, 0.2, 0.95), true, 2.0),
		"reflected": _make_unshaded_material(Color(0.32, 0.92, 1.0, 0.95), true, 2.8),
		"enemy_beam_orb": _make_unshaded_material(Color(0.38, 0.88, 1.0, 0.95), true, 2.8),
	}
	for _i: int in PROJECTILE_VISUALS:
		var node := MeshInstance3D.new()
		node.mesh = _projectile_mesh
		node.visible = false
		_vfx_root.add_child(node)
		_projectile_nodes.append(node)
	for i: int in PICKUP_POOL:
		var pickup_node := _build_pickup_node(i)
		_aura_root.add_child(pickup_node)
		_pickup_nodes.append(pickup_node)
	# Telegraph ring pool: torus outline plus a billboard "!" cue (shape + symbol).
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.88
	ring_mesh.outer_radius = 1.0
	ring_mesh.ring_segments = 32
	ring_mesh.rings = 8
	_zone_materials = {
		"mortar": _make_unshaded_material(Color(1.0, 0.55, 0.18, 0.8), true, 2.0),
		"artillery": _make_unshaded_material(Color(1.0, 0.25, 0.18, 0.82), true, 2.0),
		"beam": _make_unshaded_material(Color(0.3, 0.88, 1.0, 0.82), true, 2.2),
		"shockwave": _make_unshaded_material(Color(1.0, 0.86, 0.32, 0.82), true, 2.0),
		"melee": _make_unshaded_material(Color(1.0, 0.48, 0.24, 0.8), true, 1.8),
	}
	for _i: int in ZONE_RING_POOL:
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.visible = false
		_vfx_root.add_child(ring)
		_zone_rings.append(ring)
		var label := Label3D.new()
		label.text = "!"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 84
		label.pixel_size = 0.006
		label.outline_size = 12
		label.modulate = Color(1.0, 0.82, 0.3)
		label.no_depth_test = true
		label.visible = false
		_vfx_root.add_child(label)
		_zone_labels.append(label)
	# Aura link pool.
	var link_mesh := BoxMesh.new()
	link_mesh.size = Vector3(0.06, 0.06, 1.0)
	var link_material := _make_unshaded_material(Color(0.3, 0.95, 0.9, 0.6), true, 1.6)
	link_mesh.material = link_material
	for _i: int in AURA_LINK_POOL:
		var link := MeshInstance3D.new()
		link.mesh = link_mesh
		link.visible = false
		_aura_root.add_child(link)
		_aura_links.append(link)


func _build_pickup_node(index: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Pickup_%d" % index
	root.visible = false
	var health_mat: StandardMaterial3D = _make_unshaded_material(Color(0.35, 0.95, 0.55, 0.95), true, 1.8)
	var health := Node3D.new()
	root.add_child(health)
	_add_box_part(health, Vector3(0.46, 0.15, 0.17), Vector3.ZERO, health_mat)
	_add_box_part(health, Vector3(0.17, 0.15, 0.46), Vector3.ZERO, health_mat)
	_add_box_part(health, Vector3(0.17, 0.46, 0.17), Vector3.ZERO, health_mat)
	health.visible = false
	var armor_mat: StandardMaterial3D = _make_unshaded_material(Color(0.32, 0.68, 0.98, 0.95), true, 1.8)
	var armor_trim: StandardMaterial3D = _make_unshaded_material(Color(0.92, 0.95, 1.0, 0.95), true, 1.6)
	var armor := Node3D.new()
	root.add_child(armor)
	_add_box_part(armor, Vector3(0.46, 0.54, 0.15), Vector3(0.0, 0.02, 0.0), armor_mat)
	_add_box_part(armor, Vector3(0.25, 0.27, 0.19), Vector3(0.0, 0.08, 0.0), armor_trim)
	armor.visible = false
	var ammo_mat: StandardMaterial3D = _make_unshaded_material(Color(0.96, 0.78, 0.28, 0.95), true, 1.8)
	var ammo_dark: StandardMaterial3D = _make_unshaded_material(Color(0.16, 0.15, 0.12, 0.95), true, 1.2)
	var ammo := Node3D.new()
	root.add_child(ammo)
	_add_box_part(ammo, Vector3(0.4, 0.26, 0.3), Vector3.ZERO, ammo_mat)
	_add_box_part(ammo, Vector3(0.22, 0.1, 0.32), Vector3(0.0, 0.17, 0.0), ammo_dark)
	ammo.visible = false
	return root


func _add_box_part(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)
	return instance


func _make_unshaded_material(color: Color, emissive: bool = false, energy: float = 1.5) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 0.999:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	if emissive:
		material.emission_enabled = true
		material.emission = Color(color.r, color.g, color.b)
		material.emission_energy_multiplier = energy
	return material


func _build_debug_visuals() -> void:
	_debug_root = Node3D.new()
	_debug_root.name = "DebugVisuals"
	_debug_root.visible = false
	add_child(_debug_root)
	var player_mesh := BoxMesh.new()
	player_mesh.size = Vector3(_tuning.player_radius * 2.0, _tuning.player_height, _tuning.player_radius * 2.0)
	player_mesh.material = _make_unshaded_material(Color(0.3, 1.0, 0.5, 0.22))
	_player_hitbox = MeshInstance3D.new()
	_player_hitbox.mesh = player_mesh
	_debug_root.add_child(_player_hitbox)
	for _i: int in ENEMY_HITBOX_POOL:
		var box_mesh := BoxMesh.new()
		box_mesh.material = _make_unshaded_material(Color(1.0, 0.5, 0.2, 0.22))
		var instance := MeshInstance3D.new()
		instance.mesh = box_mesh
		instance.visible = false
		_debug_root.add_child(instance)
		_enemy_hitboxes.append(instance)
	for arena: LevelDef.ArenaDef in _level.arenas:
		for spawn_point: Dictionary in arena.spawn_points:
			var marker := MeshInstance3D.new()
			var marker_mesh := BoxMesh.new()
			marker_mesh.size = Vector3(0.7, 0.08, 0.7)
			marker_mesh.material = _make_unshaded_material(Color(0.35, 0.7, 1.0, 0.5))
			marker.mesh = marker_mesh
			marker.position = spawn_point.get("position", Vector3.ZERO) + Vector3(0.0, 0.06, 0.0)
			_debug_root.add_child(marker)


func _build_weapon_view() -> void:
	_weapon_view = WeaponView.new()
	_weapon_view.name = "WeaponView"
	_camera.add_child(_weapon_view)


func _update_world_static_visuals() -> void:
	_update_gate_visuals()
	_update_exit_visuals()


func _update_gate_visuals() -> void:
	if _sim == null:
		return
	for index_variant: Variant in _gate_meshes.keys():
		var index: int = int(index_variant)
		var mesh: MeshInstance3D = _gate_meshes[index_variant]
		mesh.visible = _sim.world.is_solid(index)


func _update_exit_visuals() -> void:
	if _sim == null or _exit_pad_material == null:
		return
	var open: bool = _sim.all_arenas_cleared() or _sim.complete
	if open:
		_exit_pad_material.albedo_color = Color(0.24, 0.65, 0.38)
		_exit_pad_material.emission = Color(0.2, 0.9, 0.5)
		_exit_pad_material.emission_energy_multiplier = 1.8
		_exit_label.text = tr("UI_WORLD_EXIT_OPEN")
		_exit_label.modulate = Color(0.55, 1.0, 0.7)
	else:
		_exit_pad_material.albedo_color = Color(0.35, 0.15, 0.12)
		_exit_pad_material.emission = Color(0.6, 0.15, 0.1)
		_exit_pad_material.emission_energy_multiplier = 0.8
		_exit_label.text = tr("UI_WORLD_EXIT_LOCKED")
		_exit_label.modulate = Color(0.72, 0.5, 0.45)


func _update_projectile_visuals() -> void:
	if _sim == null:
		return
	for i: int in _projectile_nodes.size():
		var node: MeshInstance3D = _projectile_nodes[i]
		if i >= _sim.projectiles.items.size():
			node.visible = false
			continue
		var item: Projectile = _sim.projectiles.items[i]
		node.visible = item.active
		if not item.active:
			continue
		node.position = item.position
		var mat_key: String = "enemy_round"
		var scale_vec := Vector3.ONE * maxf(item.radius, 0.12) * 1.3
		if item.owner == "player":
			if item.reflected:
				mat_key = "reflected"
			elif item.visual == "cluster":
				mat_key = "player_cluster"
				scale_vec = Vector3.ONE * maxf(item.radius, 0.15) * 1.35
			else:
				mat_key = "player_rocket"
				scale_vec = Vector3(item.radius * 0.8, item.radius * 0.8, item.radius * 2.4)
		else:
			if item.visual == "orb":
				mat_key = "enemy_orb"
				scale_vec = Vector3.ONE * maxf(item.radius, 0.2) * 1.15
			elif item.visual == "arm_shot":
				mat_key = "enemy_round"
				scale_vec = Vector3.ONE * maxf(item.radius, 0.2) * 1.45
			elif item.visual == "beam_orb":
				mat_key = "enemy_beam_orb"
				scale_vec = Vector3.ONE * maxf(item.radius, 0.22) * 1.45
			else:
				mat_key = "enemy_round"
				scale_vec = Vector3(item.radius * 0.75, item.radius * 0.75, item.radius * 1.7)
		node.material_override = _projectile_materials.get(mat_key, _projectile_materials["enemy_round"])
		node.scale = scale_vec
		if item.velocity.length_squared() > 0.0001:
			var dir: Vector3 = item.velocity.normalized()
			var up: Vector3 = Vector3.UP if absf(dir.y) < 0.96 else Vector3.RIGHT
			node.look_at(node.position + dir, up)


func _update_pickup_visuals(_delta: float) -> void:
	if _sim == null:
		return
	for i: int in _pickup_nodes.size():
		var node: Node3D = _pickup_nodes[i]
		if i >= _sim.pickups.size():
			node.visible = false
			continue
		var pickup: Pickup = _sim.pickups[i]
		node.visible = pickup.active
		if not pickup.active:
			continue
		node.position = pickup.position + Vector3(0.0, sin(_visual_time * 3.2 + float(i)) * 0.07, 0.0)
		node.rotation.y = _visual_time * 1.4 + float(i) * 0.3
		_set_pickup_visual_kind(node, pickup.kind)


func _set_pickup_visual_kind(node: Node3D, kind: String) -> void:
	# Children are reused; three distinct shapes avoid relying on color alone.
	if node.get_child_count() != 3:
		return
	for child_index: int in 3:
		var child: Node3D = node.get_child(child_index) as Node3D
		if child != null:
			child.visible = (child_index == 0 and kind == "health") or (child_index == 1 and kind == "armor") or (child_index == 2 and kind == "ammo")


func _update_zone_visuals() -> void:
	if _sim == null:
		return
	for ring: MeshInstance3D in _zone_rings:
		ring.visible = false
	for label: Label3D in _zone_labels:
		label.visible = false
	var used: int = 0
	for enemy: EnemyAI in _sim.enemies:
		if enemy.is_dead() or enemy.state != EnemyAI.STATE_TELEGRAPH or used >= _zone_rings.size():
			continue
		var kind: String = enemy.attack_kind
		if kind in ["mortar", "artillery", "beam"]:
			var centers: Array[Vector3] = []
			centers.assign(enemy.zone_centers)
			if centers.is_empty():
				centers.append(enemy.attack_target_pos)
			for center: Vector3 in centers:
				if used >= _zone_rings.size():
					break
				_show_zone_ring(used, center, enemy.attack_radius, kind)
				used += 1
		elif kind == "shockwave":
			if used < _zone_rings.size():
				_show_zone_ring(used, enemy.position, enemy.attack_radius, "shockwave")
				used += 1
		elif kind in ["bash", "pounce"]:
			if used < _zone_rings.size():
				_show_zone_ring(used, enemy.position, enemy.def.radius + 0.55, "melee")
				used += 1


func _show_zone_ring(index: int, center: Vector3, radius: float, kind: String) -> void:
	var ring: MeshInstance3D = _zone_rings[index]
	ring.visible = true
	ring.material_override = _zone_materials.get(kind, _zone_materials["mortar"])
	var pulse: float = 1.0 + 0.035 * sin(_visual_time * 11.0)
	ring.position = Vector3(center.x, center.y + 0.09, center.z)
	ring.scale = Vector3(maxf(radius, 0.4) * pulse, 0.42, maxf(radius, 0.4) * pulse)
	var label: Label3D = _zone_labels[index]
	label.visible = true
	label.position = ring.position + Vector3(0.0, 0.5, 0.0)


func _update_aura_visuals() -> void:
	if _sim == null:
		return
	var active_officers: Dictionary = {}
	var link_index: int = 0
	for enemy: EnemyAI in _sim.enemies:
		if enemy.is_dead() or enemy.def.attack_type != "aura" or not enemy.is_targetable():
			continue
		active_officers[enemy.uid] = true
		var ring: MeshInstance3D = _aura_rings.get(enemy.uid, null) as MeshInstance3D
		if ring == null:
			ring = MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.965
			torus.outer_radius = 1.0
			torus.ring_segments = 48
			torus.rings = 6
			ring.mesh = torus
			ring.material_override = _make_unshaded_material(Color(0.3, 0.92, 0.88, 0.45), true, 1.5)
			_aura_root.add_child(ring)
			_aura_rings[enemy.uid] = ring
		ring.visible = true
		ring.position = Vector3(enemy.position.x, enemy.position.y + 0.1, enemy.position.z)
		var r: float = enemy.def.aura_radius
		ring.scale = Vector3(r, 0.35, r)
		for ally: EnemyAI in _sim.enemies:
			if ally == enemy or ally.is_dead() or not ally.is_targetable() or link_index >= _aura_links.size():
				continue
			var flat: Vector3 = ally.position - enemy.position
			flat.y = 0.0
			if flat.length() <= enemy.def.aura_radius:
				var link: MeshInstance3D = _aura_links[link_index]
				link.visible = true
				_orient_link(link, enemy.body_center(), ally.body_center(), 0.07)
				link_index += 1
	for uid_variant: Variant in _aura_rings.keys():
		if not active_officers.has(int(uid_variant)):
			(_aura_rings[uid_variant] as MeshInstance3D).visible = false
	for i: int in range(link_index, _aura_links.size()):
		_aura_links[i].visible = false


func _orient_link(node: MeshInstance3D, from: Vector3, to: Vector3, thickness: float) -> void:
	var delta_vec: Vector3 = to - from
	var length: float = delta_vec.length()
	if length < 0.001:
		node.visible = false
		return
	var dir: Vector3 = delta_vec / length
	var up: Vector3 = Vector3.UP if absf(dir.y) < 0.96 else Vector3.RIGHT
	node.position = from + delta_vec * 0.5
	node.look_at(to, up)
	node.scale = Vector3(thickness, thickness, length)


func _spawn_tracer_vfx(from: Vector3, to: Vector3, weapon_id: String, _hit: bool) -> void:
	var delta_vec: Vector3 = to - from
	var length: float = delta_vec.length()
	if length < 0.15:
		return
	var color := Color(1.0, 0.62, 0.36, 0.85)
	if weapon_id == "WPN-RAIL" or weapon_id == "WPN-PARRY":
		color = Color(0.35, 0.92, 1.0, 0.9)
	elif weapon_id == "WPN-SHOTGUN":
		color = Color(1.0, 0.78, 0.35, 0.8)
	var material: StandardMaterial3D = _make_unshaded_material(color, true, 2.5)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.045, 0.045, 1.0)
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	_vfx_root.add_child(node)
	_orient_link(node, from, to, 1.0)
	_transient_vfx.append({"node": node, "t": 0.075, "duration": 0.075, "kind": "tracer", "material": material})


func _spawn_explosion_vfx(pos: Vector3, radius: float, color: Color, duration: float) -> void:
	var material: StandardMaterial3D = _make_unshaded_material(Color(color.r, color.g, color.b, 0.62), true, 2.5)
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.scale = Vector3.ONE * maxf(radius * 0.35, 0.25)
	_vfx_root.add_child(node)
	_transient_vfx.append({
		"node": node, "t": duration, "duration": duration, "kind": "explosion",
		"material": material, "start_scale": maxf(radius * 0.25, 0.2), "end_scale": maxf(radius * 0.85, 0.5),
	})


func _spawn_shockwave_vfx(pos: Vector3, radius: float) -> void:
	var material: StandardMaterial3D = _make_unshaded_material(Color(1.0, 0.86, 0.35, 0.75), true, 2.2)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.ring_segments = 32
	torus.rings = 8
	torus.material = material
	var node := MeshInstance3D.new()
	node.mesh = torus
	node.position = Vector3(pos.x, pos.y + 0.12, pos.z)
	node.scale = Vector3(radius * 0.25, 0.5, radius * 0.25)
	_vfx_root.add_child(node)
	_transient_vfx.append({
		"node": node, "t": 0.34, "duration": 0.34, "kind": "shockwave",
		"material": material, "start_scale": maxf(radius * 0.2, 0.3), "end_scale": radius,
	})


func _update_transient_vfx(delta: float) -> void:
	var index: int = _transient_vfx.size() - 1
	while index >= 0:
		var entry: Dictionary = _transient_vfx[index]
		entry["t"] = float(entry["t"]) - delta
		var node: MeshInstance3D = entry["node"] as MeshInstance3D
		var material: StandardMaterial3D = entry.get("material", null) as StandardMaterial3D
		var kind: String = String(entry.get("kind", "tracer"))
		if float(entry["t"]) <= 0.0:
			if node != null:
				node.queue_free()
			_transient_vfx.remove_at(index)
		elif node != null:
			if kind == "tracer":
				var mat: StandardMaterial3D = material
				if mat != null:
					var a: float = clampf(float(entry["t"]) / float(entry["duration"]), 0.0, 1.0)
					mat.albedo_color.a = 0.85 * a
					node.scale = Vector3(1.0 - 0.4 * (1.0 - a), 1.0 - 0.4 * (1.0 - a), node.scale.z)
			elif kind == "explosion" or kind == "shockwave":
				var progress: float = clampf(1.0 - float(entry["t"]) / float(entry["duration"]), 0.0, 1.0)
				var current_scale: float = lerpf(float(entry["start_scale"]), float(entry["end_scale"]), progress)
				if kind == "shockwave":
					node.scale = Vector3(current_scale, 0.45, current_scale)
				else:
					node.scale = Vector3.ONE * current_scale
				if material != null:
					material.albedo_color.a = 0.65 * (1.0 - progress * 0.65)
		index -= 1


func _clear_transient_vfx() -> void:
	for entry: Dictionary in _transient_vfx:
		var node: MeshInstance3D = entry.get("node", null) as MeshInstance3D
		if node != null:
			node.queue_free()
	_transient_vfx.clear()


func _debug_spawn_next_enemy() -> void:
	var enemy_id: String = DEBUG_SPAWN_ROSTER[_debug_spawn_cycle % DEBUG_SPAWN_ROSTER.size()]
	_debug_spawn_cycle += 1
	_sim.debug_spawn_enemy(enemy_id)


func _update_debug_overlay() -> void:
	if _debug_overlay == null:
		return
	var show: bool = _debug_enabled and _debug_overlay_on
	_debug_overlay.visible = show
	if show and _sim != null:
		_debug_overlay.text = _debug_overlay.format_combat_state(
			_sim, _input_service, Engine.get_frames_per_second(), _frame_ms, _show_hitboxes
		)


func _update_debug_visuals(alpha: float) -> void:
	if not _show_hitboxes or _sim == null:
		return
	var pos: Vector3 = _prev_position.lerp(_curr_position, alpha)
	_player_hitbox.position = pos + Vector3(0.0, _tuning.player_height * 0.5, 0.0)
	_player_hitbox.visible = true
	var used: int = 0
	for enemy: EnemyAI in _sim.enemies:
		if enemy.is_dead() or used >= _enemy_hitboxes.size():
			continue
		var box_mesh: BoxMesh = _enemy_hitboxes[used].mesh as BoxMesh
		box_mesh.size = Vector3(enemy.def.radius * 2.0, enemy.def.height, enemy.def.radius * 2.0)
		_enemy_hitboxes[used].position = enemy.position + Vector3(0.0, enemy.def.height * 0.5, 0.0)
		_enemy_hitboxes[used].visible = true
		used += 1
	for i: int in range(used, _enemy_hitboxes.size()):
		_enemy_hitboxes[i].visible = false


func _show_load_error(errors: PackedStringArray) -> void:
	for message: String in errors:
		push_error("Game load error: %s" % message)
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1.0, 0.4, 0.35))
	label.text = "%s\n%s" % [tr("UI_GAME_LOAD_ERROR"), "\n".join(errors)]
	layer.add_child(label)
