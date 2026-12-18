class_name AssetRegistry
extends RefCounted
## Loads all data-driven definitions at startup and validates every cross-reference
## (docs/GAME_SPEC.md Section 16). Missing or conflicting data produces explicit errors.

const WEAPONS_PATH: String = "res://data/weapons.json"
const ENEMIES_PATH: String = "res://data/enemies.json"
const STYLE_PATH: String = "res://data/style.json"
const DIFFICULTIES_PATH: String = "res://data/difficulties.json"
const CAMPAIGN_PATH: String = "res://data/campaign.json"
const MUSIC_PATH: String = "res://data/music_manifest.json"
const EXTRA_LEVEL_FILES: PackedStringArray = [
	"res://data/levels/m2_arena.json",
	"res://data/levels/mode_workshop_rush.json",
	"res://data/levels/mode_boss_rush.json",
]

const CAMPAIGN_LEVEL_IDS: PackedStringArray = [
	"LVL-1-1", "LVL-1-2", "LVL-1-3", "LVL-2-1", "LVL-2-2", "LVL-3-1", "LVL-3-2",
]
const EXPECTED_TRACK_IDS: PackedStringArray = [
	"main_menu", "claus", "third_party", "negasanta_atnas",
	"great_ally", "iron_dome", "idf_theme", "orbital_lance_bossfight",
]
const SENSITIVE_TRACK_MARKER: String = "Jewist"
const EXCLUDED_VIDEO_IDS: PackedStringArray = ["yJ1tGyhjjOo"]
const EXCLUDED_TERMS: PackedStringArray = ["QYLTYR", "building bullshit"]

var weapons: Array[WeaponDef] = []
var weapon_by_id: Dictionary = {}
var enemies: Array[EnemyDef] = []
var enemy_by_id: Dictionary = {}
var style: StyleConfig = null
var difficulties: DifficultyConfig = null
var levels: Array[LevelDef] = []
var level_by_id: Dictionary = {}
var campaign_data: Dictionary = {}
var campaign_level_ids: Array[String] = []
var music_manifest: Dictionary = {}
var track_by_id: Dictionary = {}
var errors: PackedStringArray = []


static func load_default() -> AssetRegistry:
	var registry := AssetRegistry.new()
	registry._load_all()
	return registry


func is_valid() -> bool:
	return errors.is_empty()


func _load_all() -> void:
	weapons = WeaponDef.load_all(WEAPONS_PATH)
	for weapon: WeaponDef in weapons:
		for error: String in weapon.errors:
			errors.append("weapon: %s" % error)
		if not weapon.id.is_empty():
			if weapon_by_id.has(weapon.id):
				errors.append("duplicate weapon id: %s" % weapon.id)
			weapon_by_id[weapon.id] = weapon

	enemies = EnemyDef.load_all(ENEMIES_PATH)
	for enemy: EnemyDef in enemies:
		for error: String in enemy.errors:
			errors.append("enemy: %s" % error)
		if not enemy.id.is_empty():
			if enemy_by_id.has(enemy.id):
				errors.append("duplicate enemy id: %s" % enemy.id)
			enemy_by_id[enemy.id] = enemy

	style = StyleConfig.load_from_file(STYLE_PATH)
	for error: String in style.errors:
		errors.append("style: %s" % error)

	difficulties = DifficultyConfig.load_all(DIFFICULTIES_PATH)
	for error: String in difficulties.errors:
		errors.append("difficulty: %s" % error)

	_load_music_manifest()
	_load_campaign_and_levels()
	_validate_cross_references()
	_validate_sensitive_title_rules()


