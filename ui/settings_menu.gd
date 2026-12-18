class_name SettingsMenu
extends Control
## Options overlay: video, controls, audio, accessibility, gameplay, and rebinding.
## Applies settings immediately and saves atomically when closed.

signal closed

const FPS_CAPS: Array[int] = [0, 30, 60, 144]
const BUS_KEYS: Dictionary = {
	"Master": "UI_SETTINGS_BUS_MASTER",
	"Music": "UI_SETTINGS_BUS_MUSIC",
	"SFX": "UI_SETTINGS_BUS_SFX",
	"UI": "UI_SETTINGS_BUS_UI",
	"Voice": "UI_SETTINGS_BUS_VOICE",
}
const ACTION_KEYS: Dictionary = {
	"move_forward": "UI_ACTION_MOVE_FORWARD",
	"move_back": "UI_ACTION_MOVE_BACK",
	"move_left": "UI_ACTION_MOVE_LEFT",
	"move_right": "UI_ACTION_MOVE_RIGHT",
	"jump": "UI_ACTION_JUMP",
	"dash": "UI_ACTION_DASH",
	"parry": "UI_ACTION_PARRY",
	"fire": "UI_ACTION_FIRE",
	"alt_fire": "UI_ACTION_ALT_FIRE",
	"weapon_1": "UI_ACTION_WEAPON_1",
	"weapon_2": "UI_ACTION_WEAPON_2",
	"weapon_3": "UI_ACTION_WEAPON_3",
	"weapon_4": "UI_ACTION_WEAPON_4",
	"weapon_next": "UI_ACTION_WEAPON_NEXT",
	"weapon_prev": "UI_ACTION_WEAPON_PREV",
	"restart_course": "UI_ACTION_RESTART",
	"pause_menu": "UI_ACTION_PAUSE",
}

var _settings: SettingsService
var _registry: AssetRegistry
var _updating: bool = false
var _capturing_action: String = ""
var _capture_axis_armed: bool = true
var _capture_hold_frames: int = 0

var _fov_slider: HSlider
var _fov_value: Label
var _render_scale_slider: HSlider
var _render_scale_value: Label
var _vsync_check: CheckBox
var _fps_option: OptionButton
var _difficulty_option: OptionButton
var _sensitivity_slider: HSlider
var _sensitivity_value: Label
var _touch_sensitivity_slider: HSlider
var _touch_sensitivity_value: Label
var _touch_mirror_check: CheckBox
var _crosshair_option: OptionButton
var _aim_assist_slider: HSlider
var _aim_assist_value: Label
var _invert_check: CheckBox
var _parry_toggle_check: CheckBox
var _head_bob_check: CheckBox
var _dash_kick_check: CheckBox
var _landing_dip_check: CheckBox
var _reduced_check: CheckBox
var _screen_shake_check: CheckBox
var _hit_stop_check: CheckBox
var _motion_blur_check: CheckBox
var _vignette_check: CheckBox
var _hud_scale_slider: HSlider
var _hud_scale_value: Label
var _hud_opacity_slider: HSlider
var _hud_opacity_value: Label
var _style_popups_check: CheckBox
var _hit_markers_check: CheckBox
var _damage_numbers_check: CheckBox
var _subtitles_check: CheckBox
var _bus_sliders: Dictionary = {}
var _bus_labels: Dictionary = {}
var _bus_mute_checks: Dictionary = {}
var _action_option: OptionButton
var _rebind_button: Button
var _rebind_status: Label
var _back_button: Button
var _reset_button: Button
var _reset_bindings_button: Button
var _panel: PanelContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(true)
	_build()


func open(settings_ref: SettingsService, registry_ref: AssetRegistry) -> void:
	_settings = settings_ref
	_registry = registry_ref
	_capturing_action = ""
	_updating = true
	_sync_from_settings()
	_updating = false
	visible = true
	_back_button.grab_focus()


