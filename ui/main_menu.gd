extends Control
## Main menu flow: Campaign, Level Select, Options, Credits, Quit, plus prototype entries.
## Menu music is the cleared Main Menu track when its licensed master is present.

const COURSE_SCENE: String = "res://presentation/movement_course.tscn"
const GAME_SCENE: String = "res://presentation/game.tscn"

var _registry: AssetRegistry
var _settings: SettingsService
var _save: SaveService
var _audio: AudioService
var _main_panel: Control
var _level_select_panel: Control
var _credits_panel: Control
var _settings_menu: SettingsMenu
var _level_list: VBoxContainer
var _difficulty_option: OptionButton
var _notice_label: Label
var _footer: Label
var _campaign_button: Button
var _level_select_button: Button
var _workshop_button: Button
var _boss_rush_button: Button
var _options_button: Button
var _credits_button: Button
var _quit_button: Button
var _arena_button: Button
var _course_button: Button
var _level_back_button: Button
var _credits_back_button: Button
var _difficulty_ids: Array[String] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings = SettingsService.new()
	_settings.load_from_file()
	_settings.apply_runtime()
	_save = SaveService.new()
	_save.load_from_file()
	_registry = AssetRegistry.load_default()
	_audio = AudioService.new()
	_audio.name = "AudioService"
	add_child(_audio)
	var tracks: Array = _registry.music_manifest.get("tracks", []) if typeof(_registry.music_manifest.get("tracks", [])) == TYPE_ARRAY else []
	_audio.preload_music_tracks(tracks)
	_audio.play_music("main_menu")
	_build_background()
	_build_main_panel()
	_build_level_select_panel()
	_build_credits_panel()
	_settings_menu = SettingsMenu.new()
	_settings_menu.name = "SettingsMenu"
	add_child(_settings_menu)
	_settings_menu.closed.connect(_on_settings_closed)
	_wire_nav()
	_show_main_panel()
	if GameLaunch.return_page == "level_select":
		GameLaunch.return_page = "main"
		_open_level_select()
	if not _save.last_load_message.is_empty():
		_notice_label.text = tr(_save.last_load_message)
	elif not _settings.last_load_message.is_empty():
		_notice_label.text = tr(_settings.last_load_message)


func _unhandled_input(event: InputEvent) -> void:
	if _settings_menu.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		if _level_select_panel.visible:
			_show_main_panel()
			get_viewport().set_input_as_handled()
		elif _credits_panel.visible:
			_show_main_panel()
			get_viewport().set_input_as_handled()


func _build_background() -> void:
	var background := ColorRect.new()
	background.color = Color(0.047, 0.059, 0.075, 1.0)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	for stripe: Array in [
		[0.0, 0.0, 14.0, 1.0, Color(0.66, 0.16, 0.14, 1.0)],
		[14.0, 0.0, 4.0, 1.0, Color(0.86, 0.72, 0.3, 1.0)],
		[0.0, 0.0, 1.0, 8.0, Color(0.12, 0.34, 0.3, 0.8)],
		[0.0, 8.0, 1.0, 8.0, Color(0.66, 0.16, 0.14, 0.55)],
	]:
		var band := ColorRect.new()
		band.color = stripe[4]
		band.anchor_left = float(stripe[0])
		band.anchor_top = float(stripe[1])
		band.anchor_right = float(stripe[2])
		band.anchor_bottom = float(stripe[3])
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(band)


