class_name EnemyVisual
extends Node3D
## Procedural low-poly enemy/boss presentation with silhouette-first readability,
## state animation, telegraph indicator, weak-point marker, and boss-specific parts.

var def: EnemyDef
var _model_root: Node3D
var _telegraph_label: Label3D
var _weak_label: Label3D
var _spawn_effect: MeshInstance3D
var _shield_root: Node3D
var _shield_body: Node3D
var _vent_mesh: MeshInstance3D
var _core_mesh: MeshInstance3D
var _plate_nodes: Array[MeshInstance3D] = []
var _weak_marker: MeshInstance3D
var _materials: Array[StandardMaterial3D] = []
var _material_base_emission: Array[Dictionary] = []

var prev_position: Vector3 = Vector3.ZERO
var curr_position: Vector3 = Vector3.ZERO
var prev_yaw: float = 0.0
var curr_yaw: float = 0.0
var _state: StringName = &"spawn"
var _state_timer: float = 0.0
var _telegraph_total: float = 0.5
var _weak_exposed: bool = false
var _invulnerable: bool = true
var _phase_transition_left: float = 0.0
var _shield_rotation: float = 0.0
var _plates_remaining: int = 0
var _core_exposed: bool = false
var _vent_expose_left: float = 0.0
var _shield_broken: bool = false
var _flash_left: float = 0.0
var _time: float = 0.0
var _dead: bool = false


func configure(p_def: EnemyDef, spawn_position: Vector3) -> void:
	def = p_def
	prev_position = spawn_position
	curr_position = spawn_position
	position = spawn_position
	_build_model()
	_build_markers()


func _build_model() -> void:
	_model_root = Node3D.new()
	_model_root.name = "Model"
	add_child(_model_root)
	_materials.clear()
	_material_base_emission.clear()
	match def.id:
		"EN-TROOPER":
			_build_trooper()
		"EN-SHIELD":
			_build_shield()
		"EN-DRONE":
			_build_drone()
		"EN-MORTAR":
			_build_mortar()
		"EN-HOUND":
			_build_hound()
		"EN-OFFICER":
			_build_officer()
		"BOSS-NEGA-SANTA":
			_build_boss_negasanta()
		"BOSS-IRON-DOME":
			_build_boss_irondome()
		"BOSS-ORBITAL-LANCE":
			_build_boss_orbitallance()
		_:
			_add_box(_model_root, Vector3(0.8, 1.8, 0.6), Vector3(0.0, 0.9, 0.0), Color(0.7, 0.2, 0.2))


func _build_markers() -> void:
	_telegraph_label = Label3D.new()
	_telegraph_label.text = "!"
	_telegraph_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_telegraph_label.no_depth_test = true
	_telegraph_label.font_size = 110
	_telegraph_label.pixel_size = 0.006
	_telegraph_label.outline_size = 14
	_telegraph_label.modulate = Color(1.0, 0.86, 0.25)
	_telegraph_label.outline_modulate = Color(0.08, 0.05, 0.02)
	_telegraph_label.position = Vector3(0.0, def.height + 0.55, 0.0)
	_telegraph_label.visible = false
	add_child(_telegraph_label)

	_weak_label = Label3D.new()
	_weak_label.text = tr("UI_WORLD_WEAK_POINT")
	_weak_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_weak_label.no_depth_test = true
	_weak_label.font_size = 56
	_weak_label.pixel_size = 0.0055
	_weak_label.outline_size = 10
	_weak_label.modulate = Color(0.55, 0.95, 1.0)
	_weak_label.outline_modulate = Color(0.02, 0.08, 0.12)
	_weak_label.position = Vector3(0.0, def.height + 0.25, 0.0)
	_weak_label.visible = false
	add_child(_weak_label)

	_spawn_effect = MeshInstance3D.new()
	var effect_mesh := CylinderMesh.new()
	effect_mesh.top_radius = maxf(def.radius * 1.6, 0.7)
	effect_mesh.bottom_radius = maxf(def.radius * 2.4, 1.0)
	effect_mesh.height = 0.08
	effect_mesh.radial_segments = 20
	var effect_material := StandardMaterial3D.new()
	effect_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	effect_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	effect_material.albedo_color = Color(1.0, 0.35, 0.25, 0.55)
	effect_material.emission_enabled = true
	effect_material.emission = Color(1.0, 0.25, 0.2)
	effect_material.emission_energy_multiplier = 1.5
	effect_mesh.material = effect_material
	_spawn_effect.mesh = effect_mesh
	_spawn_effect.position = Vector3(0.0, 0.06, 0.0)
	_spawn_effect.visible = false
	add_child(_spawn_effect)