func close() -> void:
	if _settings != null and _settings.save_to_file():
		pass
	_capturing_action = ""
	visible = false
	closed.emit()


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.05, 0.88)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(820, 640)
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	_panel.add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	var title := Label.new()
	title.text = tr("UI_SETTINGS_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	root.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(770, 500)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 6)
	scroll.add_child(content)

	_section(content, "UI_SETTINGS_VIDEO")
	_difficulty_option = _add_option(content, "UI_SETTINGS_DIFFICULTY", [])
	_difficulty_option.item_selected.connect(_on_difficulty_selected)
	_fov_slider = _add_slider(content, "UI_SETTINGS_FOV", 70.0, 120.0, 1.0, _on_fov_changed)
	_fov_value = _slider_value_label(_fov_slider, _fov_slider.get_parent())
	_render_scale_slider = _add_slider(content, "UI_SETTINGS_RENDER_SCALE", 0.5, 1.0, 0.05, _on_render_scale_changed)
	_render_scale_value = _slider_value_label(_render_scale_slider, _render_scale_slider.get_parent())
	_vsync_check = _add_check(content, "UI_SETTINGS_VSYNC", _on_vsync_changed)
	_fps_option = _add_option(content, "UI_SETTINGS_FPS_CAP", ["UI_SETTINGS_FPS_UNCAPPED", "UI_SETTINGS_FPS_30", "UI_SETTINGS_FPS_60", "UI_SETTINGS_FPS_144"])
	_fps_option.item_selected.connect(_on_fps_selected)

	_section(content, "UI_SETTINGS_CONTROLS")
	_sensitivity_slider = _add_slider(content, "UI_SETTINGS_MOUSE_SENS", 0.1, 5.0, 0.05, _on_sensitivity_changed)
	_sensitivity_value = _slider_value_label(_sensitivity_slider, _sensitivity_slider.get_parent())
	_touch_sensitivity_slider = _add_slider(content, "UI_SETTINGS_TOUCH_SENS", 0.1, 5.0, 0.05, _on_touch_sensitivity_changed)
	_touch_sensitivity_value = _slider_value_label(_touch_sensitivity_slider, _touch_sensitivity_slider.get_parent())
	_touch_mirror_check = _add_check(content, "UI_SETTINGS_TOUCH_MIRRORED", _on_touch_mirror_changed)
	_aim_assist_slider = _add_slider(content, "UI_SETTINGS_AIM_ASSIST", 0.0, 1.0, 0.05, _on_aim_assist_changed)
	_aim_assist_value = _slider_value_label(_aim_assist_slider, _aim_assist_slider.get_parent())
	_invert_check = _add_check(content, "UI_SETTINGS_INVERT_Y", _on_invert_changed)
	_parry_toggle_check = _add_check(content, "UI_SETTINGS_PARRY_TOGGLE", _on_parry_toggle_changed)
	_head_bob_check = _add_check(content, "UI_SETTINGS_HEAD_BOB", _on_effect_toggled)
	_dash_kick_check = _add_check(content, "UI_SETTINGS_DASH_KICK", _on_effect_toggled)
	_landing_dip_check = _add_check(content, "UI_SETTINGS_LANDING_DIP", _on_effect_toggled)

	_section(content, "UI_SETTINGS_ACCESS")
	_reduced_check = _add_check(content, "UI_SETTINGS_REDUCED", _on_reduced_changed)
	_screen_shake_check = _add_check(content, "UI_SETTINGS_SHAKE", _on_effect_toggled)
	_hit_stop_check = _add_check(content, "UI_SETTINGS_HITSTOP", _on_effect_toggled)
	_motion_blur_check = _add_check(content, "UI_SETTINGS_MOTION_BLUR", _on_effect_toggled)
	_vignette_check = _add_check(content, "UI_SETTINGS_VIGNETTE", _on_effect_toggled)
	_hud_scale_slider = _add_slider(content, "UI_SETTINGS_HUD_SCALE", 0.8, 1.5, 0.05, _on_hud_scale_changed)
	_hud_scale_value = _slider_value_label(_hud_scale_slider, _hud_scale_slider.get_parent())
	_hud_opacity_slider = _add_slider(content, "UI_SETTINGS_HUD_OPACITY", 0.2, 1.0, 0.05, _on_hud_opacity_changed)
	_hud_opacity_value = _slider_value_label(_hud_opacity_slider, _hud_opacity_slider.get_parent())
	_crosshair_option = _add_option(content, "UI_SETTINGS_CROSSHAIR", ["UI_CROSSHAIR_CLASSIC", "UI_CROSSHAIR_HIGH_CONTRAST", "UI_CROSSHAIR_BLUE"])
	_crosshair_option.item_selected.connect(_on_crosshair_selected)
	_style_popups_check = _add_check(content, "UI_SETTINGS_STYLE_POPUPS", _on_gameplay_toggled)
	_hit_markers_check = _add_check(content, "UI_SETTINGS_HIT_MARKERS", _on_gameplay_toggled)
	_damage_numbers_check = _add_check(content, "UI_SETTINGS_DAMAGE_NUMBERS", _on_gameplay_toggled)
	_subtitles_check = _add_check(content, "UI_SETTINGS_SUBTITLES", _on_gameplay_toggled)

	_section(content, "UI_SETTINGS_AUDIO")
	for bus_name: String in ["Master", "Music", "SFX", "UI", "Voice"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		content.add_child(row)
		var name_label := Label.new()
		name_label.text = tr(String(BUS_KEYS.get(bus_name, bus_name)))
		name_label.custom_minimum_size = Vector2(150, 0)
		row.add_child(name_label)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.custom_minimum_size = Vector2(360, 28)
		slider.focus_mode = Control.FOCUS_ALL
		slider.value_changed.connect(_on_bus_volume_changed.bind(bus_name))
		row.add_child(slider)
		var value_label := Label.new()
		value_label.custom_minimum_size = Vector2(64, 0)
		value_label.text = "100%"
		row.add_child(value_label)
		var mute := CheckBox.new()
		mute.text = tr("UI_SETTINGS_MUTE")
		mute.toggled.connect(_on_bus_mute_toggled.bind(bus_name))
		row.add_child(mute)
		_bus_sliders[bus_name] = slider
		_bus_labels[bus_name] = value_label
		_bus_mute_checks[bus_name] = mute

	_section(content, "UI_SETTINGS_REBIND")
	var rebind_row := HBoxContainer.new()
	rebind_row.add_theme_constant_override("separation", 12)
	content.add_child(rebind_row)
	_action_option = OptionButton.new()
	_action_option.custom_minimum_size = Vector2(260, 36)
	for action: String in SettingsService.REBINDABLE_ACTIONS:
		_action_option.add_item(tr(String(ACTION_KEYS.get(action, action))))
		_action_option.set_item_metadata(_action_option.item_count - 1, action)
	rebind_row.add_child(_action_option)
	_rebind_button = Button.new()
	_rebind_button.text = tr("UI_SETTINGS_REBIND_BUTTON")
	_rebind_button.custom_minimum_size = Vector2(220, 36)
	_rebind_button.pressed.connect(_on_rebind_pressed)
	rebind_row.add_child(_rebind_button)
	_rebind_status = Label.new()
	_rebind_status.text = tr("UI_SETTINGS_REBIND_PROMPT")
	_rebind_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_rebind_status)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 12)
	root.add_child(footer)
	_reset_button = Button.new()
	_reset_button.text = tr("UI_SETTINGS_RESET")
	_reset_button.custom_minimum_size = Vector2(180, 42)
	_reset_button.pressed.connect(_on_reset_defaults)
	footer.add_child(_reset_button)
	_reset_bindings_button = Button.new()
	_reset_bindings_button.text = tr("UI_SETTINGS_RESET_BINDINGS")
	_reset_bindings_button.custom_minimum_size = Vector2(200, 42)
	_reset_bindings_button.pressed.connect(_on_reset_bindings)
	footer.add_child(_reset_bindings_button)
	_back_button = Button.new()
	_back_button.text = tr("UI_SETTINGS_BACK")
	_back_button.custom_minimum_size = Vector2(200, 42)
	_back_button.pressed.connect(close)
	footer.add_child(_back_button)


