extends Control
## Main menu: entry point into the M1 movement prototype (placeholder art).

const COURSE_SCENE: String = "res://presentation/movement_course.tscn"

@onready var _title: Label = %Title
@onready var _subtitle: Label = %Subtitle
@onready var _play: Button = %PlayButton
@onready var _hint: Label = %ControlsHint
@onready var _footer: Label = %Footer


func _ready() -> void:
	_title.text = tr("UI_TITLE")
	_subtitle.text = tr("UI_SUBTITLE")
	_play.text = tr("UI_PLAY")
	_hint.text = tr("UI_CONTROLS_HINT")
	_footer.text = tr("UI_MENU_FOOTER")
	_play.grab_focus()
	_play.pressed.connect(_on_play_pressed)


func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(COURSE_SCENE)