func _build_trooper() -> void:
	var coat := Color(0.18, 0.27, 0.42)
	var red := Color(0.78, 0.17, 0.16)
	var white := Color(0.9, 0.9, 0.85)
	var dark := Color(0.11, 0.12, 0.14)
	var gold := Color(0.88, 0.72, 0.28)
	_add_box(_model_root, Vector3(0.16, 0.65, 0.18), Vector3(-0.15, 0.33, 0.0), dark)
	_add_box(_model_root, Vector3(0.16, 0.65, 0.18), Vector3(0.15, 0.33, 0.0), dark)
	_add_box(_model_root, Vector3(0.52, 0.62, 0.32), Vector3(0.0, 1.05, 0.0), coat)
	_add_box(_model_root, Vector3(0.54, 0.09, 0.34), Vector3(0.0, 0.78, 0.0), red)
	_add_box(_model_root, Vector3(0.12, 0.2, 0.3), Vector3(-0.3, 1.15, 0.0), gold)
	_add_cylinder(_model_root, 0.18, 0.28, Vector3(0.0, 1.54, 0.0), Vector3.ZERO, white)
	_add_cylinder(_model_root, 0.17, 0.34, Vector3(0.0, 1.82, 0.0), Vector3.ZERO, red)
	_add_cylinder(_model_root, 0.185, 0.07, Vector3(0.0, 1.67, 0.0), Vector3.ZERO, gold)
	_add_box(_model_root, Vector3(0.08, 0.08, 0.72), Vector3(0.3, 1.12, -0.28), dark)
	_add_box(_model_root, Vector3(0.06, 0.06, 0.18), Vector3(0.3, 1.12, -0.68), red)


func _build_shield() -> void:
	var armor := Color(0.24, 0.29, 0.35)
	var red := Color(0.78, 0.16, 0.14)
	var dark := Color(0.1, 0.11, 0.13)
	var gold := Color(0.88, 0.74, 0.3)
	_add_box(_model_root, Vector3(0.2, 0.62, 0.22), Vector3(-0.17, 0.31, 0.0), dark)
	_add_box(_model_root, Vector3(0.2, 0.62, 0.22), Vector3(0.17, 0.31, 0.0), dark)
	_add_box(_model_root, Vector3(0.64, 0.72, 0.4), Vector3(0.0, 1.12, 0.0), armor)
	_add_cylinder(_model_root, 0.2, 0.28, Vector3(0.0, 1.68, 0.0), Vector3.ZERO, Color(0.4, 0.45, 0.5))
	_shield_body = Node3D.new()
	_model_root.add_child(_shield_body)
	_add_box(_shield_body, Vector3(1.08, 1.72, 0.14), Vector3(0.0, 1.02, -0.46), armor)
	_add_box(_shield_body, Vector3(1.1, 0.24, 0.16), Vector3(0.0, 1.38, -0.48), red)
	_add_box(_shield_body, Vector3(0.24, 1.6, 0.16), Vector3(0.0, 1.02, -0.48), red)
	_add_cylinder(_shield_body, 0.18, 0.08, Vector3(0.0, 1.05, -0.56), Vector3(90.0, 0.0, 0.0), gold)


