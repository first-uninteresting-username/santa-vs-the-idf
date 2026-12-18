class_name SettingsService
extends RefCounted
## Versioned, persistent settings and input bindings (docs/GAME_SPEC.md Sections 14.3, 16;
## REQ-SAVE-001/004, REQ-MOVE-008, REQ-ACC-002/004).
## Gameplay reads values through this service; the settings UI writes them and saves atomically.

const FOV_MIN: float = 70.0
const FOV_MAX: float = 120.0
const FOV_DEFAULT: float = 100.0
const HUD_SCALE_MIN: float = 0.8
const HUD_SCALE_MAX: float = 1.5
const HUD_OPACITY_MIN: float = 0.2
const HUD_OPACITY_MAX: float = 1.0
const SCHEMA_VERSION: int = 2
const DEFAULT_PATH: String = "user://settings.json"
const BACKUP_SUFFIX: String = ".bak"
const REQUIRED_BUSES: PackedStringArray = ["Master", "Music", "SFX", "UI", "Voice"]
const REBINDABLE_ACTIONS: PackedStringArray = [
	"move_forward", "move_back", "move_left", "move_right",
	"jump", "dash", "parry", "fire", "alt_fire",
	"weapon_1", "weapon_2", "weapon_3", "weapon_4",
	"weapon_next", "weapon_prev", "restart_course", "pause_menu",
]

static var _canonical_bindings: Dictionary = {}

var fov_horizontal: float = FOV_DEFAULT:
	set(value):
		fov_horizontal = clampf(value, FOV_MIN, FOV_MAX)
var head_bob_enabled: bool = true
var dash_kick_enabled: bool = true
var landing_dip_enabled: bool = true

# Accessibility and feedback toggles
var screen_shake_enabled: bool = true
var hit_stop_enabled: bool = true
var motion_blur_enabled: bool = false
var damage_vignette_enabled: bool = true
var reduced_effects: bool = false

# HUD and gameplay
var hud_scale: float = 1.0:
	set(value):
		hud_scale = clampf(value, HUD_SCALE_MIN, HUD_SCALE_MAX)
var hud_opacity: float = 1.0:
	set(value):
		hud_opacity = clampf(value, HUD_OPACITY_MIN, HUD_OPACITY_MAX)
var style_popups_enabled: bool = true
var hit_markers_enabled: bool = true
var damage_numbers_enabled: bool = true
var subtitles_enabled: bool = true
var crosshair_color_index: int = 0

# Input
var mouse_sensitivity: float = 1.0
var touch_sensitivity: float = 1.0
var touch_layout_mirrored: bool = false
var invert_y: bool = false
var aim_assist_strength: float = 0.35
var parry_toggle: bool = false
var bindings: Dictionary = {}

# Video
var render_scale: float = 1.0
var vsync_enabled: bool = true
var frame_rate_cap: int = 0

# Audio (linear 0..1 per required bus)
var bus_volumes: Dictionary = {}
var bus_muted: Dictionary = {}
var mono_audio: bool = false
var captions_for_cues: bool = true

# Gameplay flow
var difficulty_id: String = "normal"
var language: String = "en"

var default_bindings: Dictionary = {}
var last_load_message: String = ""
var last_save_error: String = ""


func _init() -> void:
	_initialize_defaults()


func _initialize_defaults() -> void:
	for bus_name: String in REQUIRED_BUSES:
		bus_volumes[bus_name] = 1.0
		bus_muted[bus_name] = false
	if _canonical_bindings.is_empty():
		_canonical_bindings = _snapshot_input_map()
	default_bindings = _copy_bindings(_canonical_bindings)
	bindings = _copy_bindings(default_bindings)


func _snapshot_input_map() -> Dictionary:
	var snapshot: Dictionary = {}
	for action: String in REBINDABLE_ACTIONS:
		var events: Array[Dictionary] = []
		if InputMap.has_action(action):
			for event: InputEvent in InputMap.action_get_events(action):
				var serialized: Dictionary = event_to_dict(event)
				if not serialized.is_empty():
					events.append(serialized)
		snapshot[action] = events
	return snapshot


