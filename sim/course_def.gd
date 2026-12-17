class_name CourseDef
extends RefCounted
## Loads and validates the greybox movement course definition (docs/GAME_SPEC.md Section 16).

const DEFAULT_PATH: String = "res://data/movement_course.json"

class BoxDef:
	var id: String = ""
	var center: Vector3 = Vector3.ZERO
	var size: Vector3 = Vector3.ZERO
	var aabb: AABB = AABB()
	var color: Color = Color(0.5, 0.5, 0.5)
	var is_gate: bool = false

var schema_version: int = 0
var id: String = ""
var title_key: String = ""
var spawn_position: Vector3 = Vector3.ZERO
var spawn_yaw: float = 0.0
var boxes: Array[BoxDef] = []
var gate_box_id: String = ""
var gate_index: int = -1

var orb_arena_min: Vector3 = Vector3.ZERO
var orb_arena_max: Vector3 = Vector3.ZERO
var emitter_position: Vector3 = Vector3.ZERO
var orb_target_radius: float = 1.5
var orb_fire_delay: float = 0.8
var orb_fire_interval: float = 2.2
var orb_speed: float = 8.0
var orb_reflect_speed: float = 24.0
var orb_radius: float = 0.3
var orb_player_reach: float = 1.5
var orb_max_flight: float = 6.0

var exit_min: Vector3 = Vector3.ZERO
var exit_max: Vector3 = Vector3.ZERO
var labels: Array[Dictionary] = []
var errors: PackedStringArray = []


static func load_from_file(path: String = DEFAULT_PATH) -> CourseDef:
	var def := CourseDef.new()
	if not FileAccess.file_exists(path):
		def.errors.append("course file missing: %s" % path)
		return def
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		def.errors.append("cannot open course file: %s" % path)
		return def
	var text: String = file.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		def.errors.append("invalid JSON object in course file: %s" % path)
		return def
	def._parse(parsed as Dictionary)
	def._validate()
	return def


func is_valid() -> bool:
	return errors.is_empty()


func _parse(data: Dictionary) -> void:
	schema_version = int(data.get("schema_version", 0))
	id = String(data.get("id", ""))
	title_key = String(data.get("title_key", ""))
	var spawn: Dictionary = data.get("spawn", {}) if typeof(data.get("spawn", {})) == TYPE_DICTIONARY else {}
	spawn_position = _vec3(spawn.get("position", [0.0, 0.0, 0.0]))
	spawn_yaw = float(spawn.get("yaw", 0.0))

	gate_box_id = String(data.get("gate_box_id", ""))
	var raw_boxes: Array = data.get("boxes", []) if typeof(data.get("boxes", [])) == TYPE_ARRAY else []
	for index: int in raw_boxes.size():
		if typeof(raw_boxes[index]) != TYPE_DICTIONARY:
			errors.append("box %d is not an object" % index)
			continue
		var entry: Dictionary = raw_boxes[index]
		var box := BoxDef.new()
		box.id = String(entry.get("id", ""))
		box.center = _vec3(entry.get("center", [0.0, 0.0, 0.0]))
		box.size = _vec3(entry.get("size", [0.0, 0.0, 0.0]))
		box.aabb = AABB(box.center - box.size * 0.5, box.size)
		box.color = Color.from_string(String(entry.get("color", "#808080")), Color(0.5, 0.5, 0.5))
		box.is_gate = box.id == gate_box_id and gate_box_id != ""
		boxes.append(box)
		if box.is_gate:
			gate_index = boxes.size() - 1

	var orb_arena: Dictionary = {}
	var raw_orb_arena: Variant = data.get("orb_arena", {})
	if typeof(raw_orb_arena) == TYPE_DICTIONARY:
		orb_arena = raw_orb_arena
	orb_arena_min = _vec3(orb_arena.get("min", [0.0, 0.0, 0.0]))
	orb_arena_max = _vec3(orb_arena.get("max", [0.0, 0.0, 0.0]))

	var orb: Dictionary = {}
	var raw_orb: Variant = data.get("orb", {})
	if typeof(raw_orb) == TYPE_DICTIONARY:
		orb = raw_orb
	emitter_position = _vec3(orb.get("emitter", [0.0, 2.0, 0.0]))
	orb_target_radius = float(orb.get("target_radius", 1.5))
	orb_fire_delay = float(orb.get("fire_delay", 0.8))
	orb_fire_interval = float(orb.get("fire_interval", 2.2))
	orb_speed = float(orb.get("speed", 8.0))
	orb_reflect_speed = float(orb.get("reflect_speed", 24.0))
	orb_radius = float(orb.get("radius", 0.3))
	orb_player_reach = float(orb.get("player_reach", 1.5))
	orb_max_flight = float(orb.get("max_flight", 6.0))

	var exit_data: Dictionary = data.get("exit", {}) if typeof(data.get("exit", {})) == TYPE_DICTIONARY else {}
	exit_min = _vec3(exit_data.get("min", [0.0, 0.0, 0.0]))
	exit_max = _vec3(exit_data.get("max", [0.0, 0.0, 0.0]))

	var raw_labels: Array = data.get("labels", []) if typeof(data.get("labels", [])) == TYPE_ARRAY else []
	for raw_label: Variant in raw_labels:
		if typeof(raw_label) != TYPE_DICTIONARY:
			continue
		var label_entry: Dictionary = raw_label
		labels.append({
			"text_key": String(label_entry.get("text_key", "")),
			"position": _vec3(label_entry.get("position", [0.0, 0.0, 0.0])),
		})


