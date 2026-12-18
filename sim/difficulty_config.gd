class_name DifficultyConfig
extends RefCounted
## Data-driven difficulty modifiers (docs/GAME_SPEC.md Section 11.1 and 16).
## Difficulty changes enemy pressure only; parry timing, telegraphs, and style thresholds are unchanged.

const DEFAULT_PATH: String = "res://data/difficulties.json"

var schema_version: int = 0
var difficulties: Array[Dictionary] = []
var _by_id: Dictionary = {}
var errors: PackedStringArray = []


static func load_all(path: String = DEFAULT_PATH) -> DifficultyConfig:
	var config := DifficultyConfig.new()
	if not FileAccess.file_exists(path):
		config.errors.append("difficulty data missing: %s" % path)
		return config
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		config.errors.append("cannot open difficulty data: %s" % path)
		return config
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		config.errors.append("difficulty data is not a JSON object")
		return config
	var data: Dictionary = parsed
	config.schema_version = int(data.get("schema_version", 0))
	var raw_list: Variant = data.get("difficulties", [])
	if typeof(raw_list) == TYPE_ARRAY:
		for raw: Variant in raw_list:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var entry: Dictionary = raw
			var config_entry: Dictionary = {
				"id": String(entry.get("id", "")),
				"label_key": String(entry.get("label_key", "")),
				"incoming_damage_multiplier": float(entry.get("incoming_damage_multiplier", 1.0)),
				"enemy_fire_rate_multiplier": float(entry.get("enemy_fire_rate_multiplier", 1.0)),
				"enemy_health_multiplier": float(entry.get("enemy_health_multiplier", 1.0)),
				"attack_budget_ranged": int(entry.get("attack_budget_ranged", 2)),
				"attack_budget_melee": int(entry.get("attack_budget_melee", 2)),
				"drop_chance_multiplier": float(entry.get("drop_chance_multiplier", 1.0)),
			}
			config.difficulties.append(config_entry)
			config._by_id[String(config_entry["id"])] = config_entry
	config._validate()
	return config


func _validate() -> void:
	if schema_version != 1:
		errors.append("unsupported difficulty schema_version: %d" % schema_version)
	if difficulties.size() != 4:
		errors.append("expected exactly 4 difficulty modes, got %d" % difficulties.size())
	var seen: Dictionary = {}
	for entry: Dictionary in difficulties:
		var id: String = String(entry.get("id", ""))
		if id.is_empty() or seen.has(id):
			errors.append("difficulty id missing or duplicated: %s" % id)
		seen[id] = true
		if String(entry.get("label_key", "")).is_empty():
			errors.append("difficulty %s missing label_key" % id)
		if float(entry.get("incoming_damage_multiplier", 0.0)) <= 0.0:
			errors.append("difficulty %s incoming_damage_multiplier must be > 0" % id)
		if float(entry.get("enemy_fire_rate_multiplier", 0.0)) <= 0.0:
			errors.append("difficulty %s enemy_fire_rate_multiplier must be > 0" % id)
		if float(entry.get("enemy_health_multiplier", 0.0)) <= 0.0:
			errors.append("difficulty %s enemy_health_multiplier must be > 0" % id)
		if int(entry.get("attack_budget_ranged", 0)) < 1 or int(entry.get("attack_budget_melee", 0)) < 1:
			errors.append("difficulty %s attack budgets must be >= 1" % id)
		if float(entry.get("drop_chance_multiplier", 0.0)) <= 0.0:
			errors.append("difficulty %s drop_chance_multiplier must be > 0" % id)
	for required: String in ["easy", "normal", "hard", "nightmare"]:
		if not seen.has(required):
			errors.append("missing required difficulty: %s" % required)


func get_difficulty(id: String) -> Dictionary:
	if _by_id.has(id):
		return _by_id[id]
	return _by_id.get("normal", difficulties[0] if not difficulties.is_empty() else {})