func _copy_bindings(source: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for action_variant: Variant in source.keys():
		var action: String = String(action_variant)
		var copied: Array[Dictionary] = []
		var raw_events: Variant = source[action_variant]
		if typeof(raw_events) == TYPE_ARRAY:
			for raw: Variant in raw_events:
				if typeof(raw) == TYPE_DICTIONARY:
					copied.append((raw as Dictionary).duplicate(true))
		result[action] = copied
	return result


static func horizontal_to_vertical_fov(hfov_deg: float, aspect: float) -> float:
	var clamped_h: float = clampf(hfov_deg, FOV_MIN, FOV_MAX)
	var safe_aspect: float = maxf(aspect, 0.01)
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(clamped_h) * 0.5) / safe_aspect))


static func event_to_dict(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		var key := event as InputEventKey
		var code: int = int(key.physical_keycode) if key.physical_keycode != 0 else int(key.keycode)
		if code == 0:
			return {}
		return {"type": "key", "physical_keycode": code}
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		return {"type": "mouse_button", "button_index": int(mouse.button_index)}
	if event is InputEventJoypadButton:
		var joy_button := event as InputEventJoypadButton
		return {"type": "joy_button", "button_index": int(joy_button.button_index)}
	if event is InputEventJoypadMotion:
		var joy_axis := event as InputEventJoypadMotion
		return {"type": "joy_axis", "axis": int(joy_axis.axis), "axis_value": float(joy_axis.axis_value)}
	return {}


static func dict_to_event(data: Dictionary) -> InputEvent:
	var type_name: String = String(data.get("type", ""))
	match type_name:
		"key":
			var key := InputEventKey.new()
			key.physical_keycode = int(data.get("physical_keycode", 0)) as Key
			key.keycode = 0
			return key
		"mouse_button":
			var mouse := InputEventMouseButton.new()
			mouse.button_index = int(data.get("button_index", 0)) as MouseButton
			return mouse
		"joy_button":
			var joy_button := InputEventJoypadButton.new()
			joy_button.device = -1
			joy_button.button_index = int(data.get("button_index", 0)) as JoyButton
			return joy_button
		"joy_axis":
			var joy_axis := InputEventJoypadMotion.new()
			joy_axis.device = -1
			joy_axis.axis = int(data.get("axis", 0)) as JoyAxis
			joy_axis.axis_value = float(data.get("axis_value", 0.0))
			return joy_axis
	return null


static func event_category(event: InputEvent) -> String:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return "joy"
	if event is InputEventKey or event is InputEventMouseButton:
		return "pointer"
	return ""


static func dict_category(data: Dictionary) -> String:
	var type_name: String = String(data.get("type", ""))
	if type_name == "joy_button" or type_name == "joy_axis":
		return "joy"
	if type_name == "key" or type_name == "mouse_button":
		return "pointer"
	return ""


func apply_bindings() -> void:
	if bindings.is_empty():
		bindings = _copy_bindings(default_bindings)
	for action: String in REBINDABLE_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var raw_events: Variant = bindings.get(action, [])
		if typeof(raw_events) != TYPE_ARRAY:
			continue
		for raw: Variant in raw_events:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var event: InputEvent = dict_to_event(raw as Dictionary)
			if event != null:
				InputMap.action_add_event(action, event)


func find_conflict(action: String, event: InputEvent) -> String:
	var serialized: Dictionary = event_to_dict(event)
	if serialized.is_empty():
		return ""
	for other_action: String in REBINDABLE_ACTIONS:
		if other_action == action:
			continue
		var raw_events: Variant = bindings.get(other_action, [])
		if typeof(raw_events) != TYPE_ARRAY:
			continue
		for raw: Variant in raw_events:
			if typeof(raw) == TYPE_DICTIONARY and (raw as Dictionary) == serialized:
				return other_action
	return ""


func rebind_action(action: String, event: InputEvent) -> String:
	if not REBINDABLE_ACTIONS.has(action):
		return "invalid_action"
	var serialized: Dictionary = event_to_dict(event)
	var category: String = event_category(event)
	if serialized.is_empty() or category.is_empty():
		return "invalid_event"
	var conflict: String = find_conflict(action, event)
	if not conflict.is_empty():
		return conflict
	var kept: Array[Dictionary] = []
	var raw_events: Variant = bindings.get(action, [])
	if typeof(raw_events) == TYPE_ARRAY:
		for raw: Variant in raw_events:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var entry: Dictionary = raw
			if dict_category(entry) != category:
				kept.append(entry.duplicate(true))
	kept.append(serialized)
	bindings[action] = kept
	apply_bindings()
	return ""


func reset_bindings() -> void:
	bindings = _copy_bindings(default_bindings)
	apply_bindings()


func apply_reduced_effects_preset() -> void:
	reduced_effects = true
	head_bob_enabled = false
	dash_kick_enabled = false
	landing_dip_enabled = false
	screen_shake_enabled = false
	hit_stop_enabled = false
	motion_blur_enabled = false
	damage_vignette_enabled = false


func reset_to_defaults() -> void:
	fov_horizontal = FOV_DEFAULT
	head_bob_enabled = true
	dash_kick_enabled = true
	landing_dip_enabled = true
	screen_shake_enabled = true
	hit_stop_enabled = true
	motion_blur_enabled = false
	damage_vignette_enabled = true
	reduced_effects = false
	hud_scale = 1.0
	hud_opacity = 1.0
	style_popups_enabled = true
	hit_markers_enabled = true
	damage_numbers_enabled = true
	subtitles_enabled = true
	crosshair_color_index = 0
	mouse_sensitivity = 1.0
	touch_sensitivity = 1.0
	touch_layout_mirrored = false
	invert_y = false
	aim_assist_strength = 0.35
	parry_toggle = false
	render_scale = 1.0
	vsync_enabled = true
	frame_rate_cap = 0
	for bus_name: String in REQUIRED_BUSES:
		bus_volumes[bus_name] = 1.0
		bus_muted[bus_name] = false
	mono_audio = false
	captions_for_cues = true
	difficulty_id = "normal"
	language = "en"
	bindings = _copy_bindings(default_bindings)
	apply_bindings()


func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"fov_horizontal": fov_horizontal,
		"head_bob_enabled": head_bob_enabled,
		"dash_kick_enabled": dash_kick_enabled,
		"landing_dip_enabled": landing_dip_enabled,
		"screen_shake_enabled": screen_shake_enabled,
		"hit_stop_enabled": hit_stop_enabled,
		"motion_blur_enabled": motion_blur_enabled,
		"damage_vignette_enabled": damage_vignette_enabled,
		"reduced_effects": reduced_effects,
		"hud_scale": hud_scale,
		"hud_opacity": hud_opacity,
		"style_popups_enabled": style_popups_enabled,
		"hit_markers_enabled": hit_markers_enabled,
		"damage_numbers_enabled": damage_numbers_enabled,
		"subtitles_enabled": subtitles_enabled,
		"crosshair_color_index": crosshair_color_index,
		"mouse_sensitivity": mouse_sensitivity,
		"touch_sensitivity": touch_sensitivity,
		"touch_layout_mirrored": touch_layout_mirrored,
		"invert_y": invert_y,
		"aim_assist_strength": aim_assist_strength,
		"parry_toggle": parry_toggle,
		"render_scale": render_scale,
		"vsync_enabled": vsync_enabled,
		"frame_rate_cap": frame_rate_cap,
		"bus_volumes": bus_volumes.duplicate(true),
		"bus_muted": bus_muted.duplicate(true),
		"mono_audio": mono_audio,
		"captions_for_cues": captions_for_cues,
		"difficulty_id": difficulty_id,
		"language": language,
		"bindings": _copy_bindings(bindings),
	}


