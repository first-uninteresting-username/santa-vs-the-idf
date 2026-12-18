class_name CombatHud
extends Control
## Read-only combat HUD (docs/GAME_SPEC.md Section 14.1, REQ-ACC-001..005).
## Consumes simulation state/events; issues no state mutations.

const HIT_MARKER_TIME: float = 0.14
const PARRY_FLASH_TIME: float = 0.28
const DAMAGE_FLASH_TIME: float = 0.38
const DAMAGE_INDICATOR_TIME: float = 1.0

var _settings: SettingsService
var _tuning: MovementTuning
var _registry: AssetRegistry

var _objective_label: Label
var _wave_label: Label
var _device_label: Label
var _style_rank_label: Label
var _style_detail_label: Label
var _boss_name_label: Label
var _boss_phase_label: Label
var _health_label: Label
var _armor_label: Label
var _status_label: Label
var _weapon_label: Label
var _ammo_label: Label
var _slots_label: Label
var _caption_label: Label
var _popup_label: Label
var _pickup_label: Label
var _death_title: Label
var _death_hint: Label
var _low_health_label: Label
var _damage_number_label: Label
var _labels: Array[Label] = []
var _base_font_sizes: Array[int] = []

var _hit_marker_timer: float = 0.0
var _hit_blocked_timer: float = 0.0
var _parry_flash_timer: float = 0.0
var _damage_flash_timer: float = 0.0
var _damage_indicator_timer: float = 0.0
var _damage_source_pos: Vector3 = Vector3.ZERO
var _caption_timer: float = 0.0
var _caption_text: String = ""
var _popup_timer: float = 0.0
var _popup_text: String = ""
var _pickup_timer: float = 0.0
var _pickup_text: String = ""
var _damage_number_timer: float = 0.0
var _damage_number_text: String = ""

var _hud_scale: float = 1.0
var _hud_opacity: float = 1.0
var _health_ratio: float = 1.0
var _armor_ratio: float = 0.0
var _style_progress: float = 0.0
var _style_legend: bool = false
var _parry_active: bool = false
var _charge_progress: float = 0.0
var _has_target: bool = false
var _boss_visible: bool = false
var _boss_health_ratio: float = 0.0
var _boss_phase_marks: Array[float] = []
var _dead: bool = false
var _low_health: bool = false
var _damage_vignette_on: bool = true
var _captions_on: bool = true
var _crosshair_color_index: int = 0
var _last_sim: LevelSim = null
var _device_keys: Dictionary = {
	InputService.DEVICE_KBM: "UI_DEVICE_KBM",
	InputService.DEVICE_GAMEPAD: "UI_DEVICE_GAMEPAD",
	InputService.DEVICE_TOUCH: "UI_DEVICE_TOUCH",
}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func setup(settings: SettingsService, tuning: MovementTuning, registry: AssetRegistry) -> void:
	_settings = settings
	_tuning = tuning
	_registry = registry
	_apply_visual_settings()
	queue_redraw()


func reset_feedback() -> void:
	_hit_marker_timer = 0.0
	_hit_blocked_timer = 0.0
	_parry_flash_timer = 0.0
	_damage_flash_timer = 0.0
	_damage_indicator_timer = 0.0
	_caption_timer = 0.0
	_caption_text = ""
	_popup_timer = 0.0
	_popup_text = ""
	_pickup_timer = 0.0
	_pickup_text = ""
	_damage_number_timer = 0.0
	_damage_number_text = ""
	_refresh_labels()
	queue_redraw()


