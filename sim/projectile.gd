class_name Projectile
extends RefCounted
## Pooled projectile state. Instances are reused by ProjectilePool.

var active: bool = false
var owner: String = "player"  # "player" or "enemy"
var weapon_id: String = ""
var visual: String = "orb"
var position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var radius: float = 0.2
var damage: float = 0.0
var splash_damage: float = 0.0
var splash_radius: float = 0.0
var inner_radius: float = 0.0
var lifetime: float = 3.0
var age: float = 0.0
var gravity: float = 0.0
var self_damage_scalar: float = 0.0
var self_knockback: float = 0.0
var enemy_knockback: float = 0.0
var parryable: bool = true
var reflected: bool = false
var cluster_count: int = 0
var cluster_speed: float = 0.0
var cluster_radius: float = 0.0
var cluster_damage: float = 0.0
var source_id: String = ""
var source_uid: int = -1
var hit_weapon_factor: float = 1.0
var enemy_style_factor: float = 1.0


func reset() -> void:
	active = false
	owner = "player"
	weapon_id = ""
	visual = "orb"
	position = Vector3.ZERO
	velocity = Vector3.ZERO
	radius = 0.2
	damage = 0.0
	splash_damage = 0.0
	splash_radius = 0.0
	inner_radius = 0.0
	lifetime = 3.0
	age = 0.0
	gravity = 0.0
	self_damage_scalar = 0.0
	self_knockback = 0.0
	enemy_knockback = 0.0
	parryable = true
	reflected = false
	cluster_count = 0
	cluster_speed = 0.0
	cluster_radius = 0.0
	cluster_damage = 0.0
	source_id = ""
	source_uid = -1
	hit_weapon_factor = 1.0
	enemy_style_factor = 1.0


func apply_params(params: Dictionary) -> void:
	reset()
	active = true
	owner = String(params.get("owner", "player"))
	weapon_id = String(params.get("weapon_id", ""))
	visual = String(params.get("visual", "orb"))
	position = params.get("position", Vector3.ZERO)
	velocity = params.get("velocity", Vector3.ZERO)
	radius = float(params.get("radius", 0.2))
	damage = float(params.get("damage", 0.0))
	splash_damage = float(params.get("splash_damage", 0.0))
	splash_radius = float(params.get("splash_radius", 0.0))
	inner_radius = float(params.get("inner_radius", 0.0))
	lifetime = float(params.get("lifetime", 3.0))
	gravity = float(params.get("gravity", 0.0))
	self_damage_scalar = float(params.get("self_damage_scalar", 0.0))
	self_knockback = float(params.get("self_knockback", 0.0))
	enemy_knockback = float(params.get("enemy_knockback", 0.0))
	parryable = bool(params.get("parryable", true))
	reflected = bool(params.get("reflected", false))
	cluster_count = int(params.get("cluster_count", 0))
	cluster_speed = float(params.get("cluster_speed", 0.0))
	cluster_radius = float(params.get("cluster_radius", 0.0))
	cluster_damage = float(params.get("cluster_damage", 0.0))
	source_id = String(params.get("source_id", ""))
	source_uid = int(params.get("source_uid", -1))
	hit_weapon_factor = float(params.get("hit_weapon_factor", 1.0))
	enemy_style_factor = float(params.get("enemy_style_factor", 1.0))
	age = 0.0