## Migrates at least the previous released schema version (v1) forward to v2.
func migrate_dict(data: Dictionary) -> Dictionary:
	var version: int = int(data.get("schema_version", 0))
	if version < 1 or version > SCHEMA_VERSION:
		return {}
	var migrated: Dictionary = data.duplicate(true)
	if version == 1:
		# v1 -> v2: accessibility/feedback defaults plus explicit audio/gameplay fields.
		for key: String in [
			"screen_shake_enabled", "hit_stop_enabled", "damage_vignette_enabled",
			"reduced_effects", "style_popups_enabled", "hit_markers_enabled",
			"damage_numbers_enabled", "subtitles_enabled", "crosshair_color_index",
			"mouse_sensitivity", "touch_sensitivity", "touch_layout_mirrored", "invert_y",
			"aim_assist_strength", "parry_toggle",
			"render_scale", "vsync_enabled", "frame_rate_cap", "mono_audio",
			"captions_for_cues", "difficulty_id", "language",
		]:
			if not migrated.has(key):
				migrated[key] = to_dict()[key]
		if not migrated.has("bus_volumes") or typeof(migrated.get("bus_volumes")) != TYPE_DICTIONARY:
			migrated["bus_volumes"] = bus_volumes.duplicate(true)
		if not migrated.has("bus_muted") or typeof(migrated.get("bus_muted")) != TYPE_DICTIONARY:
			migrated["bus_muted"] = bus_muted.duplicate(true)
		if not migrated.has("fov_horizontal") and migrated.has("fov"):
			migrated["fov_horizontal"] = migrated["fov"]
		migrated["schema_version"] = 2
	return migrated


