class_name Pickup
extends RefCounted
## World pickup state (health, armor, ammo). Reused from a bounded LevelSim pool.

const PICKUP_RADIUS: float = 1.35

var active: bool = false
var kind: String = "health"
var amount: int = 10
var position: Vector3 = Vector3.ZERO
var age: float = 0.0
var from_drop: bool = false
var guaranteed: bool = false


func reset() -> void:
	active = false
	kind = "health"
	amount = 10
	position = Vector3.ZERO
	age = 0.0
	from_drop = false
	guaranteed = false


func configure(p_kind: String, p_amount: int, p_position: Vector3, p_from_drop: bool = false, p_guaranteed: bool = false) -> void:
	active = true
	kind = p_kind
	amount = p_amount
	position = p_position
	age = 0.0
	from_drop = p_from_drop
	guaranteed = p_guaranteed