func _build_main_panel() -> void:
	_main_panel = Control.new()
	_main_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_main_panel)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_main_panel.add_child(center)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(stack)
	var title := Label.new()
	title.text = tr("UI_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 58)
	title.add_theme_color_override("font_color", Color(0.96, 0.965, 0.97))
	stack.add_child(title)
	var subtitle := Label.new()
	subtitle.text = tr("UI_SUBTITLE")
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 20)
	subtitle.add_theme_color_override("font_color", Color(0.82, 0.26, 0.22))
	stack.add_child(subtitle)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	stack.add_child(gap)
	_campaign_button = _make_menu_button("UI_MENU_CAMPAIGN")
	_campaign_button.pressed.connect(_on_campaign_pressed)
	stack.add_child(_campaign_button)
	_level_select_button = _make_menu_button("UI_MENU_LEVEL_SELECT")
	_level_select_button.pressed.connect(_open_level_select)
	stack.add_child(_level_select_button)
	_workshop_button = _make_menu_button("UI_MENU_WORKSHOP_RUSH")
	_workshop_button.pressed.connect(_on_workshop_pressed)
	stack.add_child(_workshop_button)
	_boss_rush_button = _make_menu_button("UI_MENU_BOSS_RUSH")
	_boss_rush_button.pressed.connect(_on_boss_rush_pressed)
	stack.add_child(_boss_rush_button)
	_options_button = _make_menu_button("UI_MENU_OPTIONS")
	_options_button.pressed.connect(_open_settings)
	stack.add_child(_options_button)
	_credits_button = _make_menu_button("UI_MENU_CREDITS")
	_credits_button.pressed.connect(_open_credits)
	stack.add_child(_credits_button)
	_quit_button = _make_menu_button("UI_MENU_QUIT")
	_quit_button.pressed.connect(_on_quit_pressed)
	stack.add_child(_quit_button)
	var proto_label := Label.new()
	proto_label.text = tr("UI_MENU_PROTOTYPE")
	proto_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	proto_label.add_theme_font_size_override("font_size", 13)
	proto_label.add_theme_color_override("font_color", Color(0.62, 0.7, 0.78))
	stack.add_child(proto_label)
	var proto_row := HBoxContainer.new()
	proto_row.alignment = BoxContainer.ALIGNMENT_CENTER
	proto_row.add_theme_constant_override("separation", 12)
	stack.add_child(proto_row)
	_arena_button = _make_menu_button("UI_MENU_COMBAT_ARENA", 16, Vector2(220, 42))
	_arena_button.pressed.connect(_on_arena_pressed)
	proto_row.add_child(_arena_button)
	_course_button = _make_menu_button("UI_MENU_MOVEMENT_COURSE", 16, Vector2(220, 42))
	_course_button.pressed.connect(_on_course_pressed)
	proto_row.add_child(_course_button)
	_notice_label = Label.new()
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.add_theme_font_size_override("font_size", 14)
	_notice_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.42))
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_notice_label)
	_footer = Label.new()
	_footer.text = tr("UI_MENU_FOOTER")
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer.add_theme_font_size_override("font_size", 12)
	_footer.add_theme_color_override("font_color", Color(0.5, 0.57, 0.64))
	stack.add_child(_footer)


func _make_menu_button(key: String, font_size: int = 22, min_size: Vector2 = Vector2(340, 46)) -> Button:
	var button := Button.new()
	button.text = tr(key)
	button.custom_minimum_size = min_size
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", font_size)
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(func() -> void: _audio.play_ui("ui_click"))
	return button


func _build_level_select_panel() -> void:
	_level_select_panel = Control.new()
	_level_select_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_level_select_panel.visible = false
	add_child(_level_select_panel)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_level_select_panel.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 590)
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	margin.add_child(stack)
	var title := Label.new()
	title.text = tr("UI_LEVEL_SELECT_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	stack.add_child(title)
	var diff_row := HBoxContainer.new()
	diff_row.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_row.add_theme_constant_override("separation", 12)
	stack.add_child(diff_row)
	var diff_label := Label.new()
	diff_label.text = tr("UI_SETTINGS_DIFFICULTY")
	diff_row.add_child(diff_label)
	_difficulty_option = OptionButton.new()
	_difficulty_option.custom_minimum_size = Vector2(280, 36)
	_difficulty_option.item_selected.connect(func(_index: int) -> void: _refresh_level_rows())
	diff_row.add_child(_difficulty_option)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(700, 380)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(scroll)
	_level_list = VBoxContainer.new()
	_level_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_level_list)
	_level_back_button = _make_menu_button("UI_MENU_BACK", 18, Vector2(220, 42))
	_level_back_button.pressed.connect(_show_main_panel)
	stack.add_child(_level_back_button)