func _build_drone() -> void:
	var body := Color(0.2, 0.23, 0.28)
	var ice := Color(0.75, 0.9, 0.96)
	var orange := Color(1.0, 0.48, 0.15)
	var cy := 0.35
	_add_box(_model_root, Vector3(0.62, 0.16, 0.18), Vector3(0.0, cy, 0.0), body)
	_add_box(_model_root, Vector3(0.18, 0.16, 0.62), Vector3(0.0, cy, 0.0), body)
	for x: float in [-0.46, 0.46]:
		_add_cylinder(_model_root, 0.19, 0.05, Vector3(x, cy + 0.08, 0.0), Vector3.ZERO, ice)
	for z: float in [-0.46, 0.46]:
		_add_cylinder(_model_root, 0.17, 0.05, Vector3(0.0, cy + 0.08, z), Vector3.ZERO, ice)
	_add_sphere(_model_root, 0.25, Vector3(0.0, cy, 0.0), body)
	_add_sphere(_model_root, 0.12, Vector3(0.0, cy - 0.02, -0.26), orange, true)


func _build_mortar() -> void:
	var green := Color(0.2, 0.4, 0.3)
	var dark := Color(0.13, 0.14, 0.16)
	var gold := Color(0.86, 0.7, 0.3)
	_add_box(_model_root, Vector3(0.5, 0.8, 0.46), Vector3(0.0, 0.55, 0.05), green)
	_add_box(_model_root, Vector3(0.2, 0.45, 0.22), Vector3(-0.17, 0.23, 0.06), dark)
	_add_box(_model_root, Vector3(0.2, 0.45, 0.22), Vector3(0.17, 0.23, 0.06), dark)
	_add_cylinder(_model_root, 0.17, 0.2, Vector3(0.0, 1.05, 0.02), Vector3.ZERO, Color(0.85, 0.78, 0.68))
	_add_cylinder(_model_root, 0.19, 0.16, Vector3(0.0, 1.22, 0.02), Vector3.ZERO, green)
	_add_cylinder(_model_root, 0.15, 0.8, Vector3(0.0, 1.08, -0.28), Vector3(62.0, 0.0, 0.0), dark)
	_add_cylinder(_model_root, 0.18, 0.1, Vector3(0.0, 1.42, -0.54), Vector3(62.0, 0.0, 0.0), gold)
	_add_box(_model_root, Vector3(0.7, 0.12, 0.7), Vector3(0.0, 0.06, 0.0), dark)


func _build_hound() -> void:
	var ice := Color(0.55, 0.72, 0.82)
	var dark := Color(0.16, 0.2, 0.25)
	var frost := Color(0.88, 0.96, 1.0)
	_add_box(_model_root, Vector3(0.62, 0.38, 0.95), Vector3(0.0, 0.54, 0.05), ice)
	for x: float in [-0.24, 0.24]:
		for z: float in [-0.28, 0.34]:
			_add_box(_model_root, Vector3(0.14, 0.45, 0.16), Vector3(x, 0.23, z), dark)
	_add_box(_model_root, Vector3(0.38, 0.32, 0.42), Vector3(0.0, 0.68, -0.56), ice)
	_add_box(_model_root, Vector3(0.24, 0.17, 0.28), Vector3(0.0, 0.58, -0.82), dark)
	_add_box(_model_root, Vector3(0.1, 0.24, 0.08), Vector3(-0.14, 0.92, -0.5), frost)
	_add_box(_model_root, Vector3(0.1, 0.24, 0.08), Vector3(0.14, 0.92, -0.5), frost)
	_add_box(_model_root, Vector3(0.12, 0.12, 0.42), Vector3(0.0, 0.67, 0.66), dark)
	_add_sphere(_model_root, 0.07, Vector3(-0.1, 0.68, -0.86), Color(1.0, 0.4, 0.2), true)
	_add_sphere(_model_root, 0.07, Vector3(0.1, 0.68, -0.86), Color(1.0, 0.4, 0.2), true)


