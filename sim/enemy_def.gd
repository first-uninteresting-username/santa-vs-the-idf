class_name EnemyDef
extends RefCounted
## Data-driven enemy and boss definition (docs/GAME_SPEC.md Sections 9 and 16).

const DEFAULT_PATH: String = "res://data/enemies.json"
const ATTACK_TYPES: PackedStringArray = [
	"burst_projectile", "shield_bash", "slow_orb", "mortar_shell",
	"pounce", "aura", "boss_negasanta", "boss_irondome", "boss_orbitallance",
]

var id: String = ""
var name_key: String = ""
var is_boss: bool = false
var boss_level_id: String = ""
var act: int = 0

var health: float = 100.0
var shield: float = 0.0
var move_speed: float = 3.0
var radius: float = 0.5
var height: float = 1.8
var flying: bool = false
var min_altitude: float = 0.0
var max_altitude: float = 0.0

var preferred_range_min: float = 4.0
var preferred_range_max: float = 12.0
var attack_type: String = ""
var attack_damage: float = 0.0
var burst_count: int = 1
var burst_interval: float = 0.14
var attack_radius: float = 1.0
var pounce_speed: float = 0.0
var pounce_range: float = 0.0
var attack_cooldown: float = 2.0
var telegraph_time: float = 0.5
var attack_range: float = 20.0
var projectile_speed: float = 0.0
var projectile_radius: float = 0.0
var recovery_time: float = 0.6
var aura_radius: float = 0.0
var aura_damage_multiplier: float = 1.0

# Boss-specific fields
var shockwave_damage: float = 0.0
var beam_damage: float = 0.0
var vent_expose_time: float = 0.0
var summon_enemy: String = ""
var summon_count: int = 0
var turret_enemy: String = ""
var turret_count: int = 0
var armor_plates: int = 0
var armor_plate_health: float = 0.0
var phase_thresholds: Array[float] = []
var transition_time: float = 0.0
var weak_point_multiplier: float = 1.0
var music_id: String = ""

# Shared
var stagger_threshold: float = 0.0
var stagger_cooldown: float = 0.0
var style_kill_factor: float = 1.0
var drops: Dictionary = {"ammo": 0.25, "health": 0.15, "armor": 0.05}
var errors: PackedStringArray = []


static func load_all(path: String = DEFAULT_PATH) -> Array[EnemyDef]:
	var result: Array[EnemyDef] = []
	if not FileAccess.file_exists(path):
		var missing := EnemyDef.new()
		missing.errors.append("enemy data missing: %s" % path)
		result.append(missing)
		return result
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		var unreadable := EnemyDef.new()
		unreadable.errors.append("cannot open enemy data: %s" % path)
		result.append(unreadable)
		return result
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		var invalid := EnemyDef.new()
		invalid.errors.append("enemy data is not a JSON object")
		result.append(invalid)
		return result
	var root: Dictionary = parsed
	if int(root.get("schema_version", 0)) != 1:
		var bad_version := EnemyDef.new()
		bad_version.errors.append("unsupported enemy schema_version")
		result.append(bad_version)
		return result
	var seen: Dictionary = {}
	for collection_key: String in ["enemies", "bosses"]:
		var raw_list: Variant = root.get(collection_key, [])
		if typeof(raw_list) != TYPE_ARRAY:
			var entry_error := EnemyDef.new()
			entry_error.errors.append("%s must be an array" % collection_key)
			result.append(entry_error)
			continue
		for raw: Variant in raw_list:
			if typeof(raw) != TYPE_DICTIONARY:
				var bad_entry := EnemyDef.new()
				bad_entry.errors.append("%s entry is not an object" % collection_key)
				result.append(bad_entry)
				continue
			var def: EnemyDef = from_dict(raw as Dictionary, collection_key == "bosses")
			if not def.id.is_empty() and seen.has(def.id):
				def.errors.append("duplicate enemy id: %s" % def.id)
			seen[def.id] = true
			def.validate()
			result.append(def)
	return result