func from_dict(data: Dictionary) -> bool:
	var migrated: Dictionary = migrate_dict(data)
	if migrated.is_empty():
		return false
	fov_horizontal = float(migrated.get("fov_horizontal", FOV_DEFAULT))
	head_bob_enabled = bool(migrated.get("head_bob_enabled", true))
	dash_kick_enabled = bool(migrated.get("dash_kick_enabled", true))
	landing_dip_enabled = bool(migrated.get("landing_dip_enabled", true))
	screen_shake_enabled = bool(migrated.get("screen_shake_enabled", true))
	hit_stop_enabled = bool(migrated.get("hit_stop_enabled", true))
	motion_blur_enabled = bool(migrated.get("motion_blur_enabled", false))
	damage_vignette_enabled = bool(migrated.get("damage_vignette_enabled", true))
	reduced_effects = bool(migrated.get("reduced_effects", false))
	hud_scale = float(migrated.get("hud_scale", 1.0))
	hud_opacity = float(migrated.get("hud_opacity", 1.0))
	style_popups_enabled = bool(migrated.get("style_popups_enabled", true))
	hit_markers_enabled = bool(migrated.get("hit_markers_enabled", true))
	damage_numbers_enabled = bool(migrated.get("damage_numbers_enabled", true))
	subtitles_enabled = bool(migrated.get("subtitles_enabled", true))
	crosshair_color_index = int(migrated.get("crosshair_color_index", 0))
	mouse_sensitivity = clampf(float(migrated.get("mouse_sensitivity", 1.0)), 0.1, 5.0)
	touch_sensitivity = clampf(float(migrated.get("touch_sensitivity", 1.0)), 0.1, 5.0)
	touch_layout_mirrored = bool(migrated.get("touch_layout_mirrored", false))
	invert_y = bool(migrated.get("invert_y", false))
	aim_assist_strength = clampf(float(migrated.get("aim_assist_strength", 0.35)), 0.0, 1.0)
	parry_toggle = bool(migrated.get("parry_toggle", false))
	render_scale = clampf(float(migrated.get("render_scale", 1.0)), 0.5, 1.0)
	vsync_enabled = bool(migrated.get("vsync_enabled", true))
	frame_rate_cap = maxi(0, int(migrated.get("frame_rate_cap", 0)))
	mono_audio = bool(migrated.get("mono_audio", false))
	captions_for_cues = bool(migrated.get("captions_for_cues", true))
	difficulty_id = String(migrated.get("difficulty_id", "normal"))
	language = String(migrated.get("language", "en"))
	_load_bus_dicts(migrated)
	var raw_bindings: Variant = migrated.get("bindings", {})
	bindings = _copy_bindings(default_bindings)
	if typeof(raw_bindings) == TYPE_DICTIONARY:
		for action_variant: Variant in (raw_bindings as Dictionary).keys():
			var action: String = String(action_variant)
			if not REBINDABLE_ACTIONS.has(action):
				continue
			var raw_events: Variant = (raw_bindings as Dictionary)[action_variant]
			if typeof(raw_events) != TYPE_ARRAY:
				continue
			var events: Array[Dictionary] = []
			for raw: Variant in (raw_events as Array):
				if typeof(raw) != TYPE_DICTIONARY:
					continue
				var entry: Dictionary = raw
				var type_name: String = String(entry.get("type", ""))
				if type_name in ["key", "mouse_button", "joy_button", "joy_axis"]:
					events.append(entry.duplicate(true))
			bindings[action] = events
	apply_bindings()
	return true