func _build_officer() -> void:
	var teal := Color(0.12, 0.32, 0.34)
	var dark := Color(0.11, 0.13, 0.15)
	var gold := Color(0.9, 0.75, 0.3)
	var cyan := Color(0.3, 0.9, 0.95)
	_add_box(_model_root, Vector3(0.15, 0.72, 0.17), Vector3(-0.14, 0.36, 0.0), dark)
	_add_box(_model_root, Vector3(0.15, 0.72, 0.17), Vector3(0.14, 0.36, 0.0), dark)
	_add_box(_model_root, Vector3(0.44, 0.66, 0.28), Vector3(0.0, 1.1, 0.0), teal)
	_add_box(_model_root, Vector3(0.46, 0.09, 0.3), Vector3(0.0, 0.82, 0.0), gold)
	_add_cylinder(_model_root, 0.17, 0.28, Vector3(0.0, 1.58, 0.0), Vector3.ZERO, Color(0.85, 0.8, 0.72))
	_add_cylinder(_model_root, 0.2, 0.12, Vector3(0.0, 1.8, 0.0), Vector3.ZERO, teal)
	_add_box(_model_root, Vector3(0.32, 0.52, 0.2), Vector3(0.0, 1.25, 0.24), dark)
	_add_cylinder(_model_root, 0.035, 1.1, Vector3(0.18, 2.22, 0.24), Vector3.ZERO, dark)
	_add_sphere(_model_root, 0.08, Vector3(0.18, 2.8, 0.24), cyan, true)


func _build_boss_negasanta() -> void:
	var charcoal := Color(0.12, 0.12, 0.15)
	var crimson := Color(0.62, 0.1, 0.12)
	var bone := Color(0.88, 0.86, 0.82)
	var gold := Color(0.9, 0.72, 0.25)
	var cyan := Color(0.3, 0.85, 1.0)
	_add_box(_model_root, Vector3(0.32, 0.85, 0.36), Vector3(-0.27, 0.43, 0.0), charcoal)
	_add_box(_model_root, Vector3(0.32, 0.85, 0.36), Vector3(0.27, 0.43, 0.0), charcoal)
	_add_box(_model_root, Vector3(0.95, 1.05, 0.62), Vector3(0.0, 1.35, 0.0), crimson)
	_add_box(_model_root, Vector3(0.98, 0.18, 0.65), Vector3(0.0, 0.86, 0.0), charcoal)
	_add_box(_model_root, Vector3(1.1, 0.2, 0.5), Vector3(0.0, 1.72, 0.1), charcoal)
	_add_box(_model_root, Vector3(0.94, 0.14, 0.64), Vector3(0.0, 1.48, 0.0), bone)
	_add_box(_model_root, Vector3(0.22, 0.22, 0.68), Vector3(0.58, 1.25, -0.18), charcoal)
	_add_cylinder(_model_root, 0.19, 0.26, Vector3(0.58, 1.25, -0.6), Vector3(90.0, 0.0, 0.0), crimson)
	_add_cylinder(_model_root, 0.25, 0.32, Vector3(0.0, 2.0, 0.0), Vector3.ZERO, bone)
	_add_cylinder(_model_root, 0.24, 0.5, Vector3(0.0, 2.42, 0.0), Vector3.ZERO, charcoal)
	_add_cylinder(_model_root, 0.26, 0.1, Vector3(0.0, 2.2, 0.0), Vector3.ZERO, gold)
	_add_box(_model_root, Vector3(0.14, 0.55, 0.14), Vector3(-0.46, 2.2, 0.0), charcoal)
	_add_box(_model_root, Vector3(0.14, 0.55, 0.14), Vector3(0.46, 2.2, 0.0), charcoal)
	_add_box(_model_root, Vector3(0.26, 0.14, 0.14), Vector3(-0.58, 2.44, 0.0), bone)
	_add_box(_model_root, Vector3(0.26, 0.14, 0.14), Vector3(0.58, 2.44, 0.0), bone)
	_weak_marker = _add_box(_model_root, Vector3(0.34, 0.34, 0.12), Vector3(0.0, 1.38, -0.36), cyan, true)
	_weak_marker.visible = false