func _build_credits_panel() -> void:
	_credits_panel = Control.new()
	_credits_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_credits_panel.visible = false
	add_child(_credits_panel)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_credits_panel.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(800, 610)
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	margin.add_child(stack)
	var title := Label.new()
	title.text = tr("UI_CREDITS_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	stack.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(740, 480)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(scroll)
	var credits := Label.new()
	credits.text = CreditsService.full_credits_text()
	credits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credits.custom_minimum_size = Vector2(720, 0)
	credits.add_theme_font_size_override("font_size", 14)
	credits.add_theme_color_override("font_color", Color(0.9, 0.92, 0.95))
	scroll.add_child(credits)
	_credits_back_button = _make_menu_button("UI_MENU_BACK", 18, Vector2(220, 42))
	_credits_back_button.pressed.connect(_show_main_panel)
	stack.add_child(_credits_back_button)


func _wire_nav() -> void:
	# Godot's default focus navigation handles vertical movement; explicit neighbors
	# keep prototype row and primary buttons reachable with gamepad and keyboard.
	_campaign_button.focus_neighbor_top = _course_button.get_path()
	_campaign_button.focus_neighbor_bottom = _level_select_button.get_path()
	_level_select_button.focus_neighbor_top = _campaign_button.get_path()
	_level_select_button.focus_neighbor_bottom = _workshop_button.get_path()
	_workshop_button.focus_neighbor_top = _level_select_button.get_path()
	_workshop_button.focus_neighbor_bottom = _boss_rush_button.get_path()
	_boss_rush_button.focus_neighbor_top = _workshop_button.get_path()
	_boss_rush_button.focus_neighbor_bottom = _options_button.get_path()
	_options_button.focus_neighbor_top = _boss_rush_button.get_path()
	_options_button.focus_neighbor_bottom = _credits_button.get_path()
	_credits_button.focus_neighbor_top = _options_button.get_path()
	_credits_button.focus_neighbor_bottom = _quit_button.get_path()
	_quit_button.focus_neighbor_top = _credits_button.get_path()
	_quit_button.focus_neighbor_bottom = _arena_button.get_path()
	_arena_button.focus_neighbor_top = _quit_button.get_path()
	_arena_button.focus_neighbor_bottom = _course_button.get_path()
	_course_button.focus_neighbor_top = _arena_button.get_path()
	_course_button.focus_neighbor_bottom = _campaign_button.get_path()


func _show_main_panel() -> void:
	_main_panel.visible = true
	_level_select_panel.visible = false
	_credits_panel.visible = false
	_campaign_button.grab_focus()


func _open_level_select() -> void:
	_main_panel.visible = false
	_credits_panel.visible = false
	_level_select_panel.visible = true
	_populate_difficulty_options()
	_refresh_level_rows()
	_level_back_button.grab_focus()


func _populate_difficulty_options() -> void:
	_difficulty_option.clear()
	_difficulty_ids.clear()
	if _registry != null and _registry.difficulties != null:
		var selected: int = 0
		for i: int in _registry.difficulties.difficulties.size():
			var cfg: Dictionary = _registry.difficulties.difficulties[i]
			var id: String = String(cfg.get("id", "normal"))
			_difficulty_ids.append(id)
			_difficulty_option.add_item(tr(String(cfg.get("label_key", id))))
			if id == _settings.difficulty_id:
				selected = i
		_difficulty_option.select(selected)


func _selected_difficulty_id() -> String:
	if _difficulty_option.selected >= 0 and _difficulty_option.selected < _difficulty_ids.size():
		return _difficulty_ids[_difficulty_option.selected]
	return _settings.difficulty_id


func _refresh_level_rows() -> void:
	for child: Node in _level_list.get_children():
		child.queue_free()
	var difficulty_id: String = _selected_difficulty_id()
	for level_id: String in _registry.campaign_level_ids:
		var level: LevelDef = _registry.get_level(level_id)
		if level == null:
			continue
		var unlocked: bool = _save.is_level_unlocked(level_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_level_list.add_child(row)
		var button := Button.new()
		button.custom_minimum_size = Vector2(290, 42)
		button.text = tr(level.title_key)
		button.disabled = not unlocked
		button.focus_mode = Control.FOCUS_ALL
		button.pressed.connect(_on_level_selected.bind(level_id))
		button.pressed.connect(func() -> void: _audio.play_ui("ui_confirm"))
		row.add_child(button)
		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_theme_font_size_override("font_size", 14)
		if not unlocked:
			info.text = tr("UI_LEVEL_LOCKED")
			info.add_theme_color_override("font_color", Color(0.58, 0.62, 0.68))
		else:
			var best: Dictionary = _save.best_result(level_id, difficulty_id)
			if best.is_empty():
				info.text = tr("UI_LEVEL_NOT_COMPLETED")
				info.add_theme_color_override("font_color", Color(0.72, 0.78, 0.85))
			else:
				info.text = tr("UI_LEVEL_BEST") % [
					_format_time(float(best.get("time_seconds", 0.0))),
					String(best.get("grade_id", "D")),
					int(best.get("secrets_found", 0)),
					int(best.get("secrets_total", 0)),
				]
				info.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))


