extends Node3D
## M1 greybox movement course: fixed 60 Hz simulation with interpolated first-person presentation.
## Simulation state lives in sim/; this scene wires input, rendering, HUD, and debug tooling.

const COURSE_PATH: String = "res://data/movement_course.json"
const TUNING_PATH: String = "res://data/movement_tuning.tres"
const MAIN_MENU_SCENE: String = "res://ui/main_menu.tscn"
const FIXED_DELTA: float = 1.0 / 60.0

@onready var _camera: CameraRig = $Camera
@onready var _sun: DirectionalLight3D = $Sun
@onready var _hud: MovementHud = $HUDLayer/HUD
@onready var _debug_overlay: DebugOverlay = $HUDLayer/DebugOverlay
@onready var _touch_controls: TouchControls = $HUDLayer/TouchControls

var _tuning: MovementTuning
var _def: CourseDef
var _sim: MovementCourseSim
var _input_service: InputService
var _settings: SettingsService

var _box_root: Node3D
var _gate_mesh: MeshInstance3D
var _orb_mesh: MeshInstance3D
var _orb_material: StandardMaterial3D
var _hitbox_root: Node3D
var _player_hitbox: MeshInstance3D
var _orb_hitbox: MeshInstance3D

var _prev_position: Vector3 = Vector3.ZERO
var _curr_position: Vector3 = Vector3.ZERO
var _prev_yaw: float = 0.0
var _curr_yaw: float = 0.0
var _prev_pitch: float = 0.0
var _curr_pitch: float = 0.0

var _mouse_captured: bool = false
var _touch_mode: bool = false
var _debug_enabled: bool = false
var _debug_overlay_on: bool = false
var _show_hitboxes: bool = false
var _frame_ms: float = 0.0


func _ready() -> void:
	_debug_enabled = OS.is_debug_build()
	_tuning = load(TUNING_PATH) as MovementTuning
	if _tuning == null:
		_tuning = MovementTuning.new()
	var tuning_errors: PackedStringArray = _tuning.validate()
	if not tuning_errors.is_empty():
		_show_load_error(tuning_errors)
		return

	_def = CourseDef.load_from_file(COURSE_PATH)
	if not _def.is_valid():
		_show_load_error(_def.errors)
		return

	_sim = MovementCourseSim.new(_def, _tuning)
	_settings = SettingsService.new()
	_settings.fov_horizontal = _tuning.fov_default
	_camera.settings = _settings
	_sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)

	_build_course_visuals()
	_build_debug_visuals()

	_input_service = InputService.new()
	_input_service.name = "InputService"
	add_child(_input_service)
	_input_service.device_changed.connect(_on_device_changed)

	_touch_controls.input_service = _input_service
	_touch_controls.setup()
	_touch_controls.restart_requested.connect(_restart)
	_touch_controls.menu_requested.connect(_return_to_menu)
	_hud.setup(_tuning)

	_touch_mode = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if _touch_mode:
		_touch_controls.reveal()
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_mouse_captured = Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED

	_sync_interpolation()
	_update_gate_visual()
	_update_orb_visual()
	_camera.update_view(_curr_position, _curr_position, _curr_yaw, _curr_pitch, 0.0, false, 0.0, 0.0)


func _physics_process(_delta: float) -> void:
	if _sim == null:
		return
	if Input.is_action_just_pressed("restart_course"):
		_restart()
		return

	var frame: InputFrame = _input_service.sample(FIXED_DELTA)
	_prev_position = _curr_position
	_prev_yaw = _curr_yaw
	_prev_pitch = _curr_pitch

	_sim.step(FIXED_DELTA, frame)

	_curr_position = _sim.motor.position
	_curr_yaw = _sim.motor.yaw
	_curr_pitch = _sim.motor.pitch
	if _sim.motor.event_respawned:
		_prev_position = _curr_position
		_prev_yaw = _curr_yaw
		_prev_pitch = _curr_pitch
		_camera.on_respawn()
	if _sim.motor.event_dash_started:
		_camera.on_dash_started()
	if _sim.motor.event_landed:
		_camera.on_landed(_sim.motor.landed_speed)

	_hud.on_step_events(_sim)
	_update_gate_visual()
	_update_orb_visual()