func apply_events(events: Array[Dictionary], sim: LevelSim) -> void:
	for event: Dictionary in events:
		var type_name: String = String(event.get("type", ""))
		match type_name:
			"enemy_hit":
				if _settings == null or _settings.hit_markers_enabled:
					_hit_marker_timer = HIT_MARKER_TIME
					_hit_blocked_timer = 0.18 if bool(event.get("blocked", false)) else 0.0
				if _settings == null or _settings.damage_numbers_enabled:
					var dmg: float = float(event.get("damage", 0.0))
					if bool(event.get("weak_point", false)):
						_damage_number_text = "%d %s" % [int(round(dmg)), tr("UI_HUD_WEAK_POINT_HIT")]
					elif bool(event.get("blocked", false)):
						_damage_number_text = tr("UI_HUD_BLOCKED")
					else:
						_damage_number_text = "%d" % int(round(dmg))
					_damage_number_timer = 0.45
			"player_hit":
				_damage_flash_timer = DAMAGE_FLASH_TIME
				_damage_indicator_timer = DAMAGE_INDICATOR_TIME
				_damage_source_pos = event.get("source_pos", sim.motor.position)
			"parry":
				_parry_flash_timer = PARRY_FLASH_TIME
				_hit_marker_timer = HIT_MARKER_TIME
				_show_caption(tr("UI_CAPTION_PARRY"), 1.1)
			"enemy_telegraph":
				var caption_key: String = String(event.get("caption_key", ""))
				var duration: float = maxf(float(event.get("telegraph_time", 0.5)) + 0.8, 1.5)
				if not caption_key.is_empty():
					_show_caption(tr(caption_key), duration)
			"enemy_spawn":
				if bool(event.get("is_boss", false)):
					_show_caption(tr("UI_CAPTION_BOSS_ARRIVES"), 2.0)
			"arena_started":
				_show_caption(tr("UI_CAPTION_ARENA_LOCKED"), 1.8)
			"arena_cleared":
				_show_caption(tr("UI_CAPTION_ARENA_CLEAR"), 2.2)
				_show_popup_text(tr("UI_HUD_ARENA_CLEARED"), 1.8)
			"endless_wave":
				var round_number: int = int(event.get("round", 1))
				_show_caption(tr("UI_CAPTION_ENDLESS_ROUND") % round_number, 1.8)
				_show_popup_text(tr("UI_HUD_ENDLESS_ROUND") % round_number, 1.6)
			"boss_phase":
				_show_caption(tr("UI_CAPTION_BOSS_PHASE"), 2.0)
				_show_popup_text(tr("UI_HUD_BOSS_PHASE_CHANGE"), 1.6)
			"shield_broken":
				_show_caption(tr("UI_CAPTION_SHIELD_BROKEN"), 1.4)
			"pickup":
				var kind: String = String(event.get("kind", "health"))
				var amount: int = int(event.get("amount", 0))
				if kind == "health":
					_show_pickup("%s +%d" % [tr("UI_HUD_PICKUP_HEALTH"), amount], 1.5)
				elif kind == "armor":
					_show_pickup("%s +%d" % [tr("UI_HUD_PICKUP_ARMOR"), amount], 1.5)
				else:
					_show_pickup("%s +%d" % [tr("UI_HUD_PICKUP_AMMO"), amount], 1.5)
			"style_popup":
				if _settings == null or _settings.style_popups_enabled:
					var key: String = String(event.get("key", ""))
					var points: int = int(round(float(event.get("points", 0.0))))
					_show_popup_text("+%d  %s" % [points, tr(key)], 1.35)
			"secret_found":
				var secret_key: String = String(event.get("label_key", "UI_HUD_SECRET_FOUND"))
				_show_popup_text("%s — %s" % [tr("UI_HUD_SECRET_FOUND"), tr(secret_key)], 2.2)
			"enemy_died":
				_hit_marker_timer = maxf(_hit_marker_timer, HIT_MARKER_TIME * 1.3)


func _show_caption(text: String, duration: float) -> void:
	_caption_text = text
	_caption_timer = duration
	_refresh_labels()


func _show_popup_text(text: String, duration: float) -> void:
	_popup_text = text
	_popup_timer = duration
	_refresh_labels()


func _show_pickup(text: String, duration: float) -> void:
	_pickup_text = text
	_pickup_timer = duration
	_refresh_labels()