func _format_time(seconds: float) -> String:
	var total_seconds: float = maxf(0.0, seconds)
	return "%d:%04.1f" % [int(total_seconds / 60.0), fmod(total_seconds, 60.0)]


func _on_level_selected(level_id: String) -> void:
	GameLaunch.start_level(level_id, _selected_difficulty_id(), "level_select", false)
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_campaign_pressed() -> void:
	var chosen: String = ""
	for level_id: String in _registry.campaign_level_ids:
		if _save.is_level_unlocked(level_id) and not _save.is_level_completed(level_id):
			chosen = level_id
			break
	if chosen.is_empty():
		for level_id: String in _registry.campaign_level_ids:
			if _save.is_level_unlocked(level_id):
				chosen = level_id
				break
	if chosen.is_empty():
		_notice_label.text = tr("UI_NO_CAMPAIGN_LEVELS")
		return
	_audio.play_ui("ui_confirm")
	GameLaunch.start_level(chosen, _settings.difficulty_id, "campaign", false)
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_arena_pressed() -> void:
	_audio.play_ui("ui_confirm")
	GameLaunch.start_level("M2_ARENA", _settings.difficulty_id, "m2_arena", false)
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_workshop_pressed() -> void:
	if _registry.get_level("MODE_WORKSHOP_RUSH") == null:
		_notice_label.text = tr("UI_NO_CAMPAIGN_LEVELS")
		return
	_audio.play_ui("ui_confirm")
	GameLaunch.start_level("MODE_WORKSHOP_RUSH", _settings.difficulty_id, "workshop_rush", false)
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_boss_rush_pressed() -> void:
	if _registry.get_level("MODE_BOSS_RUSH") == null:
		_notice_label.text = tr("UI_NO_CAMPAIGN_LEVELS")
		return
	_audio.play_ui("ui_confirm")
	GameLaunch.start_level("MODE_BOSS_RUSH", _settings.difficulty_id, "boss_rush", false)
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_course_pressed() -> void:
	_audio.play_ui("ui_confirm")
	get_tree().change_scene_to_file(COURSE_SCENE)


func _open_settings() -> void:
	_main_panel.visible = false
	_settings_menu.open(_settings, _registry)


func _on_settings_closed() -> void:
	_show_main_panel()


func _open_credits() -> void:
	_main_panel.visible = false
	_level_select_panel.visible = false
	_credits_panel.visible = true
	_credits_back_button.grab_focus()


func _on_quit_pressed() -> void:
	if OS.has_feature("web"):
		_notice_label.text = tr("UI_QUIT_WEB_HINT")
		return
	get_tree().quit()
