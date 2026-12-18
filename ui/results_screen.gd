class_name ResultsScreen
extends Control
## End-of-level results overlay (REQ-STYLE-006, Section 14.2).
## Shows time, score, peak rank, kills, parries, secrets, deaths, and letter grade.

signal retry_requested
signal next_requested
signal level_select_requested
signal menu_requested

var _title: Label
var _subtitle: Label
var _grade: Label
var _time_label: Label
var _score_label: Label
var _rank_label: Label
var _kills_label: Label
var _parries_label: Label
var _secrets_label: Label
var _deaths_label: Label
var _next_button: Button
var _retry_button: Button
var _select_button: Button
var _menu_button: Button
var _has_next: bool = false
var _summary: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.025, 0.035, 0.055, 0.86)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	panel.add_child(margin)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	margin.add_child(stack)

	_title = Label.new()
	_title.text = tr("UI_RESULTS_TITLE")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 42)
	_title.add_theme_color_override("font_color", Color(0.96, 0.96, 0.95))
	stack.add_child(_title)

	_subtitle = Label.new()
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 18)
	_subtitle.add_theme_color_override("font_color", Color(0.85, 0.72, 0.3))
	stack.add_child(_subtitle)

	_grade = Label.new()
	_grade.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_grade.add_theme_font_size_override("font_size", 68)
	_grade.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
	stack.add_child(_grade)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 32)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(grid)
	_time_label = _add_stat(grid, "UI_RESULTS_TIME")
	_score_label = _add_stat(grid, "UI_RESULTS_SCORE")
	_rank_label = _add_stat(grid, "UI_RESULTS_PEAK_RANK")
	_kills_label = _add_stat(grid, "UI_RESULTS_KILLS")
	_parries_label = _add_stat(grid, "UI_RESULTS_PARRIES")
	_secrets_label = _add_stat(grid, "UI_RESULTS_SECRETS")
	_deaths_label = _add_stat(grid, "UI_RESULTS_DEATHS")

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	stack.add_child(buttons)

	_next_button = _make_button("UI_RESULTS_NEXT")
	_next_button.pressed.connect(func() -> void: _on_next())
	buttons.add_child(_next_button)

	_retry_button = _make_button("UI_RESULTS_RETRY")
	_retry_button.pressed.connect(func() -> void: retry_requested.emit())
	buttons.add_child(_retry_button)

	_select_button = _make_button("UI_RESULTS_LEVEL_SELECT")
	_select_button.pressed.connect(func() -> void: level_select_requested.emit())
	buttons.add_child(_select_button)

	_menu_button = _make_button("UI_RESULTS_MENU")
	_menu_button.pressed.connect(func() -> void: menu_requested.emit())
	buttons.add_child(_menu_button)


func _add_stat(grid: GridContainer, key: String) -> Label:
	var name_label := Label.new()
	name_label.text = tr(key)
	name_label.add_theme_font_size_override("font_size", 17)
	name_label.add_theme_color_override("font_color", Color(0.68, 0.75, 0.82))
	grid.add_child(name_label)
	var value_label := Label.new()
	value_label.text = "-"
	value_label.add_theme_font_size_override("font_size", 19)
	value_label.add_theme_color_override("font_color", Color(0.96, 0.97, 0.99))
	grid.add_child(value_label)
	return value_label


func _make_button(key: String) -> Button:
	var button := Button.new()
	button.text = tr(key)
	button.custom_minimum_size = Vector2(0, 48)
	button.add_theme_font_size_override("font_size", 17)
	button.focus_mode = Control.FOCUS_ALL
	return button


func show_results(summary: Dictionary, has_next: bool, level_title: String, difficulty_label: String, title_key: String = "UI_RESULTS_TITLE") -> void:
	_summary = summary
	_has_next = has_next
	visible = true
	_title.text = tr(title_key)
	_subtitle.text = "%s  ·  %s" % [level_title, difficulty_label]
	var grade_id: String = String(summary.get("grade_id", "D")).to_upper()
	_grade.text = "%s: %s" % [tr("UI_RESULTS_GRADE"), tr("UI_GRADE_%s" % grade_id)]
	_time_label.text = _format_time(float(summary.get("time_seconds", 0.0)))
	_score_label.text = str(int(summary.get("score", 0)))
	_rank_label.text = tr("UI_STYLE_RANK_%s" % String(summary.get("peak_rank_id", "coal")).to_upper())
	_kills_label.text = str(int(summary.get("kills", 0)))
	_parries_label.text = str(int(summary.get("parries", 0)))
	_secrets_label.text = "%d / %d" % [int(summary.get("secrets_found", 0)), int(summary.get("secrets_total", 0))]
	_deaths_label.text = str(int(summary.get("deaths", 0)))
	_next_button.visible = has_next
	if has_next:
		_next_button.grab_focus()
	else:
		_retry_button.grab_focus()


func _format_time(seconds: float) -> String:
	var total_seconds: float = maxf(0.0, seconds)
	var minutes: int = int(total_seconds / 60.0)
	var secs: float = fmod(total_seconds, 60.0)
	return "%d:%04.1f" % [minutes, secs]


func _on_next() -> void:
	if _has_next:
		next_requested.emit()


func focus_default() -> void:
	if _has_next:
		_next_button.grab_focus()
	else:
		_retry_button.grab_focus()
