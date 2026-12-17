extends Control
## Placeholder main menu for the M0 project baseline.

@onready var _title: Label = %Title
@onready var _placeholder: Label = %Placeholder


func _ready() -> void:
	_title.text = tr("UI_TITLE")
	_placeholder.text = tr("UI_BOOT_PLACEHOLDER")
