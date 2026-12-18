class_name ProjectilePool
extends RefCounted
## Fixed-capacity projectile pool (docs/GAME_SPEC.md REQ-COMBAT-008, REQ-TECH-006).

const DEFAULT_CAPACITY: int = 128
const TYPICAL_ACTIVE_BUDGET: int = 64

var items: Array[Projectile] = []
var capacity: int = DEFAULT_CAPACITY
var dropped_spawns: int = 0


func _init(p_capacity: int = DEFAULT_CAPACITY) -> void:
	capacity = maxi(1, p_capacity)
	for _i: int in capacity:
		items.append(Projectile.new())


func spawn(params: Dictionary) -> Projectile:
	for item: Projectile in items:
		if not item.active:
			item.apply_params(params)
			return item
	dropped_spawns += 1
	return null


func active_count() -> int:
	var count: int = 0
	for item: Projectile in items:
		if item.active:
			count += 1
	return count


func clear() -> void:
	for item: Projectile in items:
		if item.active:
			item.reset()


func active_items() -> Array[Projectile]:
	var result: Array[Projectile] = []
	for item: Projectile in items:
		if item.active:
			result.append(item)
	return result