func _load_bus_dicts(data: Dictionary) -> void:
	var raw_volumes: Variant = data.get("bus_volumes", {})
	var raw_muted: Variant = data.get("bus_muted", {})
	for bus_name: String in REQUIRED_BUSES:
		var volume: float = 1.0
		if typeof(raw_volumes) == TYPE_DICTIONARY and (raw_volumes as Dictionary).has(bus_name):
			volume = clampf(float((raw_volumes as Dictionary)[bus_name]), 0.0, 1.0)
		bus_volumes[bus_name] = volume
		var muted: bool = false
		if typeof(raw_muted) == TYPE_DICTIONARY and (raw_muted as Dictionary).has(bus_name):
			muted = bool((raw_muted as Dictionary)[bus_name])
		bus_muted[bus_name] = muted


func set_bus_volume(bus_name: String, linear: float) -> void:
	if not REQUIRED_BUSES.has(bus_name):
		return
	bus_volumes[bus_name] = clampf(linear, 0.0, 1.0)


func get_bus_volume(bus_name: String) -> float:
	return float(bus_volumes.get(bus_name, 1.0))


func set_bus_muted(bus_name: String, muted: bool) -> void:
	if not REQUIRED_BUSES.has(bus_name):
		return
	bus_muted[bus_name] = muted


func get_bus_muted(bus_name: String) -> bool:
	return bool(bus_muted.get(bus_name, false))


func apply_audio() -> void:
	for bus_name: String in REQUIRED_BUSES:
		var bus_index: int = AudioServer.get_bus_index(bus_name)
		if bus_index < 0:
			continue
		var linear: float = clampf(get_bus_volume(bus_name), 0.0, 1.0)
		AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(bus_index, get_bus_muted(bus_name) or linear <= 0.0001)


func apply_runtime() -> void:
	apply_bindings()
	apply_audio()
	Engine.max_fps = maxi(0, frame_rate_cap)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED)


func save_to_file(path: String = DEFAULT_PATH) -> bool:
	last_save_error = ""
	var temp_path: String = path + ".tmp"
	var backup_path: String = path + BACKUP_SUFFIX
	var temp_file := FileAccess.open(temp_path, FileAccess.WRITE)
	if temp_file == null:
		last_save_error = "cannot open temp settings file: %s" % temp_path
		return false
	temp_file.store_string(JSON.stringify(to_dict(), "\t"))
	temp_file.close()
	var global_temp: String = ProjectSettings.globalize_path(temp_path)
	var global_path: String = ProjectSettings.globalize_path(path)
	var global_backup: String = ProjectSettings.globalize_path(backup_path)
	var dir_path: String = global_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir_path):
		DirAccess.make_dir_recursive_absolute(dir_path)
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(backup_path):
			DirAccess.remove_absolute(global_backup)
		var backup_error: Error = DirAccess.rename_absolute(global_path, global_backup)
		if backup_error != OK:
			last_save_error = "cannot rotate settings backup (error %d)" % backup_error
			return false
	var move_error: Error = DirAccess.rename_absolute(global_temp, global_path)
	if move_error != OK:
		last_save_error = "cannot commit settings file (error %d)" % move_error
		return false
	return true


func load_from_file(path: String = DEFAULT_PATH) -> bool:
	last_load_message = ""
	var main_data: Variant = _read_json(path)
	if typeof(main_data) == TYPE_DICTIONARY and from_dict(main_data as Dictionary):
		return true
	var backup_path: String = path + BACKUP_SUFFIX
	var backup_data: Variant = _read_json(backup_path)
	if typeof(backup_data) == TYPE_DICTIONARY and from_dict(backup_data as Dictionary):
		last_load_message = "UI_SETTINGS_RESTORED_BACKUP"
		return true
	reset_to_defaults()
	last_load_message = "UI_SETTINGS_CORRUPT_CLEAN" if FileAccess.file_exists(path) else ""
	return false


static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var parser := JSON.new()
	var error: Error = parser.parse(file.get_as_text())
	if error != OK:
		return null
	return parser.data