func _load_music_manifest() -> void:
	if not FileAccess.file_exists(MUSIC_PATH):
		errors.append("music manifest missing: %s" % MUSIC_PATH)
		return
	var file := FileAccess.open(MUSIC_PATH, FileAccess.READ)
	if file == null:
		errors.append("cannot open music manifest: %s" % MUSIC_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("music manifest is not a JSON object")
		return
	music_manifest = parsed as Dictionary
	if int(music_manifest.get("schema_version", 0)) != 1:
		errors.append("unsupported music manifest schema_version")
	var raw_tracks: Variant = music_manifest.get("tracks", [])
	if typeof(raw_tracks) != TYPE_ARRAY:
		errors.append("music manifest tracks must be an array")
		return
	var tracks: Array = raw_tracks
	if tracks.size() != 8:
		errors.append("music manifest must contain exactly 8 tracks, got %d" % tracks.size())
	for raw: Variant in tracks:
		if typeof(raw) != TYPE_DICTIONARY:
			errors.append("music track entry is not an object")
			continue
		var track: Dictionary = raw
		var track_id: String = String(track.get("id", ""))
		if track_id.is_empty():
			errors.append("music track id must not be empty")
			continue
		if track_by_id.has(track_id):
			errors.append("duplicate music track id: %s" % track_id)
		track_by_id[track_id] = track
		_validate_track(track)
	for expected_id: String in EXPECTED_TRACK_IDS:
		if not track_by_id.has(expected_id):
			errors.append("missing required music track: %s" % expected_id)
	var raw_tracks_order: Array = tracks
	var manifest_titles: Dictionary = {}
	for raw: Variant in raw_tracks_order:
		if typeof(raw) == TYPE_DICTIONARY:
			manifest_titles[String((raw as Dictionary).get("exact_original_title", ""))] = true
	# Validate the cleared titles against the license record.
	var license_text: String = _read_text("res://docs/ASSET_LICENSES.md")
	if license_text.is_empty():
		errors.append("license record docs/ASSET_LICENSES.md is missing or empty")
	else:
		for title_variant: Variant in manifest_titles.keys():
			var title: String = String(title_variant)
			if not license_text.contains(title):
				errors.append("music track title is not recorded in license log: %s" % title)


func _validate_track(track: Dictionary) -> void:
	var track_id: String = String(track.get("id", ""))
	var exact_title: String = String(track.get("exact_original_title", ""))
	var in_game_label: String = String(track.get("in_game_label", ""))
	var filename_slug: String = String(track.get("filename_slug", ""))
	if exact_title.is_empty():
		errors.append("music track %s missing exact_original_title" % track_id)
	if in_game_label.is_empty():
		errors.append("music track %s missing in_game_label" % track_id)
	if filename_slug.is_empty():
		errors.append("music track %s missing filename_slug" % track_id)
	if String(track.get("video_id", "")).is_empty():
		errors.append("music track %s missing video_id" % track_id)
	for field: String in [
		"source_url", "artist_credit", "spdx", "license_evidence_quote", "review_date",
		"allowed_uses", "attribution_text", "audio_master_source",
		"edits", "preload_group",
	]:
		if not track.has(field) or String(track.get(field, "")).is_empty():
			errors.append("music track %s missing required metadata field: %s" % [track_id, field])
	if not track.has("checksum") or not track.has("audio_file"):
		errors.append("music track %s missing checksum or audio_file metadata" % track_id)
	else:
		var audio_file: String = String(track.get("audio_file", ""))
		if not audio_file.is_empty():
			if not String(track.get("checksum", "")).begins_with("sha256:"):
				errors.append("music track %s checksum must be a sha256 digest" % track_id)
			if not ResourceLoader.exists(audio_file):
				errors.append("music track %s audio file missing: %s" % [track_id, audio_file])
	if String(track.get("spdx", "")) != "MIT":
		errors.append("music track %s must have SPDX MIT" % track_id)
	if String(track.get("artist_credit", "")) != "Raven Vector / TheRavenVector":
		errors.append("music track %s has wrong artist_credit" % track_id)
	if String(track.get("license_evidence_quote", "")) != "Free to use under MIT License" and not String(track.get("license_evidence_quote", "")).begins_with("Free to use under MIT License"):
		errors.append("music track %s missing MIT license evidence quote" % track_id)
	if not track.has("loop_start") or not track.has("loop_end") or not track.has("gain_db"):
		errors.append("music track %s missing loop/gain metadata" % track_id)
	else:
		var loop_start: float = float(track.get("loop_start", -1.0))
		var loop_end: float = float(track.get("loop_end", -1.0))
		if loop_start < 0.0 or loop_end <= loop_start:
			errors.append("music track %s has invalid loop points" % track_id)
		if float(track.get("gain_db", 0.0)) < -24.0 or float(track.get("gain_db", 0.0)) > 12.0:
			errors.append("music track %s has out-of-range gain_db" % track_id)
	if not track.has("stems") or typeof(track.get("stems", [])) != TYPE_ARRAY:
		errors.append("music track %s missing stems list" % track_id)
	if String(track.get("video_id", "")) in EXCLUDED_VIDEO_IDS:
		errors.append("music track %s references an excluded upload" % track_id)
	for term: String in ["QYLTYR", "building bullshit"]:
		if exact_title.to_lower().contains(term.to_lower()):
			errors.append("music track %s references an excluded upload" % track_id)
	if track_id == "orbital_lance_bossfight" and filename_slug == "orbital_lance":
		if exact_title.find(SENSITIVE_TRACK_MARKER) == -1:
			errors.append("sensitive-title track must preserve its exact original title in the manifest")
	if in_game_label.to_lower().contains(SENSITIVE_TRACK_MARKER.to_lower()):
		errors.append("sensitive original title is used as an in-game label")


func _load_campaign_and_levels() -> void:
	if not FileAccess.file_exists(CAMPAIGN_PATH):
		errors.append("campaign file missing: %s" % CAMPAIGN_PATH)
		return
	var file := FileAccess.open(CAMPAIGN_PATH, FileAccess.READ)
	if file == null:
		errors.append("cannot open campaign file: %s" % CAMPAIGN_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("campaign file is not a JSON object")
		return
	var root: Dictionary = parsed
	if int(root.get("schema_version", 0)) != 1:
		errors.append("unsupported campaign schema_version")
	var raw_campaign: Variant = root.get("campaign", {})
	if typeof(raw_campaign) != TYPE_DICTIONARY:
		errors.append("campaign data missing")
		return
	campaign_data = raw_campaign as Dictionary
	var level_files: Array[String] = []
	var raw_levels: Variant = campaign_data.get("levels", [])
	if typeof(raw_levels) != TYPE_ARRAY:
		errors.append("campaign levels must be an array")
		return
	for raw: Variant in raw_levels:
		if typeof(raw) != TYPE_DICTIONARY:
			errors.append("campaign level entry is not an object")
			continue
		var entry: Dictionary = raw
		var level_id: String = String(entry.get("id", ""))
		var path: String = String(entry.get("file", ""))
		if level_id.is_empty() or path.is_empty():
			errors.append("campaign level entry missing id or file")
			continue
		campaign_level_ids.append(level_id)
		if not level_files.has(path):
			level_files.append(path)
		var level := LevelDef.load_from_file(path)
		if level.id != level_id:
			errors.append("campaign level %s file declares id %s" % [level_id, level.id])
		level_by_id[level_id] = level
		levels.append(level)
	for extra_path: String in EXTRA_LEVEL_FILES:
		var extra_level := LevelDef.load_from_file(extra_path)
		if not extra_level.id.is_empty() and not level_by_id.has(extra_level.id):
			level_by_id[extra_level.id] = extra_level
			levels.append(extra_level)
	if campaign_level_ids.size() != 7:
		errors.append("campaign must contain exactly 7 levels, got %d" % campaign_level_ids.size())
	var seen_ids: Dictionary = {}
	for index: int in campaign_level_ids.size():
		var level_id: String = campaign_level_ids[index]
		if seen_ids.has(level_id):
			errors.append("duplicate campaign level id: %s" % level_id)
		seen_ids[level_id] = true
		if index < CAMPAIGN_LEVEL_IDS.size() and level_id != CAMPAIGN_LEVEL_IDS[index]:
			errors.append("campaign level order mismatch at %d: %s" % [index, level_id])
	for expected: String in CAMPAIGN_LEVEL_IDS:
		if not seen_ids.has(expected):
			errors.append("campaign missing required level: %s" % expected)
		if not level_by_id.has(expected):
			errors.append("campaign level definition missing: %s" % expected)


func _validate_cross_references() -> void:
	for weapon: WeaponDef in weapons:
		if not level_by_id.has(weapon.unlock_level):
			errors.append("weapon %s unlock_level does not resolve: %s" % [weapon.id, weapon.unlock_level])
	for level: LevelDef in levels:
		level.validate_references(enemy_by_id, track_by_id, weapon_by_id)
		for error: String in level.errors:
			if not errors.has("level %s: %s" % [level.id, error]):
				errors.append("level %s: %s" % [level.id, error])
	if music_manifest.has("tracks"):
		var raw_tracks: Variant = music_manifest.get("tracks", [])
		if typeof(raw_tracks) == TYPE_ARRAY:
			for raw: Variant in raw_tracks:
				if typeof(raw) == TYPE_DICTIONARY:
					_validate_track_references(raw as Dictionary)
	var raw_unlocks: Variant = campaign_data.get("weapon_unlocks", {})
	if typeof(raw_unlocks) == TYPE_DICTIONARY:
		var unlocks: Dictionary = raw_unlocks
		for level_id_variant: Variant in unlocks.keys():
			var level_id: String = String(level_id_variant)
			var weapon_id: String = String(unlocks[level_id_variant])
			if not level_by_id.has(level_id):
				errors.append("weapon unlock level does not resolve: %s" % level_id)
			if not weapon_by_id.has(weapon_id):
				errors.append("weapon unlock refers to unknown weapon: %s" % weapon_id)
			elif level_by_id.has(level_id):
				var expected_level: String = (weapon_by_id[weapon_id] as WeaponDef).unlock_level
				if expected_level != level_id:
					errors.append("weapon %s unlock level disagrees between weapons.json and campaign.json" % weapon_id)
	var raw_bosses: Variant = campaign_data.get("boss_levels", {})
	if typeof(raw_bosses) == TYPE_DICTIONARY:
		var bosses: Dictionary = raw_bosses
		for level_id_variant: Variant in bosses.keys():
			var level_id: String = String(level_id_variant)
			var boss_id: String = String(bosses[level_id_variant])
			if not level_by_id.has(level_id):
				errors.append("boss level mapping references unknown level: %s" % level_id)
			if not enemy_by_id.has(boss_id):
				errors.append("boss level mapping references unknown boss: %s" % boss_id)
				continue
			var boss: EnemyDef = enemy_by_id[boss_id]
			if not boss.is_boss or boss.boss_level_id != level_id:
				errors.append("boss %s boss_level_id does not match %s" % [boss_id, level_id])
			if level_by_id.has(level_id) and boss.music_id != (level_by_id[level_id] as LevelDef).music_id:
				errors.append("boss %s music_id does not match its level track" % boss_id)
	for enemy: EnemyDef in enemies:
		if enemy.is_boss:
			if not level_by_id.has(enemy.boss_level_id):
				errors.append("boss %s boss_level_id does not resolve: %s" % [enemy.id, enemy.boss_level_id])
			if not track_by_id.has(enemy.music_id):
				errors.append("boss %s music_id does not resolve: %s" % [enemy.id, enemy.music_id])
			if not enemy.summon_enemy.is_empty() and not enemy_by_id.has(enemy.summon_enemy):
				errors.append("boss %s summon_enemy does not resolve" % enemy.id)
			if not enemy.turret_enemy.is_empty() and not enemy_by_id.has(enemy.turret_enemy):
				errors.append("boss %s turret_enemy does not resolve" % enemy.id)


func _validate_track_references(track: Dictionary) -> void:
	var video_id: String = String(track.get("video_id", ""))
	if video_id in EXCLUDED_VIDEO_IDS:
		errors.append("excluded upload referenced by music track: %s" % String(track.get("id", "")))
	for term: String in EXCLUDED_TERMS:
		if String(track.get("exact_original_title", "")).to_lower().contains(term.to_lower()):
			errors.append("excluded upload title present in manifest")


func _validate_sensitive_title_rules() -> void:
	var marker_lower: String = SENSITIVE_TRACK_MARKER.to_lower()
	for level: LevelDef in levels:
		if level.id.to_lower().contains(marker_lower):
			errors.append("sensitive title term used in level id: %s" % level.id)
		if level.title_key.to_lower().contains(marker_lower):
			errors.append("sensitive title term used in level title key: %s" % level.id)
		for box: LevelDef.BoxDef in level.boxes:
			if box.id.to_lower().contains(marker_lower):
				errors.append("sensitive title term used in box id: %s" % box.id)
	for enemy: EnemyDef in enemies:
		if enemy.id.to_lower().contains(marker_lower) or enemy.name_key.to_lower().contains(marker_lower):
			errors.append("sensitive title term used in enemy definition: %s" % enemy.id)
	for weapon: WeaponDef in weapons:
		if weapon.id.to_lower().contains(marker_lower) or weapon.name_key.to_lower().contains(marker_lower):
			errors.append("sensitive title term used in weapon definition: %s" % weapon.id)
	for track_id_variant: Variant in track_by_id.keys():
		var track_id: String = String(track_id_variant)
		var track: Dictionary = track_by_id[track_id]
		if track_id.to_lower().contains(marker_lower):
			errors.append("sensitive title term used in track id: %s" % track_id)
		if String(track.get("filename_slug", "")).to_lower().contains(marker_lower):
			errors.append("sensitive title term used in filename slug: %s" % track_id)
		if String(track.get("in_game_label", "")).to_lower().contains(marker_lower):
			errors.append("sensitive title term used in in-game label: %s" % track_id)


static func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func get_level(level_id: String) -> LevelDef:
	return level_by_id.get(level_id, null) as LevelDef


func get_weapon(weapon_id: String) -> WeaponDef:
	return weapon_by_id.get(weapon_id, null) as WeaponDef


func get_enemy(enemy_id: String) -> EnemyDef:
	return enemy_by_id.get(enemy_id, null) as EnemyDef


func get_track(track_id: String) -> Dictionary:
	return track_by_id.get(track_id, {})


func level_unlock_weapons(level_id: String) -> Array[String]:
	var unlocked: Array[String] = []
	var raw_unlocks: Variant = campaign_data.get("weapon_unlocks", {})
	if typeof(raw_unlocks) == TYPE_DICTIONARY:
		var unlocks: Dictionary = raw_unlocks
		if unlocks.has(level_id):
			unlocked.append(String(unlocks[level_id]))
	return unlocked


func owned_weapons_through(level_id: String) -> Array[String]:
	var owned: Array[String] = []
	var order: int = campaign_level_ids.find(level_id)
	var raw_unlocks: Variant = campaign_data.get("weapon_unlocks", {})
	if typeof(raw_unlocks) != TYPE_DICTIONARY:
		return owned
	var unlocks: Dictionary = raw_unlocks
	for weapon: WeaponDef in weapons:
		if not unlocks.has(weapon.unlock_level):
			continue
		var unlock_index: int = campaign_level_ids.find(weapon.unlock_level)
		if order >= 0:
			if unlock_index >= 0 and unlock_index <= order:
				owned.append(weapon.id)
		elif weapon.unlock_level == "LVL-1-1" or weapon.id == "WPN-CARBINE":
			# Prototype levels outside the campaign start with the starter Carbine.
			owned.append(weapon.id)
	if owned.is_empty() and weapon_by_id.has("WPN-CARBINE"):
		owned.append("WPN-CARBINE")
	return owned


func campaign_boss_for_level(level_id: String) -> String:
	var raw_bosses: Variant = campaign_data.get("boss_levels", {})
	if typeof(raw_bosses) == TYPE_DICTIONARY:
		var bosses: Dictionary = raw_bosses
		return String(bosses.get(level_id, ""))
	return ""