func update_state(sim: LevelSim, input_service: InputService, delta: float) -> void:
	if _settings == null or _tuning == null or _registry == null:
		return
	_last_sim = sim
	_apply_visual_settings()
	_hit_marker_timer = maxf(0.0, _hit_marker_timer - delta)
	_hit_blocked_timer = maxf(0.0, _hit_blocked_timer - delta)
	_parry_flash_timer = maxf(0.0, _parry_flash_timer - delta)
	_damage_flash_timer = maxf(0.0, _damage_flash_timer - delta)
	_damage_indicator_timer = maxf(0.0, _damage_indicator_timer - delta)
	_caption_timer = maxf(0.0, _caption_timer - delta)
	_popup_timer = maxf(0.0, _popup_timer - delta)
	_pickup_timer = maxf(0.0, _pickup_timer - delta)
	_damage_number_timer = maxf(0.0, _damage_number_timer - delta)

	var motor: PlayerMotor = sim.motor
	_dead = motor.dead
	_health_ratio = clampf(motor.health / maxf(_tuning.health_cap, 1.0), 0.0, 1.0)
	_armor_ratio = clampf(motor.armor / maxf(motor.max_armor, 1.0), 0.0, 1.0)
	_low_health = not motor.dead and motor.health <= 30.0
	_damage_vignette_on = _settings.damage_vignette_enabled and not _settings.reduced_effects
	_captions_on = _settings.subtitles_enabled and _settings.captions_for_cues
	_crosshair_color_index = _settings.crosshair_color_index

	_health_label.text = "%s  %d / %d" % [tr("UI_HUD_HEALTH"), int(ceil(motor.health)), int(_tuning.health_cap)]
	_armor_label.text = "%s  %d / %d" % [tr("UI_HUD_ARMOR"), int(ceil(motor.armor)), int(motor.max_armor)]

	var max_charges: int = _tuning.dash_max_charges
	var charges: int = clampi(motor.dash_charges, 0, max_charges)
	var pips: String = "●".repeat(charges) + "○".repeat(max_charges - charges)
	var parry_state: String
	if motor.can_parry():
		parry_state = tr("UI_HUD_ACTIVE")
	elif motor.parry_cooldown_left > 0.0:
		parry_state = "%s %.1f" % [tr("UI_HUD_COOLDOWN"), motor.parry_cooldown_left]
	else:
		parry_state = tr("UI_HUD_READY")
	_status_label.text = "%s  %s      %s  %s" % [tr("UI_HUD_DASH"), pips, tr("UI_HUD_PARRY"), parry_state]
	_device_label.text = "%s: %s" % [tr("UI_DEVICE"), tr(String(_device_keys.get(input_service.last_device, "UI_DEVICE_KBM")))]

	var current_def: WeaponDef = sim.weapons.current_def()
	if current_def != null:
		_weapon_label.text = tr(current_def.name_key)
		_ammo_label.text = "%d / %d" % [sim.weapons.current_ammo(), current_def.max_reserve]
	else:
		_weapon_label.text = ""
		_ammo_label.text = ""
	var slots_parts: PackedStringArray = []
	for weapon_id: String in sim.weapons.weapon_ids:
		var def: WeaponDef = _registry.get_weapon(weapon_id)
		if def == null:
			continue
		var marker: String = "▶" if weapon_id == sim.weapons.current_id() else " "
		slots_parts.append("%s%d %s" % [marker, def.slot, tr(def.name_key)])
	_slots_label.text = "  ".join(slots_parts)

	var style: StyleMeter = sim.style
	_style_rank_label.text = tr(style.rank_label_key())
	var next_min: float = style.next_rank_min_points()
	if style.config.next_rank(style.points).is_empty():
		_style_detail_label.text = "%d  ·  ×%.2f  ·  %s" % [style.points_display(), style.multiplier(), tr("UI_STYLE_MAX")]
		_style_legend = true
	else:
		_style_detail_label.text = "%d / %d  ·  ×%.2f" % [style.points_display(), int(round(next_min)), style.multiplier()]
		_style_legend = false
	_style_progress = style.progress_to_next()

	_has_target = sim.get_target_in_crosshair() != null
	_parry_active = motor.can_parry()
	_charge_progress = sim.weapons.charge_progress()

	_boss_visible = false
	_boss_phase_marks.clear()
	for enemy: EnemyAI in sim.enemies:
		if enemy.def.is_boss and not enemy.is_dead():
			_boss_visible = true
			_boss_health_ratio = clampf(enemy.health / maxf(enemy.max_health, 1.0), 0.0, 1.0)
			_boss_name_label.text = tr(enemy.def.name_key)
			var phase_text: String
			if enemy.phase_transition_left > 0.0:
				phase_text = tr("UI_HUD_BOSS_TRANSITION")
			else:
				phase_text = tr("UI_HUD_BOSS_PHASE") % [enemy.phase_index + 1, enemy.def.phase_count()]
			if enemy.def.id == "BOSS-ORBITAL-LANCE" and enemy.plates_remaining > 0:
				phase_text += "  ·  %s %d" % [tr("UI_HUD_BOSS_PLATES"), enemy.plates_remaining]
			elif enemy.def.id == "BOSS-IRON-DOME":
				if enemy.vent_expose_left > 0.0:
					phase_text += "  ·  %s" % tr("UI_HUD_BOSS_VENT_OPEN")
				else:
					phase_text += "  ·  %s" % tr("UI_HUD_BOSS_SHIELD_UP")
			elif enemy.is_weak_point_exposed():
				phase_text += "  ·  %s" % tr("UI_WORLD_WEAK_POINT")
			_boss_phase_label.text = phase_text
			for threshold_variant: Variant in enemy.def.phase_thresholds:
				var threshold: float = float(threshold_variant)
				if threshold < 0.999:
					_boss_phase_marks.append(threshold)
			break

	_objective_label.text = _objective_text(sim)
	_wave_label.text = _wave_text(sim)
	_refresh_labels()
	queue_redraw()