static func from_dict(data: Dictionary, p_is_boss: bool) -> EnemyDef:
	var def := EnemyDef.new()
	def.is_boss = p_is_boss
	def.id = String(data.get("id", ""))
	def.name_key = String(data.get("name_key", ""))
	def.boss_level_id = String(data.get("boss_level_id", ""))
	def.act = int(data.get("act", 0))
	def.health = float(data.get("health", 100.0))
	def.shield = float(data.get("shield", 0.0))
	def.move_speed = float(data.get("move_speed", 3.0))
	def.radius = float(data.get("radius", 0.5))
	def.height = float(data.get("height", 1.8))
	def.flying = bool(data.get("flying", false))
	def.min_altitude = float(data.get("min_altitude", 0.0))
	def.max_altitude = float(data.get("max_altitude", 0.0))
	def.preferred_range_min = float(data.get("preferred_range_min", 4.0))
	def.preferred_range_max = float(data.get("preferred_range_max", 12.0))
	def.attack_type = String(data.get("attack_type", ""))
	def.attack_damage = float(data.get("attack_damage", 0.0))
	def.burst_count = int(data.get("burst_count", 1))
	def.burst_interval = float(data.get("burst_interval", 0.14))
	def.attack_radius = float(data.get("attack_radius", 1.0))
	def.pounce_speed = float(data.get("pounce_speed", 0.0))
	def.pounce_range = float(data.get("pounce_range", 0.0))
	def.attack_cooldown = float(data.get("attack_cooldown", 2.0))
	def.telegraph_time = float(data.get("telegraph_time", 0.5))
	def.attack_range = float(data.get("attack_range", 20.0))
	def.projectile_speed = float(data.get("projectile_speed", 0.0))
	def.projectile_radius = float(data.get("projectile_radius", 0.0))
	def.recovery_time = float(data.get("recovery_time", 0.6))
	def.aura_radius = float(data.get("aura_radius", 0.0))
	def.aura_damage_multiplier = float(data.get("aura_damage_multiplier", 1.0))
	def.shockwave_damage = float(data.get("shockwave_damage", 0.0))
	def.beam_damage = float(data.get("beam_damage", 0.0))
	def.vent_expose_time = float(data.get("vent_expose_time", 0.0))
	def.summon_enemy = String(data.get("summon_enemy", ""))
	def.summon_count = int(data.get("summon_count", 0))
	def.turret_enemy = String(data.get("turret_enemy", ""))
	def.turret_count = int(data.get("turret_count", 0))
	def.armor_plates = int(data.get("armor_plates", 0))
	def.armor_plate_health = float(data.get("armor_plate_health", 0.0))
	def.phase_thresholds.clear()
	var raw_phases: Variant = data.get("phase_thresholds", [])
	if typeof(raw_phases) == TYPE_ARRAY:
		for value: Variant in raw_phases:
			def.phase_thresholds.append(float(value))
	def.transition_time = float(data.get("transition_time", 0.0))
	def.weak_point_multiplier = float(data.get("weak_point_multiplier", 1.0))
	def.music_id = String(data.get("music_id", ""))
	def.stagger_threshold = float(data.get("stagger_threshold", 0.0))
	def.stagger_cooldown = float(data.get("stagger_cooldown", 0.0))
	def.style_kill_factor = float(data.get("style_kill_factor", 1.0))
	var raw_drops: Variant = data.get("drops", {})
	if typeof(raw_drops) == TYPE_DICTIONARY:
		var drop_data: Dictionary = raw_drops
		def.drops = {
			"ammo": float(drop_data.get("ammo", 0.25)),
			"health": float(drop_data.get("health", 0.15)),
			"armor": float(drop_data.get("armor", 0.05)),
		}
	return def


func validate() -> void:
	if id.is_empty():
		errors.append("enemy id must not be empty")
	if name_key.is_empty():
		errors.append("enemy %s missing name_key" % id)
	if health <= 0.0:
		errors.append("enemy %s health must be > 0" % id)
	if radius <= 0.0 or height <= 0.0:
		errors.append("enemy %s radius and height must be > 0" % id)
	if not ATTACK_TYPES.has(attack_type):
		errors.append("enemy %s unknown attack_type: %s" % [id, attack_type])
	if telegraph_time < 0.35:
		errors.append("enemy %s telegraph_time must be >= 0.35 s" % id)
	if attack_cooldown <= 0.0:
		errors.append("enemy %s attack_cooldown must be > 0" % id)
	if preferred_range_max < preferred_range_min:
		errors.append("enemy %s preferred range is inverted" % id)
	if float(drops.get("ammo", 0.0)) < 0.0 or float(drops.get("health", 0.0)) < 0.0 or float(drops.get("armor", 0.0)) < 0.0:
		errors.append("enemy %s drop chances must be >= 0" % id)
	if style_kill_factor <= 0.0:
		errors.append("enemy %s style_kill_factor must be > 0" % id)
	if flying:
		if min_altitude <= 0.0 or max_altitude < min_altitude:
			errors.append("enemy %s flying altitude range is invalid" % id)
	if attack_type in ["burst_projectile", "slow_orb"]:
		if projectile_speed <= 0.0 or projectile_radius <= 0.0:
			errors.append("enemy %s projectile speed/radius must be > 0" % id)
		if attack_damage <= 0.0:
			errors.append("enemy %s attack_damage must be > 0" % id)
	elif attack_type == "shield_bash":
		if attack_damage <= 0.0 or attack_radius <= 0.0:
			errors.append("enemy %s shield bash damage/radius must be > 0" % id)
	elif attack_type == "mortar_shell":
		if attack_damage <= 0.0 or attack_radius <= 0.0:
			errors.append("enemy %s mortar damage/radius must be > 0" % id)
	elif attack_type == "pounce":
		if attack_damage <= 0.0 or pounce_speed <= 0.0 or pounce_range <= 0.0:
			errors.append("enemy %s pounce parameters invalid" % id)
	elif attack_type == "aura":
		if aura_radius <= 0.0 or aura_damage_multiplier <= 0.0 or aura_damage_multiplier > 1.0:
			errors.append("enemy %s aura parameters invalid" % id)
	if is_boss:
		if boss_level_id.is_empty():
			errors.append("boss %s missing boss_level_id" % id)
		if phase_thresholds.size() < 2:
			errors.append("boss %s needs at least two phases" % id)
		else:
			var previous: float = 1.01
			for threshold: float in phase_thresholds:
				if threshold <= 0.0 or threshold > 1.0 or threshold >= previous:
					errors.append("boss %s phase_thresholds must be descending values in (0, 1]" % id)
				previous = threshold
			if phase_thresholds[0] != 1.0:
				errors.append("boss %s first phase threshold must be 1.0" % id)
		if transition_time < 0.0 or transition_time > 3.0:
			errors.append("boss %s transition_time must be within [0, 3] seconds" % id)
		if weak_point_multiplier <= 0.0:
			errors.append("boss %s weak_point_multiplier must be > 0" % id)
		if music_id.is_empty():
			errors.append("boss %s missing music_id" % id)
	else:
		if phase_thresholds.size() > 0:
			errors.append("non-boss enemy %s must not define phase_thresholds" % id)


func phase_count() -> int:
	return maxi(phase_thresholds.size(), 1)


func phase_for_health_fraction(fraction: float) -> int:
	if phase_thresholds.is_empty():
		return 0
	var phase: int = 0
	for index: int in phase_thresholds.size():
		if fraction <= phase_thresholds[index] + 0.000001:
			phase = index
	return phase
