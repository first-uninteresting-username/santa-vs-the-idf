class_name SaveService
extends RefCounted
## Versioned campaign profile persistence (docs/GAME_SPEC.md Section 11.4, REQ-SAVE-001..005).
## Atomic writes, one rolling backup, corrupt-save fallback, and v1 -> v2 migration.

const SCHEMA_VERSION: int = 2
const DEFAULT_PATH: String = "user://profile.json"
const BACKUP_SUFFIX: String = ".bak"
const DEFAULT_UNLOCK_LEVEL: String = "LVL-1-1"

var schema_version: int = SCHEMA_VERSION
var campaign_unlocks: Dictionary = {}
var completed_levels: Dictionary = {}
var modified_results: Dictionary = {}
var discovered_secrets: Dictionary = {}
var modified_runs_flag: bool = false
var unlocked_cosmetics: Array[String] = []
var unlocked_cheats: Array[String] = []
var last_load_message: String = ""
var last_save_error: String = ""


func _init() -> void:
	reset_profile()


func reset_profile() -> void:
	schema_version = SCHEMA_VERSION
	campaign_unlocks = {DEFAULT_UNLOCK_LEVEL: true}
	completed_levels = {}
	modified_results = {}
	discovered_secrets = {}
	modified_runs_flag = false
	unlocked_cosmetics.clear()
	unlocked_cheats.clear()


func is_level_unlocked(level_id: String) -> bool:
	return bool(campaign_unlocks.get(level_id, false))


func is_level_completed(level_id: String) -> bool:
	return completed_levels.has(level_id) and not (completed_levels[level_id] as Dictionary).is_empty()


func best_result(level_id: String, difficulty_id: String) -> Dictionary:
	if not completed_levels.has(level_id):
		return {}
	var per_difficulty: Dictionary = completed_levels[level_id]
	return per_difficulty.get(difficulty_id, {})


func unlock_level(level_id: String) -> void:
	campaign_unlocks[level_id] = true


func mark_secret(level_id: String, secret_id: String) -> void:
	var existing: Array = discovered_secrets.get(level_id, [])
	if not existing.has(secret_id):
		existing.append(secret_id)
	discovered_secrets[level_id] = existing


static func _is_better_result(candidate: Dictionary, existing: Dictionary) -> bool:
	if existing.is_empty():
		return true
	var candidate_score: float = float(candidate.get("score", 0.0))
	var existing_score: float = float(existing.get("score", 0.0))
	if candidate_score > existing_score:
		return true
	if candidate_score < existing_score:
		return false
	var candidate_time: float = float(candidate.get("time_seconds", INF))
	var existing_time: float = float(existing.get("time_seconds", INF))
	if candidate_time < existing_time:
		return true
	if candidate_time > existing_time:
		return false
	return int(candidate.get("secrets_found", 0)) > int(existing.get("secrets_found", 0))


## Records a completed level. Best results are stored per difficulty; modified runs never
## overwrite best scores. Completing a level unlocks the next level in campaign_order.
func record_result(level_id: String, difficulty_id: String, result: Dictionary, campaign_order: Array[String], modified: bool = false) -> bool:
	if level_id.is_empty() or difficulty_id.is_empty():
		return false
	for secret_variant: Variant in result.get("discovered_secret_ids", []):
		mark_secret(level_id, String(secret_variant))
	var improved: bool = false
	if modified:
		modified_results[level_id] = result.duplicate(true)
		modified_runs_flag = true
	else:
		if not completed_levels.has(level_id):
			completed_levels[level_id] = {}
		var per_difficulty: Dictionary = completed_levels[level_id]
		var previous: Dictionary = per_difficulty.get(difficulty_id, {})
		var stored: Dictionary = result.duplicate(true)
		stored["level_id"] = level_id
		stored["difficulty_id"] = difficulty_id
		if _is_better_result(stored, previous):
			per_difficulty[difficulty_id] = stored
			improved = true
		completed_levels[level_id] = per_difficulty
	var index: int = campaign_order.find(level_id)
	if index >= 0 and index + 1 < campaign_order.size():
		campaign_unlocks[campaign_order[index + 1]] = true
	return improved


func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"campaign_unlocks": campaign_unlocks.duplicate(true),
		"completed_levels": completed_levels.duplicate(true),
		"modified_results": modified_results.duplicate(true),
		"discovered_secrets": discovered_secrets.duplicate(true),
		"modified_runs_flag": modified_runs_flag,
		"unlocked_cosmetics": unlocked_cosmetics.duplicate(),
		"unlocked_cheats": unlocked_cheats.duplicate(),
	}