func _objective_text(sim: LevelSim) -> String:
	if sim.motor.dead:
		return tr("UI_OBJECTIVE_DEAD")
	if sim.complete:
		return tr("UI_OBJECTIVE_COMPLETE")
	if sim.arena_active:
		var wave_count: int = sim.wave_total()
		var wave_now: int = clampi(sim.waves_spawned, 1, maxi(wave_count, 1))
		var remaining: int = sim.alive_enemies() + sim.pending_spawns.size()
		if sim.level_def.mode == "workshop_rush":
			return tr("UI_OBJECTIVE_RUSH_WAVE") % [wave_now, sim.endless_round, remaining]
		return tr("UI_OBJECTIVE_CLEAR_WAVE") % [wave_now, wave_count, remaining]
	if sim.next_arena() != null:
		return tr("UI_OBJECTIVE_ENTER_ARENA")
	if sim.all_arenas_cleared():
		return tr("UI_OBJECTIVE_REACH_EXIT")
	return tr("UI_OBJECTIVE_FIND_ARENA")


func _wave_text(sim: LevelSim) -> String:
	var secrets_text: String = tr("UI_HUD_SECRETS") % [sim.secrets_found_count(), sim.secrets_total()]
	if sim.arena_active:
		var remaining: int = sim.alive_enemies() + sim.pending_spawns.size()
		return "%s %d   ·   %s" % [tr("UI_HUD_ENEMIES_LEFT"), remaining, secrets_text]
	return secrets_text


func _apply_visual_settings() -> void:
	if _settings == null:
		return
	var scale_changed: bool = not is_equal_approx(_hud_scale, _settings.hud_scale)
	_hud_scale = _settings.hud_scale
	_hud_opacity = _settings.hud_opacity
	if scale_changed:
		for i: int in _labels.size():
			_labels[i].add_theme_font_size_override("font_size", maxi(8, int(round(float(_base_font_sizes[i]) * _hud_scale))))
	modulate.a = _hud_opacity


