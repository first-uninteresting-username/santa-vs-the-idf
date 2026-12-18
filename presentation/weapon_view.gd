class_name WeaponView
extends Node3D
## First-person procedural low-poly weapon viewmodel: distinct silhouettes, recoil,
## muzzle flash, switch/draw motion, parry swing, and visible Rail charge glow.

const BASE_POSITION: Vector3 = Vector3(0.30, -0.25, -0.52)

var settings: SettingsService = null
var weapon_id: String = ""
var _model_root: Node3D
var _muzzle_flash: MeshInstance3D
var _glow_materials: Array[StandardMaterial3D] = []
var _muzzle_local: Vector3 = Vector3(0.0, 0.02, -0.72)
var _recoil: float = 0.0
var _flash_timer: float = 0.0
var _switch_anim: float = 0.0
var _parry_anim: float = 0.0
var _parry_power: float = 1.0
var _charge: float = 0.0
var _bob_phase: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	_model_root = Node3D.new()
	_model_root.name = "Model"
	add_child(_model_root)
	_build_muzzle_flash()
	position = BASE_POSITION


func set_weapon(def: WeaponDef) -> void:
	if def == null:
		return
	if def.id == weapon_id:
		return
	weapon_id = def.id
	_rebuild(def)


func _rebuild(def: WeaponDef) -> void:
	if _model_root == null:
		return
	for child: Node in _model_root.get_children():
		child.queue_free()
	_glow_materials.clear()
	match def.id:
		"WPN-SHOTGUN":
			_build_shotgun()
			_muzzle_local = Vector3(0.0, 0.02, -0.80)
		"WPN-LAUNCHER":
			_build_launcher()
			_muzzle_local = Vector3(0.0, 0.06, -0.78)
		"WPN-RAIL":
			_build_rail()
			_muzzle_local = Vector3(0.0, 0.02, -0.94)
		_:
			_build_carbine()
			_muzzle_local = Vector3(0.0, 0.02, -0.67)
	if _muzzle_flash != null:
		_muzzle_flash.position = _muzzle_local


func _build_muzzle_flash() -> void:
	_muzzle_flash = MeshInstance3D.new()
	_muzzle_flash.name = "MuzzleFlash"
	var mesh := SphereMesh.new()
	mesh.radius = 0.075
	mesh.height = 0.15
	mesh.radial_segments = 8
	mesh.rings = 4
	var material := _make_material(Color(1.0, 0.78, 0.32))
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = Color(1.0, 0.72, 0.25)
	material.emission_energy_multiplier = 4.0
	mesh.material = material
	_muzzle_flash.mesh = mesh
	_muzzle_flash.visible = false
	add_child(_muzzle_flash)


func _build_carbine() -> void:
	var red := Color(0.86, 0.2, 0.19)
	var white := Color(0.93, 0.93, 0.9)
	var dark := Color(0.16, 0.18, 0.21)
	_add_box(_model_root, Vector3(0.15, 0.13, 0.26), Vector3(0.0, 0.0, -0.12), white)
	_add_box(_model_root, Vector3(0.17, 0.035, 0.22), Vector3(0.0, 0.07, -0.1), red)
	_add_cylinder(_model_root, 0.035, 0.54, Vector3(0.0, 0.02, -0.44), Vector3(90.0, 0.0, 0.0), red)
	for i: int in 3:
		_add_cylinder(_model_root, 0.041, 0.045, Vector3(0.0, 0.02, -0.27 - float(i) * 0.16), Vector3(90.0, 0.0, 0.0), white)
	# Candy-cane hook at the muzzle.
	_add_cylinder(_model_root, 0.028, 0.12, Vector3(0.0, 0.09, -0.68), Vector3(0.0, 0.0, 0.0), red)
	_add_box(_model_root, Vector3(0.08, 0.05, 0.10), Vector3(-0.03, 0.15, -0.68), white)
	_add_box(_model_root, Vector3(0.07, 0.14, 0.08), Vector3(0.0, -0.11, 0.02), dark)
	_add_box(_model_root, Vector3(0.09, 0.15, 0.18), Vector3(0.0, -0.03, 0.11), red)
	_add_box(_model_root, Vector3(0.04, 0.05, 0.10), Vector3(0.0, 0.095, -0.07), dark)