func _build_boss_irondome() -> void:
	var steel := Color(0.26, 0.3, 0.36)
	var dark := Color(0.12, 0.14, 0.17)
	var red := Color(0.76, 0.18, 0.16)
	var orange := Color(1.0, 0.5, 0.12)
	_add_cylinder(_model_root, 1.55, 0.5, Vector3(0.0, 0.25, 0.0), Vector3.ZERO, dark)
	_add_cylinder(_model_root, 1.15, 0.35, Vector3(0.0, 0.62, 0.0), Vector3.ZERO, steel)
	var dome := _add_sphere(_model_root, 1.2, Vector3(0.0, 1.35, 0.0), steel)
	_add_cylinder(_model_root, 0.2, 0.24, Vector3(0.0, 2.62, 0.0), Vector3.ZERO, red)
	_shield_root = Node3D.new()
	_model_root.add_child(_shield_root)
	for i: int in 3:
		var panel_holder := Node3D.new()
		_shield_root.add_child(panel_holder)
		_add_box(panel_holder, Vector3(0.16, 1.85, 1.2), Vector3(0.0, 1.35, 0.0), Color(0.2, 0.35, 0.5))
		_add_box(panel_holder, Vector3(0.2, 0.16, 1.22), Vector3(0.0, 1.65, 0.0), red)
	_vent_mesh = _add_box(_model_root, Vector3(0.65, 0.5, 0.3), Vector3(0.0, 1.55, -1.12), orange, true)
	_vent_mesh.visible = false
	_weak_marker = _vent_mesh


func _build_boss_orbitallance() -> void:
	var steel := Color(0.24, 0.28, 0.35)
	var dark := Color(0.1, 0.12, 0.16)
	var cyan := Color(0.28, 0.85, 1.0)
	var gold := Color(0.9, 0.75, 0.3)
	_add_cylinder(_model_root, 0.52, 2.2, Vector3(0.0, 1.35, 0.0), Vector3.ZERO, steel)
	_add_cylinder(_model_root, 0.28, 0.5, Vector3(0.0, 0.25, 0.0), Vector3.ZERO, dark)
	_add_cylinder(_model_root, 0.12, 1.5, Vector3(0.0, 3.15, 0.0), Vector3.ZERO, gold)
	_add_sphere(_model_root, 0.22, Vector3(0.0, 3.95, 0.0), cyan, true)
	_add_box(_model_root, Vector3(1.8, 0.2, 0.35), Vector3(0.0, 2.15, 0.0), dark)
	_add_box(_model_root, Vector3(0.3, 0.5, 0.5), Vector3(-0.95, 2.15, 0.0), steel)
	_add_box(_model_root, Vector3(0.3, 0.5, 0.5), Vector3(0.95, 2.15, 0.0), steel)
	_core_mesh = _add_sphere(_model_root, 0.44, Vector3(0.0, 1.5, -0.78), cyan, true)
	_core_mesh.visible = false
	_plate_nodes.clear()
	for i: int in 3:
		var x_pos: float = (float(i) - 1.0) * 0.72
		var y_pos: float = 1.5 if i != 1 else 2.08
		var plate := _add_box(_model_root, Vector3(0.68, 0.82, 0.18), Vector3(x_pos, y_pos, -0.64), dark)
		_add_box(plate, Vector3(0.5, 0.16, 0.2), Vector3(0.0, 0.15, -0.02), gold)
		_plate_nodes.append(plate)
	_weak_marker = _core_mesh


func push_tick(enemy: EnemyAI) -> void:
	prev_position = curr_position
	prev_yaw = curr_yaw
	curr_position = enemy.position
	curr_yaw = enemy.yaw
	_state = enemy.state
	_state_timer = enemy.state_timer
	_telegraph_total = maxf(enemy.def.telegraph_time, 0.01)
	_weak_exposed = enemy.is_weak_point_exposed()
	_invulnerable = enemy.invulnerable
	_phase_transition_left = enemy.phase_transition_left
	_shield_rotation = enemy.shield_rotation
	_plates_remaining = enemy.plates_remaining
	_core_exposed = enemy.core_exposed
	_vent_expose_left = enemy.vent_expose_left
	_shield_broken = enemy.shield_broken


func flash() -> void:
	_flash_left = 0.10
	for material: StandardMaterial3D in _materials:
		material.emission_enabled = true
		material.emission = Color(1.0, 0.92, 0.65)
		material.emission_energy_multiplier = 1.8


func mark_dead() -> void:
	_dead = true


func _process(delta: float) -> void:
	_time += delta
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_restore_materials()