func _refresh_labels() -> void:
	if _caption_label != null:
		_caption_label.text = _caption_text if _captions_on and _caption_timer > 0.0 else ""
	if _popup_label != null:
		_popup_label.text = _popup_text if _popup_timer > 0.0 else ""
		_popup_label.modulate.a = _hud_opacity
	if _pickup_label != null:
		_pickup_label.text = _pickup_text if _pickup_timer > 0.0 else ""
		_pickup_label.modulate.a = _hud_opacity
	if _death_title != null:
		_death_title.visible = _dead
		_death_hint.visible = _dead
		_death_hint.text = tr("UI_DEATH_HINT")
	if _low_health_label != null:
		_low_health_label.visible = _low_health
		_low_health_label.text = tr("UI_HUD_LOW_HEALTH")
	if _boss_name_label != null:
		_boss_name_label.visible = _boss_visible
		_boss_phase_label.visible = _boss_visible
	if _damage_number_label != null:
		_damage_number_label.visible = _damage_number_timer > 0.0 and _settings != null and _settings.damage_numbers_enabled
		_damage_number_label.text = _damage_number_text


func _draw() -> void:
	if _settings == null:
		return
	var alpha: float = _hud_opacity
	var scale_f: float = _hud_scale
	var view_size: Vector2 = size
	var center: Vector2 = view_size * 0.5
	var dim: Color = Color(0.04, 0.05, 0.07, 0.62 * alpha)

	# Damage / low-health vignette (steady, low-contrast, disableable).
	if _damage_vignette_on and (_damage_flash_timer > 0.0 or _low_health):
		var edge_alpha: float = 0.12 if _low_health else 0.22
		if _damage_flash_timer > 0.0:
			edge_alpha = maxf(edge_alpha, 0.28 * (_damage_flash_timer / DAMAGE_FLASH_TIME))
		var edge_color := Color(0.75, 0.12, 0.12, edge_alpha * alpha)
		var border: float = 18.0 * scale_f
		draw_rect(Rect2(0.0, 0.0, view_size.x, border), edge_color, true)
		draw_rect(Rect2(0.0, view_size.y - border, view_size.x, border), edge_color, true)
		draw_rect(Rect2(0.0, 0.0, border, view_size.y), edge_color, true)
		draw_rect(Rect2(view_size.x - border, 0.0, border, view_size.y), edge_color, true)

	# Death overlay backdrop.
	if _dead:
		draw_rect(Rect2(0.0, 0.0, view_size.x, view_size.y), Color(0.02, 0.02, 0.03, 0.55), true)

	# Health and armor bars (bottom-left).
	var bar_x: float = 22.0 * scale_f
	var health_bar_y: float = view_size.y - 118.0 * scale_f
	var health_bar_w: float = 242.0 * scale_f
	draw_rect(Rect2(bar_x, health_bar_y, health_bar_w, 11.0 * scale_f), dim, true)
	draw_rect(Rect2(bar_x, health_bar_y, health_bar_w * _health_ratio, 11.0 * scale_f), Color(0.86, 0.28, 0.24, 0.95 * alpha), true)
	draw_rect(Rect2(bar_x, health_bar_y, health_bar_w, 11.0 * scale_f), Color(0.9, 0.93, 0.96, 0.65 * alpha), false, 1.5)
	var armor_bar_y: float = view_size.y - 76.0 * scale_f
	var armor_bar_w: float = 200.0 * scale_f
	draw_rect(Rect2(bar_x, armor_bar_y, armor_bar_w, 7.0 * scale_f), dim, true)
	draw_rect(Rect2(bar_x, armor_bar_y, armor_bar_w * _armor_ratio, 7.0 * scale_f), Color(0.36, 0.68, 0.92, 0.95 * alpha), true)
	draw_rect(Rect2(bar_x, armor_bar_y, armor_bar_w, 7.0 * scale_f), Color(0.9, 0.93, 0.96, 0.55 * alpha), false, 1.2)

	# Style progress bar (top-right).
	var style_w: float = 236.0 * scale_f
	var style_x: float = view_size.x - 22.0 * scale_f - style_w
	var style_y: float = 104.0 * scale_f
	draw_rect(Rect2(style_x, style_y, style_w, 9.0 * scale_f), dim, true)
	var style_color := Color(0.95, 0.76, 0.28, 0.95 * alpha)
	if _style_legend:
		style_color = Color(0.55, 0.92, 1.0, 0.95 * alpha)
	draw_rect(Rect2(style_x, style_y, style_w * _style_progress, 9.0 * scale_f), style_color, true)
	draw_rect(Rect2(style_x, style_y, style_w, 9.0 * scale_f), Color(0.92, 0.95, 0.98, 0.7 * alpha), false, 1.5)
	# Rank threshold tick marks give a non-color cue.
	for tick_index: int in range(1, 5):
		var tx: float = style_x + style_w * float(tick_index) / 5.0
		draw_line(Vector2(tx, style_y - 2.0), Vector2(tx, style_y + 11.0 * scale_f), Color(0.92, 0.95, 0.98, 0.45 * alpha), 1.2)

	# Boss health bar (top center) with phase threshold marks.
	if _boss_visible:
		var boss_w: float = 500.0 * scale_f
		var boss_x: float = center.x - boss_w * 0.5
		var boss_y: float = 108.0 * scale_f
		draw_rect(Rect2(boss_x, boss_y, boss_w, 14.0 * scale_f), dim, true)
		draw_rect(Rect2(boss_x, boss_y, boss_w * _boss_health_ratio, 14.0 * scale_f), Color(0.82, 0.22, 0.22, 0.95 * alpha), true)
		draw_rect(Rect2(boss_x, boss_y, boss_w, 14.0 * scale_f), Color(0.95, 0.93, 0.88, 0.8 * alpha), false, 1.8)
		for mark: float in _boss_phase_marks:
			var mx: float = boss_x + boss_w * mark
			draw_line(Vector2(mx, boss_y - 3.0), Vector2(mx, boss_y + 17.0 * scale_f), Color(0.98, 0.95, 0.85, 0.9 * alpha), 2.0)

	# Crosshair: shape changes for target, charge, and parry window (REQ-COMBAT-004, REQ-ACC-001).
	var cross_color := Color(0.95, 0.97, 1.0, 0.9 * alpha)
	if _crosshair_color_index == 1:
		cross_color = Color(1.0, 0.9, 0.25, 0.95 * alpha)
	elif _crosshair_color_index == 2:
		cross_color = Color(0.35, 0.75, 1.0, 0.95 * alpha)
	if _parry_flash_timer > 0.0:
		cross_color = Color(0.45, 1.0, 0.62, 1.0 * alpha)
	elif _damage_flash_timer > 0.0:
		cross_color = Color(1.0, 0.4, 0.32, 1.0 * alpha)
	elif _has_target:
		cross_color = Color(0.42, 0.92, 1.0, 0.96 * alpha)
	var gap: float = 5.0 * scale_f
	var arm: float = 10.0 * scale_f
	draw_line(center + Vector2(-gap - arm, 0.0), center + Vector2(-gap, 0.0), cross_color, 2.0)
	draw_line(center + Vector2(gap, 0.0), center + Vector2(gap + arm, 0.0), cross_color, 2.0)
	draw_line(center + Vector2(0.0, -gap - arm), center + Vector2(0.0, -gap), cross_color, 2.0)
	draw_line(center + Vector2(0.0, gap), center + Vector2(0.0, gap + arm), cross_color, 2.0)
	draw_circle(center, 1.8 * scale_f, cross_color)
	if _has_target:
		var bracket: float = 18.0 * scale_f
		var blen: float = 6.0 * scale_f
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var p: Vector2 = center + corner * bracket
			draw_line(p, p + Vector2(-corner.x * blen, 0.0), cross_color, 2.0)
			draw_line(p, p + Vector2(0.0, -corner.y * blen), cross_color, 2.0)
	if _parry_active:
		var d: float = 15.0 * scale_f
		draw_polyline(PackedVector2Array([
			center + Vector2(0.0, -d), center + Vector2(d, 0.0),
			center + Vector2(0.0, d), center + Vector2(-d, 0.0), center + Vector2(0.0, -d),
		]), Color(0.5, 1.0, 0.7, 0.95 * alpha), 2.0)
	if _charge_progress > 0.0:
		var charge_radius: float = 25.0 * scale_f
		draw_arc(center, charge_radius, -PI * 0.5, -PI * 0.5 + TAU * _charge_progress, 32, Color(0.4, 0.92, 1.0, 0.95 * alpha), 3.0)
		if _charge_progress >= 0.999:
			draw_arc(center, charge_radius + 5.0 * scale_f, 0.0, TAU, 32, Color(0.98, 0.88, 0.4, 0.95 * alpha), 2.0)
	if _hit_marker_timer > 0.0:
		if _hit_blocked_timer > 0.0:
			var a: float = 11.0 * scale_f
			draw_line(center + Vector2(-a, -a), center + Vector2(a, a), Color(1.0, 0.72, 0.32, 0.95 * alpha), 2.4)
			draw_line(center + Vector2(a, -a), center + Vector2(-a, a), Color(1.0, 0.72, 0.32, 0.95 * alpha), 2.4)
		else:
			var inner: float = 11.0 * scale_f
			var outer: float = 19.0 * scale_f
			var marker_color := Color(1.0, 1.0, 1.0, 0.96 * alpha)
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				draw_line(center + corner * inner, center + corner * outer, marker_color, 2.4)
	if _parry_flash_timer > 0.0:
		draw_arc(center, 28.0 * scale_f, 0.0, TAU, 36, Color(0.5, 1.0, 0.68, 0.8 * alpha), 3.0)

	# Directional damage indicator (shape plus color).
	if _damage_indicator_timer > 0.0 and _last_sim != null:
		var flat_source: Vector3 = _damage_source_pos - _last_sim.motor.position
		flat_source.y = 0.0
		var local_x: float = flat_source.dot(_last_sim.motor.right())
		var local_fwd: float = flat_source.dot(_last_sim.motor.forward())
		var dir_screen := Vector2(local_x, -local_fwd)
		if dir_screen.length_squared() < 0.0001:
			dir_screen = Vector2(0.0, -1.0)
		dir_screen = dir_screen.normalized()
		var perp := Vector2(-dir_screen.y, dir_screen.x)
		var ind_alpha: float = clampf(_damage_indicator_timer / DAMAGE_INDICATOR_TIME, 0.0, 1.0) * alpha
		var tip: Vector2 = center + dir_screen * 86.0 * scale_f
		var base_left: Vector2 = center + dir_screen * 64.0 * scale_f + perp * 11.0 * scale_f
		var base_right: Vector2 = center + dir_screen * 64.0 * scale_f - perp * 11.0 * scale_f
		draw_colored_polygon(PackedVector2Array([tip, base_left, base_right]), Color(1.0, 0.32, 0.26, 0.85 * ind_alpha))