func migrate_dict(data: Dictionary) -> Dictionary:
	var version: int = int(data.get("schema_version", 0))
	if version < 1 or version > SCHEMA_VERSION:
		return {}
	var migrated: Dictionary = data.duplicate(true)
	if version == 1:
		# v1 stored unlocked_levels as an array; v2 stores an explicit dictionary.
		if not migrated.has("campaign_unlocks") or typeof(migrated.get("campaign_unlocks")) != TYPE_DICTIONARY:
			var unlocks: Dictionary = {}
			var raw_unlocked: Variant = migrated.get("unlocked_levels", [])
			if typeof(raw_unlocked) == TYPE_ARRAY:
				for raw: Variant in (raw_unlocked as Array):
					unlocks[String(raw)] = true
			if unlocks.is_empty():
				unlocks[DEFAULT_UNLOCK_LEVEL] = true
			migrated["campaign_unlocks"] = unlocks
		for key: String in ["completed_levels", "modified_results", "discovered_secrets"]:
			if not migrated.has(key) or typeof(migrated.get(key)) != TYPE_DICTIONARY:
				migrated[key] = {}
		if not migrated.has("modified_runs_flag"):
			migrated["modified_runs_flag"] = false
		if not migrated.has("unlocked_cosmetics") or typeof(migrated.get("unlocked_cosmetics")) != TYPE_ARRAY:
			migrated["unlocked_cosmetics"] = []
		if not migrated.has("unlocked_cheats") or typeof(migrated.get("unlocked_cheats")) != TYPE_ARRAY:
			migrated["unlocked_cheats"] = []
		migrated["schema_version"] = 2
	return migrated


func from_dict(data: Dictionary) -> bool:
	var migrated: Dictionary = migrate_dict(data)
	if migrated.is_empty():
		return false
	schema_version = SCHEMA_VERSION
	campaign_unlocks = {}
	var raw_unlocks: Variant = migrated.get("campaign_unlocks", {})
	if typeof(raw_unlocks) == TYPE_DICTIONARY:
		for key: Variant in (raw_unlocks as Dictionary).keys():
			campaign_unlocks[String(key)] = bool((raw_unlocks as Dictionary)[key])
	if not bool(campaign_unlocks.get(DEFAULT_UNLOCK_LEVEL, false)):
		campaign_unlocks[DEFAULT_UNLOCK_LEVEL] = true
	completed_levels = _sanitize_nested_dict(migrated.get("completed_levels", {}))
	modified_results = _sanitize_nested_dict(migrated.get("modified_results", {}))
	discovered_secrets = {}
	var raw_secrets: Variant = migrated.get("discovered_secrets", {})
	if typeof(raw_secrets) == TYPE_DICTIONARY:
		for key: Variant in (raw_secrets as Dictionary).keys():
			var ids: Array = []
			var raw_ids: Variant = (raw_secrets as Dictionary)[key]
			if typeof(raw_ids) == TYPE_ARRAY:
				for id_variant: Variant in (raw_ids as Array):
					ids.append(String(id_variant))
			discovered_secrets[String(key)] = ids
	modified_runs_flag = bool(migrated.get("modified_runs_flag", false))
	unlocked_cosmetics.clear()
	var raw_cosmetics: Variant = migrated.get("unlocked_cosmetics", [])
	if typeof(raw_cosmetics) == TYPE_ARRAY:
		for item: Variant in (raw_cosmetics as Array):
			unlocked_cosmetics.append(String(item))
	unlocked_cheats.clear()
	var raw_cheats: Variant = migrated.get("unlocked_cheats", [])
	if typeof(raw_cheats) == TYPE_ARRAY:
		for item: Variant in (raw_cheats as Array):
			unlocked_cheats.append(String(item))
	return true


static func _sanitize_nested_dict(raw: Variant) -> Dictionary:
	var result: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return result
	for level_key: Variant in (raw as Dictionary).keys():
		var inner: Variant = (raw as Dictionary)[level_key]
		if typeof(inner) == TYPE_DICTIONARY:
			result[String(level_key)] = (inner as Dictionary).duplicate(true)
	return result


func save_to_file(path: String = DEFAULT_PATH) -> bool:
	last_save_error = ""
	var temp_path: String = path + ".tmp"
	var backup_path: String = path + BACKUP_SUFFIX
	var temp_file := FileAccess.open(temp_path, FileAccess.WRITE)
	if temp_file == null:
		last_save_error = "cannot open temp save file: %s" % temp_path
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
			last_save_error = "cannot rotate save backup (error %d)" % backup_error
			return false
	var move_error: Error = DirAccess.rename_absolute(global_temp, global_path)
	if move_error != OK:
		last_save_error = "cannot commit save file (error %d)" % move_error
		return false
	return true


func load_from_file(path: String = DEFAULT_PATH) -> bool:
	last_load_message = ""
	var main_data: Variant = _read_json(path)
	if typeof(main_data) == TYPE_DICTIONARY and from_dict(main_data as Dictionary):
		return true
	var backup_data: Variant = _read_json(path + BACKUP_SUFFIX)
	if typeof(backup_data) == TYPE_DICTIONARY and from_dict(backup_data as Dictionary):
		last_load_message = "UI_SAVE_RESTORED_BACKUP"
		return true
	reset_profile()
	if FileAccess.file_exists(path):
		last_load_message = "UI_SAVE_CORRUPT_CLEAN"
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
