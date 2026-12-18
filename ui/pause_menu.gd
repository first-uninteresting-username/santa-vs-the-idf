class_name PauseMenu
extends Control
## Pause overlay: Resume, Restart Encounter, Options, Quit to Menu.
## Fully usable with mouse, keyboard, and gamepad (REQ-ACC-006).

signal resume_requested
signal restart_requested
signal options_requested
signal quit_requested

var _resume_button: Button
var _restart_button: Button
var _options_button: Button
var _quit_button: Button
var _panel: PanelContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.05, 0.72)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(420, 0)
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	_panel.add_child(margin)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	margin.add_child(stack)

	var title := Label.new()
	title.text = tr("UI_PAUSE_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(0.96, 0.96, 0.95))
	stack.add_child(title)

	var hint := Label.new()
	hint.text = tr("UI_PAUSE_HINT")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.72, 0.78, 0.85))
	stack.add_child(hint)

	_resume_button = _make_button("UI_PAUSE_RESUME")
	_resume_button.pressed.connect(func() -> void: resume_requested.emit())
	stack.add_child(_resume_button)

	_restart_button = _make_button("UI_PAUSE_RESTART")
	_restart_button.pressed.connect(func() -> void: restart_requested.emit())
	stack.add_child(_restart_button)

	_options_button = _make_button("UI_PAUSE_OPTIONS")
	_options_button.pressed.connect(func() -> void: options_requested.emit())
	stack.add_child(_options_button)

	_quit_button = _make_button("UI_PAUSE_QUIT")
	_quit_button.pressed.connect(func() -> void: quit_requested.emit())
	stack.add_child(_quit_button)


func _make_button(text_key: String) -> Button:
	var button := Button.new()
	button.text = tr(text_key)
	button.custom_minimum_size = Vector2(320, 48)
	button.add_theme_font_size_override("font_size", 20)
	button.focus_mode = Control.FOCUS_ALL
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return button


func open() -> void:
	visible = true
	_resume_button.grab_focus()


func close() -> void:
	visible = false


func focus_resume() -> void:
	if _resume_button != null:
		_resume_button.grab_focus()