func _build_shotgun() -> void:
	var steel := Color(0.24, 0.27, 0.31)
	var orange := Color(0.86, 0.53, 0.18)
	var dark := Color(0.12, 0.13, 0.15)
	_add_cylinder(_model_root, 0.042, 0.56, Vector3(-0.048, 0.02, -0.48), Vector3(90.0, 0.0, 0.0), steel)
	_add_cylinder(_model_root, 0.042, 0.56, Vector3(0.048, 0.02, -0.48), Vector3(90.0, 0.0, 0.0), steel)
	_add_box(_model_root, Vector3(0.19, 0.13, 0.24), Vector3(0.0, 0.0, -0.12), orange)
	_add_box(_model_root, Vector3(0.17, 0.085, 0.16), Vector3(0.0, -0.045, -0.3), dark)
	_add_box(_model_root, Vector3(0.15, 0.17, 0.28), Vector3(0.0, -0.045, 0.14), orange)
	_add_box(_model_root, Vector3(0.08, 0.06, 0.14), Vector3(0.0, 0.095, -0.12), dark)


func _build_launcher() -> void:
	var green := Color(0.2, 0.47, 0.36)
	var gold := Color(0.9, 0.72, 0.27)
	var dark := Color(0.15, 0.17, 0.19)
	_add_cylinder(_model_root, 0.095, 0.58, Vector3(0.0, 0.03, -0.35), Vector3(90.0, 0.0, 0.0), green)
	_add_cylinder(_model_root, 0.115, 0.075, Vector3(0.0, 0.03, -0.65), Vector3(90.0, 0.0, 0.0), gold)
	_add_cylinder(_model_root, 0.105, 0.06, Vector3(0.0, 0.03, -0.06), Vector3(90.0, 0.0, 0.0), gold)
	_add_box(_model_root, Vector3(0.18, 0.16, 0.22), Vector3(0.0, -0.02, 0.07), dark)
	_add_box(_model_root, Vector3(0.07, 0.15, 0.08), Vector3(0.0, -0.14, 0.07), dark)
	# Antler-like fork silhouette.
	_add_box(_model_root, Vector3(0.035, 0.2, 0.035), Vector3(-0.13, 0.15, -0.48), gold)
	_add_box(_model_root, Vector3(0.035, 0.2, 0.035), Vector3(0.13, 0.15, -0.48), gold)
	_add_box(_model_root, Vector3(0.12, 0.035, 0.035), Vector3(-0.17, 0.25, -0.48), gold)
	_add_box(_model_root, Vector3(0.12, 0.035, 0.035), Vector3(0.17, 0.25, -0.48), gold)
	_add_box(_model_root, Vector3(0.045, 0.06, 0.16), Vector3(0.0, 0.14, -0.33), dark)


func _build_rail() -> void:
	var cyan := Color(0.25, 0.78, 0.9)
	var steel := Color(0.2, 0.24, 0.29)
	var gold := Color(0.93, 0.78, 0.32)
	_add_box(_model_root, Vector3(0.13, 0.12, 0.32), Vector3(0.0, 0.0, -0.1), steel)
	_add_cylinder(_model_root, 0.028, 0.72, Vector3(0.0, 0.02, -0.52), Vector3(90.0, 0.0, 0.0), steel)
	for i: int in 4:
		var glow := _add_cylinder(_model_root, 0.062, 0.045, Vector3(0.0, 0.02, -0.28 - float(i) * 0.14), Vector3(90.0, 0.0, 0.0), cyan)
		_glow_materials.append(glow)
	var bell := _add_sphere(_model_root, 0.085, Vector3(0.0, 0.02, -0.88), gold)
	_glow_materials.append(bell)
	_add_box(_model_root, Vector3(0.08, 0.14, 0.09), Vector3(0.0, -0.11, 0.02), steel)
	_add_box(_model_root, Vector3(0.11, 0.16, 0.22), Vector3(0.0, -0.02, 0.14), cyan)
	_add_box(_model_root, Vector3(0.06, 0.08, 0.12), Vector3(0.0, 0.095, -0.06), steel)