func _section(parent: VBoxContainer, key: String) -> void:
	var label := Label.new()
	label.text = tr(key)
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(0.95, 0.76, 0.32))
	parent.add_child(label)


func _add_slider(parent: VBoxContainer, key: String, min_value: float, max_value: float, step: float, callback: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var label := Label.new()
	label.text = tr(key)
	label.custom_minimum_size = Vector2(250, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.custom_minimum_size = Vector2(360, 28)
	slider.focus_mode = Control.FOCUS_ALL
	slider.value_changed.connect(callback)
	row.add_child(slider)
	return slider


func _slider_value_label(slider: HSlider, row: Node) -> Label:
	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(72, 0)
	row.add_child(value_label)
	return value_label


func _add_check(parent: VBoxContainer, key: String, callback: Callable) -> CheckBox:
	var check := CheckBox.new()
	check.text = tr(key)
	check.focus_mode = Control.FOCUS_ALL
	check.toggled.connect(callback)
	parent.add_child(check)
	return check


func _add_option(parent: VBoxContainer, key: String, items: Array) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var label := Label.new()
	label.text = tr(key)
	label.custom_minimum_size = Vector2(250, 0)
	row.add_child(label)
	var option := OptionButton.new()
	option.custom_minimum_size = Vector2(260, 34)
	option.focus_mode = Control.FOCUS_ALL
	for item: Variant in items:
		var item_text: String = String(item)
		if item_text.begins_with("UI_"):
			option.add_item(tr(item_text))
		else:
			option.add_item(item_text)
	row.add_child(option)
	return option


func _sync_from_settings() -> void:
	_fov_slider.value = _settings.fov_horizontal
	_fov_value.text = "%d°" % int(round(_settings.fov_horizontal))
	_render_scale_slider.value = _settings.render_scale
	_render_scale_value.text = "%d%%" % int(round(_settings.render_scale * 100.0))
	_vsync_check.button_pressed = _settings.vsync_enabled
	var cap_index: int = FPS_CAPS.find(_settings.frame_rate_cap)
	_fps_option.select(cap_index if cap_index >= 0 else 0)
	_difficulty_option.clear()
	var selected_index: int = 0
	if _registry != null and _registry.difficulties != null:
		for i: int in _registry.difficulties.difficulties.size():
			var entry: Dictionary = _registry.difficulties.difficulties[i]
			_difficulty_option.add_item(tr(String(entry.get("label_key", entry.get("id", "")))))
			_difficulty_option.set_item_metadata(i, String(entry.get("id", "normal")))
			if String(entry.get("id", "")) == _settings.difficulty_id:
				selected_index = i
	_difficulty_option.select(selected_index)
	_sensitivity_slider.value = _settings.mouse_sensitivity
	_sensitivity_value.text = "%.2f×" % _settings.mouse_sensitivity
	_touch_sensitivity_slider.value = _settings.touch_sensitivity
	_touch_sensitivity_value.text = "%.2f×" % _settings.touch_sensitivity
	_touch_mirror_check.button_pressed = _settings.touch_layout_mirrored
	_aim_assist_slider.value = _settings.aim_assist_strength
	_aim_assist_value.text = "%d%%" % int(round(_settings.aim_assist_strength * 100.0))
	_invert_check.button_pressed = _settings.invert_y
	_parry_toggle_check.button_pressed = _settings.parry_toggle
	_head_bob_check.button_pressed = _settings.head_bob_enabled
	_dash_kick_check.button_pressed = _settings.dash_kick_enabled
	_landing_dip_check.button_pressed = _settings.landing_dip_enabled
	_reduced_check.button_pressed = _settings.reduced_effects
	_screen_shake_check.button_pressed = _settings.screen_shake_enabled
	_hit_stop_check.button_pressed = _settings.hit_stop_enabled
	_motion_blur_check.button_pressed = _settings.motion_blur_enabled
	_vignette_check.button_pressed = _settings.damage_vignette_enabled
	_hud_scale_slider.value = _settings.hud_scale
	_hud_scale_value.text = "%d%%" % int(round(_settings.hud_scale * 100.0))
	_hud_opacity_slider.value = _settings.hud_opacity
	_hud_opacity_value.text = "%d%%" % int(round(_settings.hud_opacity * 100.0))
	_crosshair_option.select(clampi(_settings.crosshair_color_index, 0, 2))
	_style_popups_check.button_pressed = _settings.style_popups_enabled
	_hit_markers_check.button_pressed = _settings.hit_markers_enabled
	_damage_numbers_check.button_pressed = _settings.damage_numbers_enabled
	_subtitles_check.button_pressed = _settings.subtitles_enabled
	for bus_name: String in _bus_sliders.keys():
		var slider: HSlider = _bus_sliders[bus_name]
		slider.value = _settings.get_bus_volume(bus_name)
		(_bus_labels[bus_name] as Label).text = "%d%%" % int(round(_settings.get_bus_volume(bus_name) * 100.0))
		var mute: CheckBox = _bus_mute_checks[bus_name]
		mute.button_pressed = _settings.get_bus_muted(bus_name)


func _apply_and_announce() -> void:
	if _settings == null:
		return
	_settings.apply_runtime()
	_sync_audio_labels()


func _sync_audio_labels() -> void:
	for bus_name: String in _bus_labels.keys():
		(_bus_labels[bus_name] as Label).text = "%d%%" % int(round(_settings.get_bus_volume(bus_name) * 100.0))


func _on_fov_changed(value: float) -> void:
	if _updating or _settings == null:
		return
	_settings.fov_horizontal = value
	_fov_value.text = "%d°" % int(round(value))
	_apply_and_announce()


func _on_render_scale_changed(value: float) -> void:
	if _updating or _settings == null:
		return
	_settings.render_scale = value
	_render_scale_value.text = "%d%%" % int(round(value * 100.0))


func _on_vsync_changed(toggled_on: bool) -> void:
	if _updating or _settings == null:
		return
	_settings.vsync_enabled = toggled_on
	_apply_and_announce()


func _on_fps_selected(index: int) -> void:
	if _updating or _settings == null or index < 0 or index >= FPS_CAPS.size():
		return
	_settings.frame_rate_cap = FPS_CAPS[index]
	_apply_and_announce()


func _on_difficulty_selected(index: int) -> void:
	if _updating or _settings == null:
		return
	_settings.difficulty_id = String(_difficulty_option.get_item_metadata(index))


func _on_sensitivity_changed(value: float) -> void:
	if _updating or _settings == null:
		return
	_settings.mouse_sensitivity = value
	_sensitivity_value.text = "%.2f×" % value


func _on_touch_sensitivity_changed(value: float) -> void:
	if _updating or _settings == null:
		return
	_settings.touch_sensitivity = value
	_touch_sensitivity_value.text = "%.2f×" % value


func _on_touch_mirror_changed(toggled_on: bool) -> void:
	if _updating or _settings == null:
		return
	_settings.touch_layout_mirrored = toggled_on


func _on_crosshair_selected(index: int) -> void:
	if _updating or _settings == null:
		return
	_settings.crosshair_color_index = clampi(index, 0, 2)


func _on_aim_assist_changed(value: float) -> void:
	if _updating or _settings == null:
		return
	_settings.aim_assist_strength = value
	_aim_assist_value.text = "%d%%" % int(round(value * 100.0))


func _on_invert_changed(toggled_on: bool) -> void:
	if _updating or _settings == null:
		return
	_settings.invert_y = toggled_on


func _on_parry_toggle_changed(toggled_on: bool) -> void:
	if _updating or _settings == null:
		return
	_settings.parry_toggle = toggled_on


func _on_effect_toggled(_toggled_on: bool) -> void:
	if _updating or _settings == null:
		return
	_settings.head_bob_enabled = _head_bob_check.button_pressed
	_settings.dash_kick_enabled = _dash_kick_check.button_pressed
	_settings.landing_dip_enabled = _landing_dip_check.button_pressed
	_settings.screen_shake_enabled = _screen_shake_check.button_pressed
	_settings.hit_stop_enabled = _hit_stop_check.button_pressed
	_settings.motion_blur_enabled = _motion_blur_check.button_pressed
	_settings.damage_vignette_enabled = _vignette_check.button_pressed
	_settings.reduced_effects = _reduced_check.button_pressed


func _on_reduced_changed(toggled_on: bool) -> void:
	if _updating or _settings == null:
		return
	if toggled_on:
		_settings.apply_reduced_effects_preset()
	else:
		_settings.reduced_effects = false
		_settings.head_bob_enabled = _head_bob_check.button_pressed
	_updating = true
	_head_bob_check.button_pressed = _settings.head_bob_enabled
	_dash_kick_check.button_pressed = _settings.dash_kick_enabled
	_landing_dip_check.button_pressed = _settings.landing_dip_enabled
	_screen_shake_check.button_pressed = _settings.screen_shake_enabled
	_hit_stop_check.button_pressed = _settings.hit_stop_enabled
	_motion_blur_check.button_pressed = _settings.motion_blur_enabled
	_vignette_check.button_pressed = _settings.damage_vignette_enabled
	_updating = false


func _on_hud_scale_changed(value: float) -> void:
	if _updating or _settings == null:
		return
	_settings.hud_scale = value
	_hud_scale_value.text = "%d%%" % int(round(_settings.hud_scale * 100.0))


func _on_hud_opacity_changed(value: float) -> void:
	if _updating or _settings == null:
		return
	_settings.hud_opacity = value
	_hud_opacity_value.text = "%d%%" % int(round(_settings.hud_opacity * 100.0))


func _on_gameplay_toggled(_toggled_on: bool) -> void:
	if _updating or _settings == null:
		return
	_settings.style_popups_enabled = _style_popups_check.button_pressed
	_settings.hit_markers_enabled = _hit_markers_check.button_pressed
	_settings.damage_numbers_enabled = _damage_numbers_check.button_pressed
	_settings.subtitles_enabled = _subtitles_check.button_pressed
	_settings.captions_for_cues = _subtitles_check.button_pressed


func _on_bus_volume_changed(value: float, bus_name: String) -> void:
	if _updating or _settings == null:
		return
	_settings.set_bus_volume(bus_name, value)
	_apply_and_announce()


func _on_bus_mute_toggled(toggled_on: bool, bus_name: String) -> void:
	if _updating or _settings == null:
		return
	_settings.set_bus_muted(bus_name, toggled_on)
	_apply_and_announce()


func _on_rebind_pressed() -> void:
	if _action_option == null or _action_option.selected < 0:
		return
	_capturing_action = String(_action_option.get_item_metadata(_action_option.selected))
	_capture_axis_armed = true
	_capture_hold_frames = 3
	_rebind_status.text = tr("UI_SETTINGS_REBIND_WAIT") % tr(String(ACTION_KEYS.get(_capturing_action, _capturing_action)))
	_rebind_button.text = tr("UI_SETTINGS_REBIND_CANCEL")
	_back_button.disabled = true


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _capture_hold_frames > 0:
		_capture_hold_frames -= 1
		return
	if _capturing_action.is_empty():
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		if key.physical_keycode == KEY_ESCAPE or key.keycode == KEY_ESCAPE:
			_cancel_capture()
			get_viewport().set_input_as_handled()
			return
		_finish_capture(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if not mouse.pressed:
			return
		_finish_capture(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton:
		var joy := event as InputEventJoypadButton
		if not joy.pressed:
			return
		_finish_capture(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion:
		var axis := event as InputEventJoypadMotion
		if absf(axis.axis_value) < 0.65 or not _capture_axis_armed:
			return
		_finish_capture(event)
		get_viewport().set_input_as_handled()


func _finish_capture(event: InputEvent) -> void:
	var conflict: String = _settings.rebind_action(_capturing_action, event)
	if conflict.is_empty():
		_rebind_status.text = tr("UI_SETTINGS_REBIND_OK") % tr(String(ACTION_KEYS.get(_capturing_action, _capturing_action)))
		_settings.save_to_file()
	else:
		var conflict_key: String = String(ACTION_KEYS.get(conflict, conflict))
		_rebind_status.text = tr("UI_SETTINGS_REBIND_CONFLICT") % tr(conflict_key)
	_cancel_capture()


func _cancel_capture() -> void:
	_capturing_action = ""
	_rebind_button.text = tr("UI_SETTINGS_REBIND_BUTTON")
	_back_button.disabled = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _capturing_action.is_empty():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_menu"):
		close()
		get_viewport().set_input_as_handled()


func _on_reset_defaults() -> void:
	_settings.reset_to_defaults()
	_settings.apply_runtime()
	_updating = true
	_sync_from_settings()
	_updating = false
	_settings.save_to_file()


func _on_reset_bindings() -> void:
	_settings.reset_bindings()
	_settings.save_to_file()
	_rebind_status.text = tr("UI_SETTINGS_REBIND_RESET")
