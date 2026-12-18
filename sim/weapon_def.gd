class_name WeaponDef
extends RefCounted
## Data-driven weapon definition (docs/GAME_SPEC.md Section 6 and 16).
## Attack dictionaries contain the complete primary or alternate fire specification.

const DEFAULT_PATH: String = "res://data/weapons.json"
const ATTACK_TYPES: PackedStringArray = ["hitscan", "projectile", "charge_hitscan"]

var id: String = ""
var slot: int = 0
var name_key: String = ""
var role_key: String = ""
var unlock_level: String = ""
var max_reserve: int = 0
var min_reserve: int = 0
var style_factor: float = 1.0
var color: Color = Color.WHITE
var primary: Dictionary = {}
var alternate: Dictionary = {}
var errors: PackedStringArray = []


static func load_all(path: String = DEFAULT_PATH) -> Array[WeaponDef]:
	var result: Array[WeaponDef] = []
	if not FileAccess.file_exists(path):
		var missing := WeaponDef.new()
		missing.errors.append("weapon data missing: %s" % path)
		result.append(missing)
		return result
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		var unreadable := WeaponDef.new()
		unreadable.errors.append("cannot open weapon data: %s" % path)
		result.append(unreadable)
		return result
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		var invalid := WeaponDef.new()
		invalid.errors.append("weapon data is not a JSON object: %s" % path)
		result.append(invalid)
		return result
	var root: Dictionary = parsed
	if int(root.get("schema_version", 0)) != 1:
		var bad_version := WeaponDef.new()
		bad_version.errors.append("unsupported weapon schema_version")
		result.append(bad_version)
		return result
	var raw_weapons: Variant = root.get("weapons", [])
	if typeof(raw_weapons) != TYPE_ARRAY:
		var bad_array := WeaponDef.new()
		bad_array.errors.append("weapons must be an array")
		result.append(bad_array)
		return result
	var seen: Dictionary = {}
	for raw: Variant in raw_weapons:
		if typeof(raw) != TYPE_DICTIONARY:
			var entry_error := WeaponDef.new()
			entry_error.errors.append("weapon entry is not an object")
			result.append(entry_error)
			continue
		var def: WeaponDef = from_dict(raw as Dictionary)
		if not def.id.is_empty() and seen.has(def.id):
			def.errors.append("duplicate weapon id: %s" % def.id)
		seen[def.id] = true
		def.validate()
		result.append(def)
	return result


static func from_dict(data: Dictionary) -> WeaponDef:
	var def := WeaponDef.new()
	def.id = String(data.get("id", ""))
	def.slot = int(data.get("slot", 0))
	def.name_key = String(data.get("name_key", ""))
	def.role_key = String(data.get("role_key", ""))
	def.unlock_level = String(data.get("unlock_level", ""))
	def.max_reserve = int(data.get("max_reserve", 0))
	def.min_reserve = int(data.get("min_reserve", 0))
	def.style_factor = float(data.get("style_factor", 1.0))
	def.color = Color.from_string(String(data.get("color", "#ffffff")), Color.WHITE)
	def.primary = _parse_attack(data.get("primary", {}))
	def.alternate = _parse_attack(data.get("alternate", {}))
	return def


static func _parse_attack(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var source: Dictionary = raw
	var attack: Dictionary = {}
	for key: Variant in source.keys():
		var value: Variant = source[key]
		if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
			attack[String(key)] = float(value)
		elif typeof(value) == TYPE_BOOL:
			attack[String(key)] = bool(value)
		elif typeof(value) == TYPE_STRING or typeof(value) == TYPE_STRING_NAME:
			attack[String(key)] = String(value)
		else:
			attack[String(key)] = value
	attack["type"] = String(attack.get("type", ""))
	attack["damage"] = float(attack.get("damage", 0.0))
	attack["pellets"] = int(attack.get("pellets", 1))
	attack["spread_deg"] = float(attack.get("spread_deg", 0.0))
	attack["fire_interval"] = float(attack.get("fire_interval", 0.0))
	attack["ammo_cost"] = int(attack.get("ammo_cost", 1))
	attack["auto"] = bool(attack.get("auto", false))
	attack["range"] = float(attack.get("range", 60.0))
	return attack


func validate() -> void:
	if id.is_empty():
		errors.append("weapon id must not be empty")
	if slot < 1 or slot > 4:
		errors.append("weapon %s slot must be 1..4" % id)
	if name_key.is_empty() or role_key.is_empty():
		errors.append("weapon %s is missing name_key or role_key" % id)
	if max_reserve <= 0:
		errors.append("weapon %s max_reserve must be > 0" % id)
	if min_reserve < 0 or min_reserve > max_reserve:
		errors.append("weapon %s min_reserve must be within [0, max_reserve]" % id)
	if style_factor <= 0.0:
		errors.append("weapon %s style_factor must be > 0" % id)
	if unlock_level.is_empty():
		errors.append("weapon %s unlock_level must not be empty" % id)
	_validate_attack("primary", primary)
	_validate_attack("alternate", alternate)


func _validate_attack(label: String, attack: Dictionary) -> void:
	if attack.is_empty():
		errors.append("weapon %s has no %s attack" % [id, label])
		return
	var attack_type: String = String(attack.get("type", ""))
	if not ATTACK_TYPES.has(attack_type):
		errors.append("weapon %s %s has unknown type: %s" % [id, label, attack_type])
	if float(attack.get("fire_interval", 0.0)) <= 0.0:
		errors.append("weapon %s %s fire_interval must be > 0" % [id, label])
	if int(attack.get("ammo_cost", 0)) < 1:
		errors.append("weapon %s %s ammo_cost must be >= 1" % [id, label])
	if attack_type == "charge_hitscan" and float(attack.get("charge_time", 0.0)) <= 0.0:
		errors.append("weapon %s %s charge_time must be > 0" % [id, label])
	if attack_type != "charge_hitscan" and float(attack.get("damage", 0.0)) < 0.0:
		errors.append("weapon %s %s damage must be >= 0" % [id, label])
	if int(attack.get("pellets", 1)) < 1:
		errors.append("weapon %s %s pellets must be >= 1" % [id, label])
	if float(attack.get("spread_deg", 0.0)) < 0.0:
		errors.append("weapon %s %s spread_deg must be >= 0" % [id, label])
	if float(attack.get("damage", 0.0)) <= 0.0 and float(attack.get("splash_damage", 0.0)) <= 0.0 and int(attack.get("cluster_count", 0)) <= 0:
		errors.append("weapon %s %s must deal damage, splash damage, or cluster damage" % [id, label])
	if attack_type == "projectile":
		if float(attack.get("projectile_speed", 0.0)) <= 0.0:
			errors.append("weapon %s %s projectile_speed must be > 0" % [id, label])
		var cluster_count: int = int(attack.get("cluster_count", 0))
		if cluster_count > 0:
			if float(attack.get("cluster_radius", 0.0)) <= 0.0 or float(attack.get("cluster_damage", 0.0)) <= 0.0:
				errors.append("weapon %s %s cluster_radius/cluster_damage must be > 0" % [id, label])
		else:
			if float(attack.get("splash_radius", 0.0)) <= 0.0:
				errors.append("weapon %s %s splash_radius must be > 0" % [id, label])
			var outer: float = float(attack.get("splash_radius", 0.0))
			var inner: float = float(attack.get("inner_radius", 0.0))
			if inner < 0.0 or inner > outer:
				errors.append("weapon %s %s inner_radius must be within [0, splash_radius]" % [id, label])


func attack(label: String) -> Dictionary:
	return primary if label == "primary" else alternate