func _process(delta: float) -> void:
	_frame_ms = lerpf(_frame_ms, delta * 1000.0, 0.1)
	_mouse_captured = Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
	if _sim == null:
		return
	var alpha: float = Engine.get_physics_interpolation_fraction()
	var yaw: float = lerp_angle(_prev_yaw, _curr_yaw, alpha)
	var pitch: float = lerpf(_prev_pitch, _curr_pitch, alpha)
	var horizontal_speed: float = Vector2(_sim.motor.velocity.x, _sim.motor.velocity.z).length()
	_camera.update_view(
		_prev_position, _curr_position, yaw, pitch,
		horizontal_speed, _sim.motor.grounded, alpha, delta
	)
	_hud.update_state(_sim, _input_service, _mouse_captured, _touch_controls.visible, delta)
	_update_debug_overlay()
	_update_debug_visuals(alpha)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not _mouse_captured and not _touch_mode:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			_mouse_captured = true
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if _key_is(key_event, KEY_ESCAPE):
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			_return_to_menu()
		get_viewport().set_input_as_handled()
		return
	if not _debug_enabled or _sim == null:
		return
	if _key_is(key_event, KEY_F1):
		_debug_overlay_on = not _debug_overlay_on
	elif _key_is(key_event, KEY_F2):
		_sim.motor.set_noclip(not _sim.motor.noclip)
	elif _key_is(key_event, KEY_F3):
		_restart()
	elif _key_is(key_event, KEY_F4):
		_show_hitboxes = not _show_hitboxes
		_hitbox_root.visible = _show_hitboxes
	elif _key_is(key_event, KEY_F5):
		_sim.motor.god_mode = not _sim.motor.god_mode
	elif _key_is(key_event, KEY_F7):
		_sim.debug_skip_arena()
		_prev_position = _sim.motor.position
		_prev_yaw = _sim.motor.yaw
		_prev_pitch = _sim.motor.pitch
	else:
		return
	get_viewport().set_input_as_handled()


func _key_is(event: InputEventKey, key: Key) -> bool:
	return event.keycode == key or event.physical_keycode == key


func _return_to_menu() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _restart() -> void:
	_sim.restart()
	_sync_interpolation()
	_camera.on_respawn()
	_hud.reset_feedback()
	_update_gate_visual()
	_update_orb_visual()


func _sync_interpolation() -> void:
	_prev_position = _sim.motor.position
	_curr_position = _sim.motor.position
	_prev_yaw = _sim.motor.yaw
	_curr_yaw = _sim.motor.yaw
	_prev_pitch = _sim.motor.pitch
	_curr_pitch = _sim.motor.pitch


func _on_device_changed(device: StringName) -> void:
	if device == InputService.DEVICE_TOUCH:
		_touch_mode = true
		_touch_controls.reveal()


func _build_course_visuals() -> void:
	_box_root = Node3D.new()
	_box_root.name = "CourseGeometry"
	add_child(_box_root)

	var gate_material: StandardMaterial3D = null
	for box: CourseDef.BoxDef in _def.boxes:
		var instance := MeshInstance3D.new()
		instance.name = box.id
		var mesh := BoxMesh.new()
		mesh.size = box.size
		var material := StandardMaterial3D.new()
		material.albedo_color = box.color
		material.roughness = 0.88
		mesh.material = material
		instance.mesh = mesh
		instance.position = box.center
		_box_root.add_child(instance)
		if box.is_gate:
			_gate_mesh = instance
			gate_material = material
	if gate_material != null:
		gate_material.emission_enabled = true
		gate_material.emission = Color(0.55, 0.1, 0.08)
		gate_material.emission_energy_multiplier = 0.6

	var crystal := MeshInstance3D.new()
	crystal.name = "ParryCrystal"
	var crystal_mesh := SphereMesh.new()
	crystal_mesh.radius = 0.55
	crystal_mesh.height = 1.1
	var crystal_material := StandardMaterial3D.new()
	crystal_material.albedo_color = Color(0.3, 0.9, 1.0)
	crystal_material.emission_enabled = true
	crystal_material.emission = Color(0.2, 0.8, 1.0)
	crystal_material.emission_energy_multiplier = 2.0
	crystal_mesh.material = crystal_material
	crystal.mesh = crystal_mesh
	crystal.position = _def.emitter_position
	_box_root.add_child(crystal)

	var exit_pad := MeshInstance3D.new()
	exit_pad.name = "ExitPad"
	var pad_mesh := BoxMesh.new()
	pad_mesh.size = Vector3(4.0, 0.05, 2.0)
	var pad_material := StandardMaterial3D.new()
	pad_material.albedo_color = Color(0.3, 0.95, 0.55)
	pad_material.emission_enabled = true
	pad_material.emission = Color(0.2, 0.9, 0.45)
	pad_material.emission_energy_multiplier = 1.4
	pad_mesh.material = pad_material
	exit_pad.mesh = pad_mesh
	exit_pad.position = Vector3(
		(_def.exit_min.x + _def.exit_max.x) * 0.5,
		0.03,
		(_def.exit_min.z + _def.exit_max.z) * 0.5
	)
	_box_root.add_child(exit_pad)

	_orb_mesh = MeshInstance3D.new()
	_orb_mesh.name = "TrainingOrb"
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = _def.orb_radius
	orb_mesh.height = _def.orb_radius * 2.0
	_orb_material = StandardMaterial3D.new()
	_orb_material.emission_enabled = true
	_orb_material.albedo_color = Color(1.0, 0.45, 0.15)
	_orb_material.emission = Color(1.0, 0.35, 0.1)
	_orb_material.emission_energy_multiplier = 2.5
	orb_mesh.material = _orb_material
	_orb_mesh.mesh = orb_mesh
	_orb_mesh.visible = false
	_box_root.add_child(_orb_mesh)

	for entry: Dictionary in _def.labels:
		var label := Label3D.new()
		label.name = String(entry.get("text_key", "CourseLabel"))
		label.text = tr(String(entry.get("text_key", "")))
		label.position = entry.get("position", Vector3.ZERO)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 64
		label.pixel_size = 0.007
		label.outline_size = 12
		label.modulate = Color(0.96, 0.97, 0.98, 1.0)
		# Show only the nearby instruction; distant labels otherwise stack on the centerline.
		label.visibility_range_begin = 0.0
		label.visibility_range_end = 12.0
		label.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		_box_root.add_child(label)


