class_name SettingsService
extends RefCounted
## M1 settings defaults and clamping (docs/GAME_SPEC.md REQ-MOVE-008).
## The full settings UI arrives in M4; gameplay reads values through this service.

const FOV_MIN: float = 70.0
const FOV_MAX: float = 120.0
const FOV_DEFAULT: float = 100.0

var fov_horizontal: float = FOV_DEFAULT:
	set(value):
		fov_horizontal = clampf(value, FOV_MIN, FOV_MAX)
var head_bob_enabled: bool = true
var dash_kick_enabled: bool = true
var landing_dip_enabled: bool = true


static func horizontal_to_vertical_fov(hfov_deg: float, aspect: float) -> float:
	var clamped_h: float = clampf(hfov_deg, FOV_MIN, FOV_MAX)
	var safe_aspect: float = maxf(aspect, 0.01)
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(clamped_h) * 0.5) / safe_aspect))
