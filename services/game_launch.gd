class_name GameLaunch
extends RefCounted
## In-process launch parameters passed between menus and the game scene.
## Global state stays minimal: only the next level, difficulty, mode, and modified flag.

static var level_id: String = "M2_ARENA"
static var difficulty_id: String = "normal"
static var mode: String = "m2_arena"
static var modified: bool = false
static var return_page: String = "main"


static func start_level(p_level_id: String, p_difficulty_id: String = "normal", p_mode: String = "campaign", p_modified: bool = false) -> void:
	level_id = p_level_id
	difficulty_id = p_difficulty_id
	mode = p_mode
	modified = p_modified
