class_name StyleMeter
extends RefCounted
## Deterministic fixed-tick style meter ("The List") per docs/GAME_SPEC.md Section 7.
## Style points drive rank and rank resource effects; rank multiplier scales score and multi-kill bonuses.

var config: StyleConfig
var points: float = 0.0
var peak_points: float = 0.0
var total_score: float = 0.0
var time: float = 0.0
var decay_timer: float = 0.0
var pause_timer: float = 0.0
var last_kill_weapon: String = ""
var consecutive_same_weapon: int = 0
var last_kill_time: float = -1000000.0
var event_occurred: bool = false
var event_key: String = ""
var event_points: float = 0.0
var last_event_key: String = ""
var last_event_points: float = 0.0
var kills: int = 0


func _init(p_config: StyleConfig) -> void:
	config = p_config


func reset() -> void:
	points = 0.0
	peak_points = 0.0
	total_score = 0.0
	time = 0.0
	decay_timer = 0.0
	pause_timer = 0.0
	last_kill_weapon = ""
	consecutive_same_weapon = 0
	last_kill_time = -1000000.0
	event_occurred = false
	event_key = ""
	event_points = 0.0
	last_event_key = ""
	last_event_points = 0.0
	kills = 0


func step(delta: float) -> void:
	event_occurred = false
	event_key = ""
	event_points = 0.0
	time += delta
	if pause_timer > 0.0:
		pause_timer = maxf(0.0, pause_timer - delta)
		decay_timer = 0.0
		return
	decay_timer += delta
	if decay_timer > config.decay_delay and points > 0.0:
		var excess: float = decay_timer - config.decay_delay
		var decay_time: float = minf(excess, delta)
		decay_timer = config.decay_delay + maxf(0.0, excess - decay_time)
		points = maxf(0.0, points - config.decay_rate * decay_time)


func register_kill(weapon_factor: float, weapon_id: String, airborne: bool, reflected: bool = false, enemy_factor: float = 1.0) -> float:
	var award: float = config.event_value("kill_base") * weapon_factor * enemy_factor
	var variety_applied: bool = false
	if last_kill_weapon.is_empty():
		consecutive_same_weapon = 1
	elif weapon_id != last_kill_weapon:
		award *= config.event_value("weapon_variety_multiplier")
		consecutive_same_weapon = 1
		variety_applied = true
	else:
		consecutive_same_weapon += 1
		if consecutive_same_weapon > 2:
			var penalty_steps: int = consecutive_same_weapon - 2
			var factor: float = maxf(
				config.event_value("repeat_weapon_floor"),
				1.0 - config.event_value("repeat_weapon_penalty") * float(penalty_steps)
			)
			award *= factor
	if airborne:
		award *= config.event_value("airborne_kill_multiplier")

	# Multi-kill is evaluated against the current rank before this kill's points are added.
	var rank_multiplier: float = multiplier()
	var multi_kill: bool = (time - last_kill_time) <= config.event_value("multi_kill_window") + 0.000001 and last_kill_time > -999999.0
	var multi_bonus: float = 0.0
	if multi_kill:
		multi_bonus = config.event_value("multi_kill_base") * rank_multiplier
	var reflected_bonus: float = config.event_value("reflected_kill_bonus") if reflected else 0.0
	var total_award: float = award + reflected_bonus + multi_bonus
	last_kill_weapon = weapon_id
	last_kill_time = time
	kills += 1
	var popup: String = "UI_STYLE_EVENT_KILL"
	if reflected:
		popup = "UI_STYLE_EVENT_REFLECTED_KILL"
	elif multi_kill:
		popup = "UI_STYLE_EVENT_MULTI_KILL"
	elif variety_applied:
		popup = "UI_STYLE_EVENT_VARIETY_KILL"
	_award(total_award, popup)
	return total_award


func register_parry() -> float:
	var award: float = config.event_value("parry")
	_award(award, "UI_STYLE_EVENT_PARRY")
	return award


func apply_damage() -> float:
	var penalty: float = points * config.event_value("damage_penalty")
	points = maxf(0.0, points - penalty)
	pause_timer = config.event_value("damage_decay_pause")
	decay_timer = 0.0
	return penalty


func _award(amount: float, popup_key: String) -> void:
	if amount <= 0.0:
		return
	var rank_multiplier: float = multiplier()
	total_score += amount * rank_multiplier
	points += amount
	peak_points = maxf(peak_points, points)
	decay_timer = 0.0
	pause_timer = 0.0
	event_occurred = true
	event_key = popup_key
	event_points = amount
	last_event_key = popup_key
	last_event_points = amount


func rank() -> Dictionary:
	return config.rank_for_points(points)


func rank_id() -> String:
	return String(rank().get("id", "coal"))


func rank_label_key() -> String:
	return String(rank().get("label_key", ""))


func peak_rank() -> Dictionary:
	return config.rank_for_points(peak_points)


func peak_rank_id() -> String:
	return String(peak_rank().get("id", "coal"))


func peak_rank_label_key() -> String:
	return String(peak_rank().get("label_key", ""))


func multiplier() -> float:
	return float(rank().get("multiplier", 1.0))


func dash_recharge_bonus() -> float:
	return float(rank().get("dash_recharge_bonus", 0.0))


func dash_recharge_rate() -> float:
	return 1.0 + dash_recharge_bonus()


func ammo_drop_bonus() -> float:
	return float(rank().get("ammo_drop_bonus", 0.0))


func health_drop_bonus() -> float:
	return float(rank().get("health_drop_bonus", 0.0))


func progress_to_next() -> float:
	var next: Dictionary = config.next_rank(points)
	if next.is_empty():
		return 1.0
	var current: Dictionary = rank()
	var lo: float = float(current.get("min_points", 0.0))
	var hi: float = float(next.get("min_points", lo + 1.0))
	if hi <= lo:
		return 1.0
	return clampf((points - lo) / (hi - lo), 0.0, 1.0)


func points_display() -> int:
	return int(round(points))


func peak_points_display() -> int:
	return int(round(peak_points))


func score_display() -> int:
	return int(round(total_score))


func grade() -> Dictionary:
	return config.grade_for_score(total_score)


func next_rank_min_points() -> float:
	var next: Dictionary = config.next_rank(points)
	if next.is_empty():
		return float(points)
	return float(next.get("min_points", points))