func _build_debug_visuals() -> void:
	_hitbox_root = Node3D.new()
	_hitbox_root.name = "DebugHitboxes"
	_hitbox_root.visible = false
	add_child(_hitbox_root)

	_player_hitbox = _make_debug_box(
		Vector3(_tuning.player_radius * 2.0, _tuning.player_height, _tuning.player_radius * 2.0),
		Color(0.25, 1.0, 0.45, 0.28)
	)
	_hitbox_root.add_child(_player_hitbox)

	_orb_hitbox = _make_debug_box(
		Vector3(_def.orb_radius * 2.0, _def.orb_radius * 2.0, _def.orb_radius * 2.0),
		Color(1.0, 0.45, 0.2, 0.35)
	)
	_orb_hitbox.visible = false
	_hitbox_root.add_child(_orb_hitbox)

	var spawn_marker := _make_debug_box(Vector3(0.7, 0.1, 0.7), Color(0.35, 0.65, 1.0, 0.45))
	spawn_marker.position = _def.spawn_position + Vector3(0.0, 0.05, 0.0)
	_hitbox_root.add_child(spawn_marker)


func _make_debug_box(box_size: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	mesh.material = material
	instance.mesh = mesh
	return instance


func _update_gate_visual() -> void:
	if _gate_mesh != null:
		_gate_mesh.visible = not _sim.gate_open


func _update_orb_visual() -> void:
	if _orb_mesh == null:
		return
	_orb_mesh.visible = _sim.orb_active
	if _sim.orb_active:
		_orb_mesh.position = _sim.orb_position
		var color := Color(0.3, 0.9, 1.0) if _sim.orb_reflected else Color(1.0, 0.42, 0.12)
		_orb_material.albedo_color = color
		_orb_material.emission = color


func _update_debug_overlay() -> void:
	var show: bool = _debug_enabled and _debug_overlay_on
	_debug_overlay.visible = show
	if show:
		_debug_overlay.text = _debug_overlay.format_state(
			_sim, _input_service, Engine.get_frames_per_second(), _frame_ms, _show_hitboxes
		)


func _update_debug_visuals(alpha: float) -> void:
	if not _show_hitboxes:
		return
	var pos: Vector3 = _prev_position.lerp(_curr_position, alpha)
	_player_hitbox.position = pos + Vector3(0.0, _tuning.player_height * 0.5, 0.0)
	_orb_hitbox.visible = _sim.orb_active
	if _sim.orb_active:
		_orb_hitbox.position = _sim.orb_position


func _show_load_error(errors: PackedStringArray) -> void:
	for message: String in errors:
		push_error("Course configuration error: %s" % message)
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.anchor_right = 1.0
	label.anchor_bottom = 1.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1.0, 0.4, 0.35))
	label.text = "%s\n%s" % [tr("UI_COURSE_LOAD_ERROR"), "\n".join(errors)]
	layer.add_child(label)