func _build() -> void:
	_objective_label = _make_label(16, Color(0.93, 0.95, 0.98), 0, 0, 0.62, 0, 20, 14, 0, 66)
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wave_label = _make_label(13, Color(0.7, 0.78, 0.85), 0, 0, 0.62, 0, 20, 62, 0, 84)
	_device_label = _make_label(12, Color(0.55, 0.82, 0.98), 0.62, 0, 1, 0, 0, 12, -20, 34)
	_device_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_rank_label = _make_label(30, Color(0.98, 0.86, 0.48), 0.62, 0, 1, 0, 0, 38, -20, 76)
	_style_rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_detail_label = _make_label(14, Color(0.92, 0.95, 0.98), 0.62, 0, 1, 0, 0, 76, -20, 98)
	_style_detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_boss_name_label = _make_label(22, Color(0.98, 0.86, 0.82), 0.2, 0, 0.8, 0, 0, 68, 0, 100)
	_boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_phase_label = _make_label(13, Color(0.9, 0.83, 0.76), 0.2, 0, 0.8, 0, 0, 124, 0, 146)
	_boss_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_health_label = _make_label(18, Color(0.96, 0.96, 0.95), 0, 1, 0, 1, 20, -152, 340, -124)
	_armor_label = _make_label(15, Color(0.72, 0.86, 0.98), 0, 1, 0, 1, 20, -102, 340, -78)
	_status_label = _make_label(17, Color(0.94, 0.96, 0.99), 0, 1, 1, 1, 0, -46, 0, -14)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slots_label = _make_label(12, Color(0.72, 0.78, 0.84), 1, 1, 1, 1, -520, -124, -22, -102)
	_slots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_label = _make_label(20, Color(0.95, 0.97, 1.0), 1, 0, 1, 0, -360, 52, -22, 78)
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ammo_label = _make_label(30, Color(0.98, 0.86, 0.48), 1, 0, 1, 0, -360, 112, -22, 136)
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_caption_label = _make_label(16, Color(0.96, 0.95, 0.86), 0.05, 1, 0.95, 1, 0, -176, 0, -134)
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_popup_label = _make_label(24, Color(1.0, 0.86, 0.42), 0.1, 0.5, 0.9, 0.5, 0, -150, 0, -108)
	_popup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pickup_label = _make_label(18, Color(0.58, 0.96, 0.72), 0.1, 0.5, 0.9, 0.5, 0, -108, 0, -78)
	_pickup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_title = _make_label(54, Color(0.98, 0.34, 0.3), 0, 0.34, 1, 0.5, 0, 0, 0, 0)
	_death_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_death_hint = _make_label(22, Color(0.96, 0.96, 0.95), 0, 0.5, 1, 0.58, 0, 0, 0, 0)
	_death_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_low_health_label = _make_label(15, Color(1.0, 0.55, 0.45), 0, 1, 1, 1, 0, -84, 0, -58)
	_low_health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_damage_number_label = _make_label(18, Color(1.0, 0.9, 0.65), 0.5, 0.5, 0.5, 0.5, 34, -56, 260, -26)
	_weapon_label.anchor_top = 1.0
	_weapon_label.anchor_bottom = 1.0
	# Reposition weapon labels relative to the bottom edge (weapon name above ammo).
	_set_rect(_weapon_label, 1, 1, 1, 1, -380, -152, -22, -122)
	_set_rect(_ammo_label, 1, 1, 1, 1, -380, -118, -22, -76)
	_death_title.text = tr("UI_DEATH_TITLE")
	_death_hint.text = tr("UI_DEATH_HINT")
	_death_title.visible = false
	_death_hint.visible = false
	_low_health_label.visible = false
	_refresh_labels()


func _make_label(font_size: int, color: Color, al: float, at: float, ar: float, ab: float, ol: float, ot: float, or_: float, ob: float) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.82))
	label.add_theme_constant_override("outline_size", 3)
	add_child(label)
	_set_rect(label, al, at, ar, ab, ol, ot, or_, ob)
	_labels.append(label)
	_base_font_sizes.append(font_size)
	return label


func _set_rect(label: Label, al: float, at: float, ar: float, ab: float, ol: float, ot: float, or_: float, ob: float) -> void:
	label.anchor_left = al
	label.anchor_top = at
	label.anchor_right = ar
	label.anchor_bottom = ab
	label.offset_left = ol
	label.offset_top = ot
	label.offset_right = or_
	label.offset_bottom = ob
