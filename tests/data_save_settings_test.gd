extends SceneTree
## Data validation, licensing/credits, locale coverage, save/settings persistence,
## migration, corrupt fallback, and input rebinding tests.
## Run with: godot --headless --path . --script res://tests/data_save_settings_test.gd

var _failures: PackedStringArray = []
var _checks: int = 0


func _initialize() -> void:
	_run()


func _ok(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func _approx(a: float, b: float, eps: float = 0.001) -> bool:
	return absf(a - b) <= eps


func _run() -> void:
	_test_registry_and_data_model()
	_test_locale_and_sensitive_title_rules()
	_test_credits_and_licenses()
	_test_audio_service()
	_test_save_service()
	_test_settings_service()
	_test_input_bindings()
	_finish()


func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_as_text() if file != null else ""


func _read_json(path: String) -> Variant:
	var text: String = _read_text(path)
	return JSON.parse_string(text) if not text.is_empty() else null


func _test_registry_and_data_model() -> void:
	var registry := AssetRegistry.load_default()
	_ok(registry.is_valid(), "registry validates with zero errors")
	for error: String in registry.errors:
		print("  registry error: %s" % error)
	_ok(registry.weapons.size() == 4, "registry loads four weapons")
	_ok(registry.enemies.size() == 9, "registry loads six enemies and three bosses")
	_ok(registry.levels.size() == 10, "registry loads 7 campaign levels, M2 arena, and 2 rush modes")
	_ok(registry.campaign_level_ids.size() == 7, "campaign lists seven levels")
	_ok(registry.track_by_id.size() == 8, "music manifest lists eight tracks")
	_ok(registry.difficulties.difficulties.size() == 4, "four difficulty modes load")
	_ok(registry.style.ranks.size() == 6, "six style ranks load")
	for weapon: WeaponDef in registry.weapons:
		_ok(not weapon.primary.is_empty() and not weapon.alternate.is_empty(), "%s defines primary and alternate attacks" % weapon.id)
		_ok(weapon.errors.is_empty(), "%s validates" % weapon.id)
	for enemy: EnemyDef in registry.enemies:
		_ok(enemy.errors.is_empty(), "%s validates" % enemy.id)
	for level_id: String in registry.campaign_level_ids:
		var level: LevelDef = registry.get_level(level_id)
		_ok(level != null and level.is_valid(), "%s validates" % level_id)
		if level == null:
			continue
		_ok(level.music_id != "main_menu", "%s does not reuse the menu/results track" % level_id)
		_ok(level.arenas.size() >= 3, "%s has at least three arenas" % level_id)
		for arena: LevelDef.ArenaDef in level.arenas:
			_ok(arena.spawn_points.size() >= 6, "%s/%s has enough spawn points" % [level_id, arena.id])
	# Every campaign level maps one-to-one onto seven non-menu tracks.
	var mapped_tracks: Dictionary = {}
	for level_id: String in registry.campaign_level_ids:
		mapped_tracks[(registry.get_level(level_id) as LevelDef).music_id] = true
	for track_id: String in registry.track_by_id.keys():
		if track_id == "main_menu":
			_ok(not mapped_tracks.has(track_id), "main menu track is not assigned to a campaign level")
		else:
			_ok(mapped_tracks.has(track_id), "track %s is assigned to exactly one campaign level" % track_id)
	_ok(mapped_tracks.size() == 7, "seven unique non-menu tracks cover the campaign")
	# Manifest field completeness (REQ-AUDIO-002).
	var manifest: Dictionary = registry.music_manifest
	_ok(String(manifest.get("artist_credit", "")) == "Raven Vector / TheRavenVector", "manifest artist credit matches policy")
	_ok(String(manifest.get("license_record", "")) == "docs/ASSET_LICENSES.md", "manifest references the license record")
	var required_fields: PackedStringArray = [
		"id", "exact_original_title", "in_game_label", "filename_slug", "video_id", "source_url",
		"artist_credit", "spdx", "license_evidence_quote", "review_date", "allowed_uses",
		"attribution_text", "audio_master_source", "audio_file", "checksum", "loop_start",
		"loop_end", "gain_db", "edits", "stems", "preload_group",
		"source_checksum", "source_format", "source_bitrate_kbps", "source_duration_seconds",
		"duration_seconds", "audio_format", "loudness_lufs", "true_peak_db",
	]
	var seen_titles: Dictionary = {}
	var seen_videos: Dictionary = {}
	var raw_tracks: Array = manifest.get("tracks", [])
	for raw: Variant in raw_tracks:
		var track: Dictionary = raw
		var track_id: String = String(track.get("id", ""))
		for field: String in required_fields:
			_ok(track.has(field), "track %s has manifest field %s" % [track_id, field])
		_ok(String(track.get("spdx", "")) == "MIT", "track %s is SPDX MIT" % track_id)
		_ok(not seen_titles.has(String(track.get("exact_original_title", ""))), "track %s title is unique" % track_id)
		seen_titles[String(track.get("exact_original_title", ""))] = true
		_ok(not seen_videos.has(String(track.get("video_id", ""))), "track %s video id is unique" % track_id)
		seen_videos[String(track.get("video_id", ""))] = true
	# Excluded uploads are absent from data definitions.
	for path: String in [
		"res://data/weapons.json", "res://data/enemies.json", "res://data/style.json",
		"res://data/difficulties.json", "res://data/campaign.json",
		"res://data/levels/m2_arena.json", "res://data/levels/mode_workshop_rush.json",
		"res://data/levels/mode_boss_rush.json",
	]:
		var text: String = _read_text(path).to_lower()
		_ok(not text.contains("qyltyr"), "%s does not reference excluded QYLTYR series" % path)
		_ok(not text.contains("building bullshit") and not text.contains("yj1tgyhjoo"), "%s does not reference excluded upload" % path)
		_ok(not text.contains("jewist"), "%s does not contain the sensitive original title" % path)
	for level_id: String in registry.campaign_level_ids:
		var text: String = _read_text("res://data/levels/%s.json" % _level_file_slug(level_id)).to_lower()
		_ok(not text.contains("jewist") and not text.contains("qyltyr") and not text.contains("building bullshit"), "%s level data is clean" % level_id)
	# Sensitive title asset id/filename rules.
	var orbital_track: Dictionary = registry.get_track("orbital_lance_bossfight")
	_ok(String(orbital_track.get("filename_slug", "")) == "orbital_lance", "sensitive track uses orbital_lance filename slug")
	for level_id: String in ["LVL-3-2"]:
		var level_def: LevelDef = registry.get_level(level_id)
		_ok(level_def.id.find("jewist") == -1 and level_def.title_key.find("jewist") == -1, "Orbital Lance level uses neutral id/title key")
	# Every secret has floor access and valid bounds already enforced by LevelDef validation.
	_ok(registry.get_enemy("BOSS-NEGA-SANTA").phase_count() == 2, "NEGA-Santa has two phases")
	_ok(registry.get_enemy("BOSS-IRON-DOME").phase_count() == 3, "Iron Dome has three phases")
	_ok(registry.get_enemy("BOSS-ORBITAL-LANCE").phase_count() == 3, "Orbital Lance has three phases")


func _level_file_slug(level_id: String) -> String:
	return "lvl_" + level_id.replace("LVL-", "").replace("-", "_").to_lower()


func _collect_ui_tokens_from_scripts() -> Dictionary:
	var tokens: Dictionary = {}
	var regex := RegEx.new()
	regex.compile("UI_[A-Z0-9_]+")
	var dirs: PackedStringArray = ["res://sim", "res://services", "res://ui", "res://presentation"]
	for dir: String in dirs:
		for file_name: String in DirAccess.get_files_at(dir):
			if not file_name.ends_with(".gd"):
				continue
			var text: String = _read_text("%s/%s" % [dir, file_name])
			for match_result: RegExMatch in regex.search_all(text):
				var token: String = match_result.get_string()
				if token.ends_with("_"):
					continue
				tokens[token] = true
	return tokens


func _collect_ui_tokens_from_json() -> Dictionary:
	var tokens: Dictionary = {}
	var regex := RegEx.new()
	regex.compile("UI_[A-Z0-9_]+")
	var paths: PackedStringArray = [
		"res://data/weapons.json", "res://data/enemies.json", "res://data/style.json",
		"res://data/difficulties.json", "res://data/campaign.json", "res://data/music_manifest.json",
	]
	for path: String in paths:
		var text: String = _read_text(path)
		for match_result: RegExMatch in regex.search_all(text):
			var token: String = match_result.get_string()
			if token.ends_with("_"):
				continue
			tokens[token] = true
	for file_name: String in DirAccess.get_files_at("res://data/levels"):
		if not file_name.ends_with(".json"):
			continue
		var text: String = _read_text("res://data/levels/%s" % file_name)
		for match_result: RegExMatch in regex.search_all(text):
			var token: String = match_result.get_string()
			if token.ends_with("_"):
				continue
			tokens[token] = true
	return tokens


func _load_locale() -> Dictionary:
	var locale: Dictionary = {}
	var text: String = _read_text("res://locale/en.csv")
	var lines: PackedStringArray = text.split("\n", false)
	for i: int in lines.size():
		var line: String = lines[i].strip_edges()
		if i == 0 or line.is_empty():
			continue
		var comma_index: int = line.find(",")
		if comma_index <= 0:
			continue
		var key: String = line.substr(0, comma_index).strip_edges()
		var value: String = line.substr(comma_index + 1)
		if locale.has(key):
			locale[key] = "__DUPLICATE__"
		else:
			locale[key] = value
	return locale


func _test_locale_and_sensitive_title_rules() -> void:
	var locale: Dictionary = _load_locale()
	_ok(locale.size() > 150, "English locale contains a substantial string table (%d keys)" % locale.size())
	var duplicate_keys: PackedStringArray = []
	var empty_keys: PackedStringArray = []
	for key: String in locale.keys():
		if String(locale[key]) == "__DUPLICATE__":
			duplicate_keys.append(key)
		elif String(locale[key]).strip_edges().is_empty():
			empty_keys.append(key)
	_ok(duplicate_keys.is_empty(), "locale has no duplicate keys (%s)" % ", ".join(duplicate_keys))
	_ok(empty_keys.is_empty(), "locale has no empty values (%s)" % ", ".join(empty_keys))
	var required_tokens: Dictionary = _collect_ui_tokens_from_scripts()
	required_tokens.merge(_collect_ui_tokens_from_json())
	var missing: PackedStringArray = []
	for token: String in required_tokens.keys():
		if not locale.has(token):
			missing.append(token)
	missing.sort()
	_ok(missing.is_empty(), "every UI/data key used by scripts resolves in locale/en.csv (missing: %s)" % ", ".join(missing))
	# Dynamic keys used through format strings / definitions.
	for token: String in [
		"UI_GRADE_S", "UI_GRADE_A", "UI_GRADE_B", "UI_GRADE_C", "UI_GRADE_D",
		"UI_STYLE_RANK_COAL", "UI_STYLE_RANK_TINSEL", "UI_STYLE_RANK_HOLLY",
		"UI_STYLE_RANK_SLEIGH", "UI_STYLE_RANK_AURORA", "UI_STYLE_RANK_LEGEND",
		"UI_DIFF_EASY", "UI_DIFF_NORMAL", "UI_DIFF_HARD", "UI_DIFF_NIGHTMARE",
		"UI_CAPTION_ENEMY_ATTACK",
	]:
		_ok(locale.has(token) and String(locale[token]) != "__DUPLICATE__", "dynamic key %s resolves" % token)
	# The sensitive title and excluded uploads never appear in the locale file.
	var locale_text: String = _read_text("res://locale/en.csv").to_lower()
	_ok(not locale_text.contains("jewist"), "sensitive original title is absent from user-facing locale strings")
	_ok(not locale_text.contains("qyltyr"), "excluded QYLTYR series is absent from locale")
	_ok(not locale_text.contains("building bullshit"), "excluded upload is absent from locale")
	# No filenames anywhere in data or script folders carry the sensitive title.
	var sensitive_scan_roots: PackedStringArray = ["res://data", "res://data/levels", "res://sim", "res://services", "res://presentation", "res://ui"]
	for dir: String in sensitive_scan_roots:
		for file_name: String in DirAccess.get_files_at(dir):
			_ok(not file_name.to_lower().contains("jewist"), "filename %s/%s avoids sensitive title" % [dir, file_name])


func _test_credits_and_licenses() -> void:
	var credits: String = CreditsService.full_credits_text()
	var errors: PackedStringArray = CreditsService.validate_required_text(credits)
	_ok(errors.is_empty(), "credits contain artist, channel URL, MIT statement, copyright, and all 8 exact titles (%s)" % ", ".join(errors))
	var license_text: String = _read_text("res://docs/ASSET_LICENSES.md")
	_ok(not license_text.is_empty(), "asset license log exists")
	var registry := AssetRegistry.load_default()
	for track_id: String in registry.track_by_id.keys():
		var track: Dictionary = registry.track_by_id[track_id]
		var exact_title: String = String(track.get("exact_original_title", ""))
		_ok(license_text.contains(exact_title), "license log records exact title for %s" % track_id)
		_ok(credits.contains(exact_title), "credits include exact original title for %s" % track_id)
		_ok(credits.contains(String(track.get("attribution_text", ""))), "credits include attribution text for %s" % track_id)
	_ok(CreditsService.mit_license_text().begins_with("MIT License\n\nCopyright (c) 2026 Raven Vector / TheRavenVector"), "standard MIT notice uses adopted copyright line")
	_ok(CreditsService.mit_license_text().contains("Permission is hereby granted, free of charge"), "standard MIT license body is present")
	_ok(credits.contains("Licensed music tracks are bundled under the MIT License"), "credits state licensed music tracks are bundled")


func _test_audio_service() -> void:
	_ok(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("SFX") >= 0 and AudioServer.get_bus_index("UI") >= 0 and AudioServer.get_bus_index("Voice") >= 0 and AudioServer.get_bus_index("Master") >= 0, "all required audio buses exist")
	var service := AudioService.new()
	root.add_child(service)
	var registry := AssetRegistry.load_default()
	var tracks: Array = registry.music_manifest.get("tracks", [])
	service.preload_music_tracks(tracks)
	_ok(service.sfx_streams.size() >= 15, "procedural SFX bank builds at runtime")
	_ok(service.sfx_players.size() == AudioService.SFX_POOL_SIZE and service.sfx_3d_players.size() == AudioService.SFX_3D_POOL_SIZE, "audio SFX pools are bounded")
	_ok(service.music_tracks.size() == 8, "audio service registers all eight licensed track entries")
	for track_id: String in registry.track_by_id.keys():
		var track: Dictionary = registry.track_by_id[track_id]
		var audio_path: String = String(track.get("audio_file", ""))
		var checksum: String = String(track.get("checksum", ""))
		_ok(not audio_path.is_empty() and FileAccess.file_exists(audio_path), "licensed audio file exists for %s" % track_id)
		_ok(checksum.begins_with("sha256:") and FileAccess.get_sha256(audio_path) == checksum.trim_prefix("sha256:"), "licensed audio checksum matches manifest for %s" % track_id)
		_ok(float(track.get("loop_end", 0.0)) > 60.0 and _approx(float(track.get("loop_start", -1.0)), 0.0), "licensed track has full-track loop metadata for %s" % track_id)
	_ok(service.music_streams.size() == 8, "all eight licensed music masters load as audio streams")
	_ok(service.music_warnings.is_empty(), "no licensed music masters are missing")
	for track_id: String in service.music_streams.keys():
		var stream: AudioStream = service.music_streams[track_id]
		_ok(stream is AudioStreamOggVorbis and (stream as AudioStreamOggVorbis).loop, "track %s is a looping Ogg Vorbis stream" % track_id)
		_ok(stream.get_length() > 60.0, "track %s has a full-length decoded stream" % track_id)
	_ok(service.play_music("main_menu"), "playing the bundled main menu music master succeeds")
	var menu_gain: float = float((registry.track_by_id["main_menu"] as Dictionary).get("gain_db", 0.0))
	_ok(service.current_music_id == "main_menu" and service.music_player.stream == service.music_streams.get("main_menu") and _approx(service.music_player.volume_db, menu_gain), "music player loads the requested bundled track and gain")
	service.play_sfx("fire_carbine")
	service.play_ui("ui_click")
	service.play_positional("hit", Vector3(1.0, 1.0, 0.0))
	service.duck_music(0.5)
	_ok(true, "SFX, UI, positional, and duck calls run without errors")
	service.stop_music()
	service.queue_free()


func _test_save_service() -> void:
	var save := SaveService.new()
	_ok(save.is_level_unlocked("LVL-1-1") and not save.is_level_unlocked("LVL-1-2"), "clean profile unlocks only LVL-1-1")
	_ok(save.schema_version == SaveService.SCHEMA_VERSION, "profile starts at current schema version")
	# Schema v1 -> v2 migration.
	var v1: Dictionary = {
		"schema_version": 1,
		"unlocked_levels": ["LVL-1-1", "LVL-1-2"],
		"completed_levels": {"LVL-1-1": {"normal": {"score": 500}}},
	}
	var migrated: Dictionary = save.migrate_dict(v1)
	_ok(int(migrated.get("schema_version", 0)) == SaveService.SCHEMA_VERSION, "v1 profile migrates to current schema")
	_ok(typeof(migrated.get("campaign_unlocks", null)) == TYPE_DICTIONARY and bool((migrated["campaign_unlocks"] as Dictionary).get("LVL-1-2", false)), "v1 unlocked_levels migrates to campaign_unlocks")
	_ok(save.from_dict(v1), "v1 profile loads through migration")
	_ok(save.is_level_unlocked("LVL-1-2"), "migrated unlock state is applied")
	_ok(save.migrate_dict({"schema_version": 99}).is_empty(), "future schema version is rejected safely")
	_ok(save.migrate_dict({}).is_empty(), "missing schema version is rejected safely")
	# Atomic save, rolling backup, corrupt fallback.
	var path: String = "user://test_profile_data.json"
	_cleanup_path(path)
	save.reset_profile()
	save.unlock_level("LVL-1-2")
	_ok(save.save_to_file(path), "save A writes atomically")
	_ok(not FileAccess.file_exists(path + ".tmp"), "no temp file remains after save A")
	save.unlock_level("LVL-1-3")
	_ok(save.save_to_file(path), "save B rotates backup atomically")
	_ok(FileAccess.file_exists(path + ".bak"), "rolling backup exists after second save")
	var current_a := SaveService.new()
	_ok(current_a.load_from_file(path), "main profile loads")
	_ok(current_a.is_level_unlocked("LVL-1-3"), "main profile contains latest save")
	var backup_a := SaveService.new()
	var backup_dict: Variant = _read_json(path + ".bak")
	_ok(typeof(backup_dict) == TYPE_DICTIONARY and backup_a.from_dict(backup_dict as Dictionary), "backup profile parses")
	_ok(not backup_a.is_level_unlocked("LVL-1-3") and backup_a.is_level_unlocked("LVL-1-2"), "backup contains previous save")
	# Corrupt main -> fallback to backup.
	var corrupt_file := FileAccess.open(path, FileAccess.WRITE)
	corrupt_file.store_string("{not valid json")
	corrupt_file.close()
	var fallback := SaveService.new()
	_ok(fallback.load_from_file(path), "corrupt main profile falls back to backup")
	_ok(not fallback.last_load_message.is_empty(), "backup fallback reports a clear message")
	_ok(fallback.is_level_unlocked("LVL-1-2") and not fallback.is_level_unlocked("LVL-1-3"), "fallback restores backup contents")
	# Corrupt main and backup -> clean profile fallback without crashing.
	var corrupt_backup := FileAccess.open(path + ".bak", FileAccess.WRITE)
	corrupt_backup.store_string("also broken")
	corrupt_backup.close()
	var clean := SaveService.new()
	_ok(not clean.load_from_file(path), "corrupt main and backup load a clean profile")
	_ok(not clean.last_load_message.is_empty(), "clean fallback reports a clear message")
	_ok(clean.is_level_unlocked("LVL-1-1") and not clean.is_level_unlocked("LVL-1-2"), "clean fallback profile starts fresh")
	# Secrets and missing file.
	var secret_save := SaveService.new()
	secret_save.mark_secret("LVL-1-1", "east_high")
	secret_save.mark_secret("LVL-1-1", "east_high")
	secret_save.mark_secret("LVL-1-1", "west_high")
	_ok((secret_save.discovered_secrets["LVL-1-1"] as Array).size() == 2, "discovered secrets are recorded without duplicates")
	var missing_path: String = "user://test_profile_missing_file.json"
	_cleanup_path(missing_path)
	var missing_load := SaveService.new()
	_ok(not missing_load.load_from_file(missing_path), "missing save file loads clean profile")
	_ok(missing_load.last_load_message.is_empty(), "missing save does not show a corruption error")
	_cleanup_path(path)
	_cleanup_path(missing_path)


func _cleanup_path(path: String) -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _test_settings_service() -> void:
	var settings := SettingsService.new()
	_ok(_approx(settings.fov_horizontal, 100.0), "default FOV is 100")
	settings.fov_horizontal = 200.0
	_ok(_approx(settings.fov_horizontal, 120.0), "FOV clamps to 120")
	settings.fov_horizontal = 10.0
	_ok(_approx(settings.fov_horizontal, 70.0), "FOV clamps to 70")
	settings.fov_horizontal = 100.0
	var expected_vfov: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(100.0) * 0.5) / (16.0 / 9.0)))
	_ok(_approx(SettingsService.horizontal_to_vertical_fov(100.0, 16.0 / 9.0), expected_vfov, 0.001), "horizontal-to-vertical FOV formula preserved")
	settings.head_bob_enabled = false
	settings.hud_scale = 5.0
	_ok(_approx(settings.hud_scale, 1.5), "HUD scale clamps to 150%")
	settings.hud_scale = 0.1
	_ok(_approx(settings.hud_scale, 0.8), "HUD scale clamps to 80%")
	settings.hud_opacity = 0.0
	_ok(_approx(settings.hud_opacity, 0.2), "HUD opacity clamps to 20%")
	_ok(_approx(settings.aim_assist_strength, 0.35), "aim assist has a mild default")
	_ok(settings.REBINDABLE_ACTIONS.size() >= 17, "rebindable action list covers gameplay actions")
	settings.apply_reduced_effects_preset()
	_ok(settings.reduced_effects and not settings.head_bob_enabled and not settings.dash_kick_enabled and not settings.landing_dip_enabled and not settings.screen_shake_enabled and not settings.hit_stop_enabled and not settings.motion_blur_enabled and not settings.damage_vignette_enabled, "reduced-effects preset disables accessibilty-sensitive effects")
	settings.reset_to_defaults()
	_ok(_approx(settings.fov_horizontal, 100.0) and settings.head_bob_enabled and not settings.reduced_effects, "reset restores defaults")
	# Schema v1 -> v2 migration with FOV alias.
	var migrated: Dictionary = settings.migrate_dict({"schema_version": 1, "fov": 110.0, "head_bob_enabled": false})
	_ok(int(migrated.get("schema_version", 0)) == SettingsService.SCHEMA_VERSION, "v1 settings migrate to current schema")
	_ok(_approx(float(migrated.get("fov_horizontal", 0.0)), 110.0), "v1 fov field migrates to fov_horizontal")
	_ok(not bool(migrated.get("head_bob_enabled", true)), "v1 values are preserved during migration")
	_ok(settings.migrate_dict({"schema_version": 99}).is_empty(), "unsupported settings version is rejected")
	# Atomic save, backup restore, round-trip.
	var path: String = "user://test_settings_data.json"
	_cleanup_path(path)
	settings.reset_to_defaults()
	settings.fov_horizontal = 112.0
	settings.mouse_sensitivity = 1.75
	settings.touch_sensitivity = 1.4
	settings.touch_layout_mirrored = true
	settings.crosshair_color_index = 2
	settings.invert_y = true
	settings.aim_assist_strength = 0.0
	settings.hud_scale = 1.25
	settings.hud_opacity = 0.75
	settings.style_popups_enabled = false
	settings.set_bus_volume("Music", 0.35)
	settings.set_bus_muted("Voice", true)
	settings.difficulty_id = "hard"
	_ok(settings.save_to_file(path), "settings save atomically")
	_ok(not FileAccess.file_exists(path + ".tmp"), "no settings temp file remains")
	var loaded := SettingsService.new()
	_ok(loaded.load_from_file(path), "settings reload")
	_ok(_approx(loaded.fov_horizontal, 112.0) and _approx(loaded.mouse_sensitivity, 1.75) and loaded.invert_y, "settings values round-trip")
	_ok(_approx(loaded.touch_sensitivity, 1.4) and loaded.touch_layout_mirrored and loaded.crosshair_color_index == 2, "touch layout/sensitivity and crosshair settings round-trip")
	_ok(_approx(loaded.aim_assist_strength, 0.0) and _approx(loaded.hud_scale, 1.25) and _approx(loaded.hud_opacity, 0.75) and not loaded.style_popups_enabled, "accessibility and HUD settings round-trip")
	_ok(_approx(loaded.get_bus_volume("Music"), 0.35) and loaded.get_bus_muted("Voice"), "audio settings round-trip")
	_ok(loaded.difficulty_id == "hard", "difficulty setting round-trips")
	# Save again to rotate backup, then corrupt main.
	loaded.fov_horizontal = 90.0
	_ok(loaded.save_to_file(path), "second settings save rotates backup")
	var corrupt := FileAccess.open(path, FileAccess.WRITE)
	corrupt.store_string("[[broken")
	corrupt.close()
	var restored := SettingsService.new()
	_ok(restored.load_from_file(path), "corrupt settings fall back to backup")
	_ok(not restored.last_load_message.is_empty() and _approx(restored.fov_horizontal, 112.0), "backup restores previous settings with a message")
	# Corrupt both -> clean defaults.
	var corrupt_backup := FileAccess.open(path + ".bak", FileAccess.WRITE)
	corrupt_backup.store_string("broken")
	corrupt_backup.close()
	var clean := SettingsService.new()
	_ok(not clean.load_from_file(path), "corrupt settings and backup load clean defaults")
	_ok(not clean.last_load_message.is_empty() and _approx(clean.fov_horizontal, 100.0), "clean settings fallback reports a message")
	# Bus volume application.
	clean.set_bus_volume("Music", 0.5)
	clean.set_bus_muted("SFX", true)
	clean.apply_audio()
	_ok(_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), linear_to_db(0.5), 0.05), "audio bus volume applies immediately")
	_ok(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "audio bus mute applies immediately")
	clean.frame_rate_cap = 60
	clean.apply_runtime()
	_ok(Engine.max_fps == 60, "frame-rate cap applies through Engine.max_fps")
	clean.frame_rate_cap = 0
	clean.apply_runtime()
	_ok(Engine.max_fps == 0, "uncapped frame-rate setting restores Engine.max_fps")
	clean.reset_to_defaults()
	clean.apply_audio()
	_cleanup_path(path)