func _validate() -> void:
	if schema_version != 1:
		errors.append("unsupported course schema_version: %d" % schema_version)
	if id.is_empty():
		errors.append("course id must not be empty")
	if boxes.is_empty():
		errors.append("course has no boxes")
		return
	var seen: Dictionary = {}
	for box: BoxDef in boxes:
		if box.id.is_empty():
			errors.append("box id must not be empty")
		elif seen.has(box.id):
			errors.append("duplicate box id: %s" % box.id)
		seen[box.id] = true
		if box.size.x <= 0.0 or box.size.y <= 0.0 or box.size.z <= 0.0:
			errors.append("box %s has non-positive size" % box.id)
	if gate_box_id.is_empty():
		errors.append("gate_box_id is required")
	elif gate_index < 0:
		errors.append("gate_box_id does not resolve: %s" % gate_box_id)
	if orb_arena_min.x >= orb_arena_max.x or orb_arena_min.y >= orb_arena_max.y or orb_arena_min.z >= orb_arena_max.z:
		errors.append("orb_arena min must be smaller than max on every axis")
	if not AABB(orb_arena_min, orb_arena_max - orb_arena_min).has_point(emitter_position):
		errors.append("orb emitter must be inside orb_arena")
	if exit_min.x >= exit_max.x or exit_min.y >= exit_max.y or exit_min.z >= exit_max.z:
		errors.append("exit region min must be smaller than max on every axis")
	if orb_target_radius <= 0.0 or orb_radius <= 0.0 or orb_player_reach <= 0.0:
		errors.append("orb radii and reach must be > 0")
	if orb_speed <= 0.0 or orb_reflect_speed <= 0.0:
		errors.append("orb speeds must be > 0")
	if orb_fire_delay <= 0.0 or orb_fire_interval <= 0.0 or orb_max_flight <= 0.0:
		errors.append("orb timings must be > 0")
	if _point_in_any_box(spawn_position + Vector3(0.0, 0.1, 0.0)):
		errors.append("spawn point is inside solid geometry")
	if not _has_floor_under(spawn_position):
		errors.append("spawn point has no floor beneath it")
	if _point_in_any_box(emitter_position):
		errors.append("orb emitter is inside solid geometry")
	var exit_center := Vector3(
		(exit_min.x + exit_max.x) * 0.5,
		exit_min.y + 0.1,
		(exit_min.z + exit_max.z) * 0.5
	)
	if not _has_floor_under(exit_center):
		errors.append("exit region has no floor beneath it")


func _point_in_any_box(point: Vector3) -> bool:
	for box: BoxDef in boxes:
		if box.aabb.has_point(point):
			return true
	return false


func _has_floor_under(point: Vector3) -> bool:
	for box: BoxDef in boxes:
		if (
			point.x > box.aabb.position.x and point.x < box.aabb.end.x
			and point.z > box.aabb.position.z and point.z < box.aabb.end.z
			and absf(point.y - box.aabb.end.y) <= 0.25
		):
			return true
	return false


static func _vec3(value: Variant) -> Vector3:
	if typeof(value) == TYPE_ARRAY:
		var arr: Array = value
		if arr.size() >= 3:
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO
