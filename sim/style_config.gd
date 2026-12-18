class_name StyleConfig
extends RefCounted
## Data-driven style meter configuration (docs/GAME_SPEC.md Section 7 and 16).
## Ranks are ordered by ascending min_points.

const DEFAULT_PATH: String = "res://data/style.json"

var schema_version: int = 0
var ranks: Array[Dictionary] = []
var events: Dictionary = {}
var decay_delay: float = 0.0
var decay_rate: float = 0.0
var grades: Array[Dictionary] = []
var errors: PackedStringArray = []


static func load_from_file(path: String = DEFAULT_PATH) -> StyleConfig:
	var config := StyleConfig.new()
	if not FileAccess.file_exists(path):
		config.errors.append("style config missing: %s" % path)
		return config
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		config.errors.append("cannot open style config: %s" % path)
		return config
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		config.errors.append("style config is not a JSON object")
		return config
	config._parse(parsed as Dictionary)
	config._validate()
	return config


func _parse(data: Dictionary) -> void:
	schema_version = int(data.get("schema_version", 0))
	var raw_ranks: Variant = data.get("ranks", [])
	if typeof(raw_ranks) == TYPE_ARRAY:
		for raw: Variant in raw_ranks:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var entry: Dictionary = raw
			ranks.append({
				"id": String(entry.get("id", "")),
				"label_key": String(entry.get("label_key", "")),
				"min_points": float(entry.get("min_points", 0.0)),
				"max_points": float(entry.get("max_points", 0.0)),
				"multiplier": float(entry.get("multiplier", 1.0)),
				"dash_recharge_bonus": float(entry.get("dash_recharge_bonus", 0.0)),
				"ammo_drop_bonus": float(entry.get("ammo_drop_bonus", 0.0)),
				"health_drop_bonus": float(entry.get("health_drop_bonus", 0.0)),
			})
	var raw_events: Variant = data.get("events", {})
	if typeof(raw_events) == TYPE_DICTIONARY:
		var event_source: Dictionary = raw_events
		for key: Variant in event_source.keys():
			events[String(key)] = float(event_source[key])
	decay_delay = float(data.get("decay_delay", 0.0))
	decay_rate = float(data.get("decay_rate", 0.0))
	var raw_grades: Variant = data.get("grades", [])
	if typeof(raw_grades) == TYPE_ARRAY:
		for raw: Variant in raw_grades:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var grade: Dictionary = raw
			grades.append({
				"id": String(grade.get("id", "")),
				"label_key": String(grade.get("label_key", "")),
				"min_score": float(grade.get("min_score", 0.0)),
			})


func _validate() -> void:
	if schema_version != 1:
		errors.append("unsupported style schema_version: %d" % schema_version)
	if ranks.is_empty():
		errors.append("style config has no ranks")
		return
	var seen_ids: Dictionary = {}
	var expected_min: float = 0.0
	for index: int in ranks.size():
		var rank: Dictionary = ranks[index]
		var rank_id: String = String(rank.get("id", ""))
		if rank_id.is_empty() or seen_ids.has(rank_id):
			errors.append("style rank id missing or duplicated: %s" % rank_id)
		seen_ids[rank_id] = true
		if String(rank.get("label_key", "")).is_empty():
			errors.append("style rank %s missing label_key" % rank_id)
		var min_points: float = float(rank.get("min_points", 0.0))
		var max_points: float = float(rank.get("max_points", 0.0))
		if index == 0 and min_points != 0.0:
			errors.append("first style rank must start at 0 points")
		if min_points != expected_min:
			errors.append("style rank %s does not start at %s" % [rank_id, str(expected_min)])
		if max_points < min_points:
			errors.append("style rank %s max_points must be >= min_points" % rank_id)
		expected_min = max_points + 1.0
		if float(rank.get("multiplier", 0.0)) <= 0.0:
			errors.append("style rank %s multiplier must be > 0" % rank_id)
	var required_events: PackedStringArray = [
		"kill_base", "parry", "reflected_kill_bonus", "airborne_kill_multiplier",
		"weapon_variety_multiplier", "repeat_weapon_penalty", "repeat_weapon_floor",
		"multi_kill_window", "multi_kill_base", "damage_penalty", "damage_decay_pause",
	]
	for key: String in required_events:
		if not events.has(key):
			errors.append("style events missing key: %s" % key)
	if decay_delay < 0.0 or decay_rate <= 0.0:
		errors.append("style decay_delay must be >= 0 and decay_rate > 0")
	if grades.is_empty():
		errors.append("style config has no grade thresholds")
	else:
		var previous: float = INF
		for grade: Dictionary in grades:
			var min_score: float = float(grade.get("min_score", 0.0))
			if min_score >= previous:
				errors.append("style grades must be ordered by descending min_score")
			previous = min_score
			if String(grade.get("id", "")).is_empty() or String(grade.get("label_key", "")).is_empty():
				errors.append("style grade missing id or label_key")


func event_value(key: String) -> float:
	return float(events.get(key, 0.0))


func rank_for_points(points: float) -> Dictionary:
	if ranks.is_empty():
		return {}
	for rank: Dictionary in ranks:
		if points >= float(rank.get("min_points", 0.0)) and points <= float(rank.get("max_points", 0.0)):
			return rank
	return ranks[ranks.size() - 1]


func rank_index_for_points(points: float) -> int:
	for index: int in ranks.size():
		var rank: Dictionary = ranks[index]
		if points >= float(rank.get("min_points", 0.0)) and points <= float(rank.get("max_points", 0.0)):
			return index
	return ranks.size() - 1


func next_rank(points: float) -> Dictionary:
	var index: int = rank_index_for_points(points)
	if index + 1 >= ranks.size():
		return {}
	return ranks[index + 1]


func grade_for_score(score: float) -> Dictionary:
	for grade: Dictionary in grades:
		if score >= float(grade.get("min_score", 0.0)):
			return grade
	return grades[grades.size() - 1] if not grades.is_empty() else {}