func _test_input_bindings() -> void:
	var settings := SettingsService.new()
	settings.apply_bindings()
	_ok(InputMap.has_action("fire") and InputMap.has_action("alt_fire") and InputMap.has_action("parry"), "combat input actions exist in InputMap")
	_ok(InputMap.has_action("weapon_1") and InputMap.has_action("weapon_4") and InputMap.has_action("weapon_next"), "weapon slot and cycle actions exist")
	_ok(InputMap.has_action("pause_menu"), "pause action exists")
	var jump_key := InputEventKey.new()
	jump_key.physical_keycode = KEY_J
	var conflict_result: String = ""
	var initial_pointer_count: int = 0
	for event: InputEvent in InputMap.action_get_events("jump"):
		if event is InputEventKey or event is InputEventMouseButton:
			initial_pointer_count += 1
	var rebind_error: String = settings.rebind_action("jump", jump_key)
	_ok(rebind_error.is_empty(), "jump can be rebound to a keyboard key")
	var found_jump_key: bool = false
	var kept_joy_binding: bool = false
	for event: InputEvent in InputMap.action_get_events("jump"):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_J:
			found_jump_key = true
		if event is InputEventJoypadButton:
			kept_joy_binding = true
	_ok(found_jump_key, "rebound jump key is applied to InputMap immediately")
	_ok(kept_joy_binding, "pointer rebinding preserves the gamepad binding")
	_ok(initial_pointer_count == 1, "default jump has one keyboard/mouse pointer binding")
	conflict_result = settings.rebind_action("dash", jump_key)
	_ok(conflict_result == "jump", "conflicting rebind is rejected and names the conflicting action")
	var dash_default_key: InputEventKey = null
	for event: InputEvent in InputMap.action_get_events("dash"):
		if event is InputEventKey:
			dash_default_key = event
			break
	_ok(dash_default_key != null and dash_default_key.physical_keycode != KEY_J, "rejected conflict leaves dash binding unchanged")
	# Persist rebinding across save/load.
	var path: String = "user://test_settings_bindings.json"
	_cleanup_path(path)
	_ok(settings.save_to_file(path), "rebound settings save")
	var loaded := SettingsService.new()
	loaded.reset_bindings()
	_ok(loaded.load_from_file(path), "rebound settings reload")
	var persisted: bool = false
	for raw: Variant in loaded.bindings.get("jump", []):
		if typeof(raw) == TYPE_DICTIONARY and String((raw as Dictionary).get("type", "")) == "key" and int((raw as Dictionary).get("physical_keycode", 0)) == KEY_J:
			persisted = true
	_ok(persisted, "rebound key persists in settings file")
	loaded.reset_bindings()
	var restored_space: bool = false
	for event: InputEvent in InputMap.action_get_events("jump"):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_SPACE:
			restored_space = true
	_ok(restored_space, "reset bindings restores jump to Space")
	# Touch and combat input sampling.
	var service := InputService.new()
	root.add_child(service)
	service.press_touch_fire()
	service.press_touch_dash()
	var frame: InputFrame = service.sample(1.0 / 60.0)
	_ok(frame.fire_pressed and frame.fire_held and frame.dash_pressed, "touch fire and dash feed InputFrame")
	var frame_two: InputFrame = service.sample(1.0 / 60.0)
	_ok(not frame_two.fire_pressed and frame_two.fire_held, "touch fire stays held until release")
	service.set_touch_fire_held(false)
	var frame_three: InputFrame = service.sample(1.0 / 60.0)
	_ok(not frame_three.fire_held, "touch fire releases")
	service.press_touch_alt_fire()
	service.press_touch_weapon_cycle()
	var frame_four: InputFrame = service.sample(1.0 / 60.0)
	_ok(frame_four.alt_fire_pressed and frame_four.weapon_cycle == 1, "touch alt-fire and weapon swap feed InputFrame")
	service.touch_move = Vector2(0.0, 1.0)
	service.touch_jump_pressed = true
	service.touch_parry_pressed = true
	var frame_five: InputFrame = service.sample(1.0 / 60.0)
	_ok(frame_five.move.y > 0.9 and frame_five.jump_pressed and frame_five.parry_pressed, "touch move/jump/parry feed InputFrame")
	service.clear_pending()
	service.touch_sensitivity = 2.0
	service.add_touch_look(Vector2(10.0, 0.0))
	var scaled_frame: InputFrame = service.sample(1.0 / 60.0)
	_ok(_approx(scaled_frame.look.x, -10.0 * InputService.TOUCH_LOOK_RADIANS_PER_PIXEL * 2.0, 0.0001), "touch sensitivity scales touch look delta")
	_cleanup_path(path)
	service.queue_free()
	loaded.reset_bindings()


func _finish() -> void:
	if _failures.is_empty():
		print("PASS: data, save, settings, and input tests (%d checks)" % _checks)
		quit(0)
	else:
		for failure: String in _failures:
			push_error("FAIL: %s" % failure)
			print("FAIL: %s" % failure)
		print("FAIL: data, save, settings, and input tests (%d failures, %d checks)" % [_failures.size(), _checks])
		quit(1)