func _restore_materials() -> void:
	for i: int in _materials.size():
		var material: StandardMaterial3D = _materials[i]
		var base: Dictionary = _material_base_emission[i]
		material.emission_enabled = bool(base["enabled"])
		material.emission = base["emission"]
		material.emission_energy_multiplier = float(base["energy"])


func interpolate(alpha: float) -> void:
	if _dead:
		return
	position = prev_position.lerp(curr_position, alpha)
	rotation.y = lerp_angle(prev_yaw, curr_yaw, alpha)
	var telegraph: bool = _state == EnemyAI.STATE_TELEGRAPH
	var spawn: bool = _state == EnemyAI.STATE_SPAWN
	var stagger: bool = _state == EnemyAI.STATE_STAGGER
	var attack: bool = _state == EnemyAI.STATE_ATTACK
	_telegraph_label.visible = telegraph
	_weak_label.visible = _weak_exposed and not telegraph
	_spawn_effect.visible = spawn or (_invulnerable and _phase_transition_left > 0.0)
	if _spawn_effect.visible:
		var pulse: float = 0.85 + 0.2 * sin(_time * 9.0)
		_spawn_effect.scale = Vector3(pulse, 1.0, pulse)
		_spawn_effect.rotation.y = _time * 2.0
	if telegraph:
		var prog: float = clampf(1.0 - _state_timer / _telegraph_total, 0.0, 1.0)
		_telegraph_label.position.y = def.height + 0.55 + 0.12 * sin(_time * 16.0)
		_telegraph_label.scale = Vector3.ONE * (1.0 + 0.25 * prog)
		_model_root.position.z = 0.12 * prog
	elif attack:
		_model_root.position.z = -0.18
	elif stagger:
		_model_root.rotation.z = sin(_time * 12.0) * 0.16
		_model_root.position.z = 0.0
	else:
		_model_root.rotation.z = 0.0
		_model_root.position.z = 0.0
	var target_scale: Vector3 = Vector3.ONE
	if spawn:
		var spawn_progress: float = clampf(1.0 - _state_timer / maxf(spawn_duration(), 0.01), 0.0, 1.0)
		target_scale = Vector3.ONE * lerpf(0.25, 1.0, spawn_progress)
	_model_root.scale = target_scale
	if _shield_body != null:
		_shield_body.visible = not _shield_broken
	if _shield_root != null:
		for i: int in _shield_root.get_child_count():
			var offset_angle: float = PI + (float(i) - 1.0) * 1.05
			var angle: float = _shield_rotation + offset_angle
			var holder: Node3D = _shield_root.get_child(i) as Node3D
			holder.position = Vector3(cos(angle) * 1.75, 0.0, sin(angle) * 1.75)
			holder.rotation.y = -angle + PI * 0.5
	if _vent_mesh != null and def.id == "BOSS-IRON-DOME":
		_vent_mesh.visible = _vent_expose_left > 0.0 and _phase_transition_left <= 0.0
	if _core_mesh != null and def.id == "BOSS-ORBITAL-LANCE":
		_core_mesh.visible = _core_exposed
		_core_mesh.rotation.y = _time * 2.0
	if not _plate_nodes.is_empty():
		for i: int in _plate_nodes.size():
			_plate_nodes[i].visible = i < _plates_remaining


func spawn_duration() -> float:
	return 1.0 if def.is_boss else 0.6


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, emissive: bool = false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := _make_material(color, emissive)
	mesh.material = material
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)
	return instance


func _add_cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, rot_deg: Vector3, color: Color, emissive: bool = false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 2
	mesh.material = _make_material(color, emissive)
	instance.mesh = mesh
	instance.position = pos
	instance.rotation_degrees = rot_deg
	parent.add_child(instance)
	return instance


func _add_sphere(parent: Node3D, radius: float, pos: Vector3, color: Color, emissive: bool = false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	mesh.material = _make_material(color, emissive)
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)
	return instance


func _make_material(color: Color, emissive: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	if emissive:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 2.0
	_materials.append(material)
	_material_base_emission.append({
		"enabled": material.emission_enabled,
		"emission": material.emission,
		"energy": material.emission_energy_multiplier,
	})
	return material