func _make_material(color: Color, emission_strength: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.55
	material.metallic = 0.25
	if emission_strength > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission_strength
	return material


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, emission: float = 0.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _make_material(color, emission)
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)
	return instance


func _add_cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, rot_deg: Vector3, color: Color, emission: float = 0.0) -> StandardMaterial3D:
	var instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 2
	var material := _make_material(color, 0.35 if emission > 0.0 else 0.0)
	mesh.material = material
	instance.mesh = mesh
	instance.position = pos
	instance.rotation_degrees = rot_deg
	parent.add_child(instance)
	return material


func _add_sphere(parent: Node3D, radius: float, pos: Vector3, color: Color) -> StandardMaterial3D:
	var instance := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	var material := _make_material(color, 0.35)
	mesh.material = material
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)
	return material


func on_fire(is_alt: bool = false) -> void:
	_recoil = minf(_recoil + (0.95 if is_alt else 0.65), 1.4)
	_flash_timer = 0.055
	if _muzzle_flash != null:
		_muzzle_flash.visible = true
		_muzzle_flash.scale = Vector3.ONE * (1.4 if is_alt else 1.0)


func on_switch() -> void:
	_switch_anim = 1.0


func on_parry(success: bool) -> void:
	_parry_anim = 1.0
	_parry_power = 1.0 if success else 0.6


func set_charge(progress: float) -> void:
	_charge = clampf(progress, 0.0, 1.0)
	for material: StandardMaterial3D in _glow_materials:
		material.emission_energy_multiplier = 0.35 + _charge * 3.0


func reset_pose() -> void:
	_recoil = 0.0
	_switch_anim = 0.0
	_parry_anim = 0.0
	_flash_timer = 0.0
	_charge = 0.0
	if _muzzle_flash != null:
		_muzzle_flash.visible = false


func update_view(delta: float, move_speed: float, grounded: bool, settings_ref: SettingsService) -> void:
	_time += delta
	settings = settings_ref
	_recoil = move_toward(_recoil, 0.0, delta * 8.5)
	_flash_timer = maxf(0.0, _flash_timer - delta)
	_switch_anim = move_toward(_switch_anim, 0.0, delta * 8.0)
	_parry_anim = move_toward(_parry_anim, 0.0, delta * 6.5)
	if _muzzle_flash != null:
		_muzzle_flash.visible = _flash_timer > 0.0
	var bob_offset := Vector3.ZERO
	if settings != null and settings.head_bob_enabled and grounded and move_speed > 0.5:
		_bob_phase += delta * move_speed * 1.35
		bob_offset = Vector3(cos(_bob_phase) * 0.012, sin(_bob_phase * 2.0) * 0.012, 0.0)
	else:
		bob_offset = Vector3(sin(_time * 1.4) * 0.003, cos(_time * 1.9) * 0.004, 0.0)
	var switch_drop: float = sin(_switch_anim * PI) * 0.28
	var parry_offset: float = sin(_parry_anim * PI) * _parry_power
	var pos: Vector3 = BASE_POSITION + bob_offset
	pos.z += _recoil * 0.075
	pos.y -= switch_drop
	pos.y -= _recoil * 0.012
	pos.x -= parry_offset * 0.24
	pos.y += parry_offset * 0.08
	position = pos
	rotation = Vector3(
		_recoil * 0.07 - parry_offset * 0.35 + switch_drop * 0.6,
		-parry_offset * 0.55,
		parry_offset * 0.35
	)
