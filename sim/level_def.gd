class_name LevelDef
extends RefCounted
## Loads and validates a data-driven combat level (docs/GAME_SPEC.md Section 10, 16).
## Level geometry is axis-aligned greybox boxes; arenas lock barriers, gate waves, and open exits.

const JUMP_GAP_LIMIT: float = 4.5
const STEP_UP_LIMIT: float = 1.0
const DROP_DOWN_LIMIT: float = 6.0

class BoxDef:
	var id: String = ""
	var center: Vector3 = Vector3.ZERO
	var size: Vector3 = Vector3.ZERO
	var aabb: AABB = AABB()
	var color: Color = Color(0.5, 0.5, 0.5)
	var is_barrier: bool = false

class ArenaDef:
	var id: String = ""
	var trigger_min: Vector3 = Vector3.ZERO
	var trigger_max: Vector3 = Vector3.ZERO
	var bounds_min: Vector3 = Vector3.ZERO
	var bounds_max: Vector3 = Vector3.ZERO
	var entry_position: Vector3 = Vector3.ZERO
	var entry_yaw: float = 0.0
	var barrier_ids: Array[String] = []
	var barrier_indices: Array[int] = []
	var traversal_lanes: int = 0
	var vertical_option: String = ""
	var spawn_points: Array[Dictionary] = []
	var waves: Array[Dictionary] = []
	var guaranteed_drops: Array[Dictionary] = []

var schema_version: int = 0
var id: String = ""
var act: int = 0
var title_key: String = ""
var music_id: String = ""
var mode: String = ""
var seed: int = 0
var spawn_position: Vector3 = Vector3.ZERO
var spawn_yaw: float = 0.0
var boxes: Array[BoxDef] = []
var box_index_by_id: Dictionary = {}
var exit_min: Vector3 = Vector3.ZERO
var exit_max: Vector3 = Vector3.ZERO
var initial_pickups: Array[Dictionary] = []
var arenas: Array[ArenaDef] = []
var secrets: Array[Dictionary] = []
var errors: PackedStringArray = []


static func load_from_file(path: String) -> LevelDef:
	var def := LevelDef.new()
	if not FileAccess.file_exists(path):
		def.errors.append("level file missing: %s" % path)
		return def
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		def.errors.append("cannot open level file: %s" % path)
		return def
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		def.errors.append("invalid JSON object in level file: %s" % path)
		return def
	def._parse(parsed as Dictionary)
	def._validate_structure()
	return def


func is_valid() -> bool:
	return errors.is_empty()


func _parse(data: Dictionary) -> void:
	schema_version = int(data.get("schema_version", 0))
	id = String(data.get("id", ""))
	act = int(data.get("act", 0))
	title_key = String(data.get("title_key", ""))
	music_id = String(data.get("music_id", ""))
	mode = String(data.get("mode", "campaign"))
	seed = int(data.get("seed", 1))
	var spawn: Dictionary = data.get("spawn", {}) if typeof(data.get("spawn", {})) == TYPE_DICTIONARY else {}
	spawn_position = _vec3(spawn.get("position", [0.0, 0.0, 0.0]))
	spawn_yaw = float(spawn.get("yaw", 0.0))

	var raw_boxes: Variant = data.get("boxes", [])
	if typeof(raw_boxes) == TYPE_ARRAY:
		for raw: Variant in raw_boxes:
			if typeof(raw) != TYPE_DICTIONARY:
				errors.append("box entry is not an object")
				continue
			var entry: Dictionary = raw
			var box := BoxDef.new()
			box.id = String(entry.get("id", ""))
			box.center = _vec3(entry.get("center", [0.0, 0.0, 0.0]))
			box.size = _vec3(entry.get("size", [0.0, 0.0, 0.0]))
			box.aabb = AABB(box.center - box.size * 0.5, box.size)
			box.color = Color.from_string(String(entry.get("color", "#808080")), Color(0.5, 0.5, 0.5))
			if box_index_by_id.has(box.id):
				errors.append("duplicate box id: %s" % box.id)
			box_index_by_id[box.id] = boxes.size()
			boxes.append(box)

	var exit_data: Dictionary = data.get("exit", {}) if typeof(data.get("exit", {})) == TYPE_DICTIONARY else {}
	exit_min = _vec3(exit_data.get("min", [0.0, 0.0, 0.0]))
	exit_max = _vec3(exit_data.get("max", [0.0, 0.0, 0.0]))

	var raw_pickups: Variant = data.get("pickups", [])
	if typeof(raw_pickups) == TYPE_ARRAY:
		for raw: Variant in raw_pickups:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			initial_pickups.append(_parse_pickup(raw as Dictionary))

	var raw_arenas: Variant = data.get("arenas", [])
	if typeof(raw_arenas) == TYPE_ARRAY:
		for raw: Variant in raw_arenas:
			if typeof(raw) != TYPE_DICTIONARY:
				errors.append("arena entry is not an object")
				continue
			arenas.append(_parse_arena(raw as Dictionary))

	var raw_secrets: Variant = data.get("secrets", [])
	if typeof(raw_secrets) == TYPE_ARRAY:
		for raw: Variant in raw_secrets:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var entry: Dictionary = raw
			secrets.append({
				"id": String(entry.get("id", "")),
				"label_key": String(entry.get("label_key", "")),
				"min": _vec3(entry.get("min", [0.0, 0.0, 0.0])),
				"max": _vec3(entry.get("max", [0.0, 0.0, 0.0])),
				"position": _vec3(entry.get("position", [0.0, 0.0, 0.0])),
			})


func _parse_pickup(entry: Dictionary) -> Dictionary:
	return {
		"kind": String(entry.get("kind", "health")),
		"amount": int(entry.get("amount", 10)),
		"position": _vec3(entry.get("position", [0.0, 0.0, 0.0])),
	}


func _parse_arena(entry: Dictionary) -> ArenaDef:
	var arena := ArenaDef.new()
	arena.id = String(entry.get("id", ""))
	arena.trigger_min = _vec3(entry.get("trigger_min", [0.0, 0.0, 0.0]))
	arena.trigger_max = _vec3(entry.get("trigger_max", [0.0, 0.0, 0.0]))
	arena.bounds_min = _vec3(entry.get("bounds_min", [0.0, 0.0, 0.0]))
	arena.bounds_max = _vec3(entry.get("bounds_max", [0.0, 0.0, 0.0]))
	var entry_data: Dictionary = entry.get("entry", {}) if typeof(entry.get("entry", {})) == TYPE_DICTIONARY else {}
	arena.entry_position = _vec3(entry_data.get("position", [0.0, 0.0, 0.0]))
	arena.entry_yaw = float(entry_data.get("yaw", 0.0))
	arena.traversal_lanes = int(entry.get("traversal_lanes", 0))
	arena.vertical_option = String(entry.get("vertical_option", ""))
	var raw_barriers: Variant = entry.get("barrier_ids", [])
	if typeof(raw_barriers) == TYPE_ARRAY:
		for raw: Variant in raw_barriers:
			arena.barrier_ids.append(String(raw))
	var raw_spawns: Variant = entry.get("spawn_points", [])
	if typeof(raw_spawns) == TYPE_ARRAY:
		for raw: Variant in raw_spawns:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var spawn_entry: Dictionary = raw
			arena.spawn_points.append({
				"id": String(spawn_entry.get("id", "")),
				"position": _vec3(spawn_entry.get("position", [0.0, 0.0, 0.0])),
			})
	var raw_waves: Variant = entry.get("waves", [])
	if typeof(raw_waves) == TYPE_ARRAY:
		for raw: Variant in raw_waves:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var wave_entry: Dictionary = raw
			var enemies: Array[Dictionary] = []
			var raw_enemies: Variant = wave_entry.get("enemies", [])
			if typeof(raw_enemies) == TYPE_ARRAY:
				for raw_enemy: Variant in raw_enemies:
					if typeof(raw_enemy) != TYPE_DICTIONARY:
						continue
					var enemy_entry: Dictionary = raw_enemy
					var spawn_ids: Array[String] = []
					var raw_spawn_ids: Variant = enemy_entry.get("spawn_points", [])
					if typeof(raw_spawn_ids) == TYPE_ARRAY:
						for spawn_id: Variant in raw_spawn_ids:
							spawn_ids.append(String(spawn_id))
					enemies.append({
						"id": String(enemy_entry.get("id", "")),
						"count": int(enemy_entry.get("count", 1)),
						"spawn_points": spawn_ids,
					})
			arena.waves.append({"enemies": enemies, "delay": float(wave_entry.get("delay", 1.0))})
	var raw_drops: Variant = entry.get("guaranteed_drops", [])
	if typeof(raw_drops) == TYPE_ARRAY:
		for raw: Variant in raw_drops:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			arena.guaranteed_drops.append(_parse_pickup(raw as Dictionary))
	return arena


func _validate_structure() -> void:
	if schema_version != 1:
		errors.append("unsupported level schema_version: %d" % schema_version)
	if id.is_empty():
		errors.append("level id must not be empty")
	if title_key.is_empty():
		errors.append("level %s missing title_key" % id)
	if music_id.is_empty():
		errors.append("level %s missing music_id" % id)
	if boxes.is_empty():
		errors.append("level %s has no boxes" % id)
		return
	for box: BoxDef in boxes:
		if box.id.is_empty():
			errors.append("box id must not be empty")
		if box.size.x <= 0.0 or box.size.y <= 0.0 or box.size.z <= 0.0:
			errors.append("box %s has non-positive size" % box.id)
	if exit_min.x >= exit_max.x or exit_min.y >= exit_max.y or exit_min.z >= exit_max.z:
		errors.append("level %s exit region is invalid" % id)
	if arenas.is_empty():
		errors.append("level %s has no arenas" % id)
		return
	if secrets.size() < 2 or secrets.size() > 3:
		errors.append("level %s must define 2-3 secrets, got %d" % [id, secrets.size()])
	if not _has_floor_under(spawn_position):
		errors.append("level %s spawn has no floor beneath it" % id)
	elif _point_in_solid(spawn_position + Vector3(0.0, 0.15, 0.0)):
		errors.append("level %s spawn is inside solid geometry" % id)
	var exit_center := Vector3(
		(exit_min.x + exit_max.x) * 0.5,
		exit_min.y + 0.1,
		(exit_min.z + exit_max.z) * 0.5
	)
	if not _has_floor_under(exit_center):
		errors.append("level %s exit has no floor beneath it" % id)
	for pickup: Dictionary in initial_pickups:
		_validate_pickup(pickup, "initial pickup")

	var seen_arena_ids: Dictionary = {}
	var total_enemy_count: int = 0
	for index: int in arenas.size():
		var arena: ArenaDef = arenas[index]
		if arena.id.is_empty():
			errors.append("arena %d missing id" % index)
		elif seen_arena_ids.has(arena.id):
			errors.append("duplicate arena id: %s" % arena.id)
		seen_arena_ids[arena.id] = true
		if not _aabb_valid(arena.trigger_min, arena.trigger_max):
			errors.append("arena %s trigger bounds are invalid" % arena.id)
		if not _aabb_valid(arena.bounds_min, arena.bounds_max):
			errors.append("arena %s bounds are invalid" % arena.id)
		if not _point_in_aabb(arena.entry_position, arena.bounds_min, arena.bounds_max, 0.6):
			errors.append("arena %s entry is outside arena bounds" % arena.id)
		if not _has_floor_under(arena.entry_position):
			errors.append("arena %s entry has no floor" % arena.id)
		elif _point_in_solid(arena.entry_position + Vector3(0.0, 0.15, 0.0)):
			errors.append("arena %s entry is inside solid geometry" % arena.id)
		if arena.traversal_lanes < 2:
			errors.append("arena %s must have at least two traversal lanes" % arena.id)
		if arena.vertical_option.is_empty():
			errors.append("arena %s must define a vertical movement option" % arena.id)
		arena.barrier_indices.clear()
		if arena.barrier_ids.is_empty():
			errors.append("arena %s must lock at least one barrier" % arena.id)
		for barrier_id: String in arena.barrier_ids:
			if not box_index_by_id.has(barrier_id):
				errors.append("arena %s barrier does not resolve: %s" % [arena.id, barrier_id])
			else:
				var barrier_index: int = int(box_index_by_id[barrier_id])
				arena.barrier_indices.append(barrier_index)
				boxes[barrier_index].is_barrier = true

		if arena.spawn_points.is_empty():
			errors.append("arena %s has no spawn points" % arena.id)
		var spawn_ids: Dictionary = {}
		for spawn_point: Dictionary in arena.spawn_points:
			var spawn_id: String = String(spawn_point.get("id", ""))
			var spawn_pos: Vector3 = spawn_point.get("position", Vector3.ZERO)
			if spawn_id.is_empty() or spawn_ids.has(spawn_id):
				errors.append("arena %s spawn point id missing or duplicated: %s" % [arena.id, spawn_id])
			spawn_ids[spawn_id] = spawn_pos
			if not _point_in_aabb(spawn_pos, arena.bounds_min, arena.bounds_max, 0.8):
				errors.append("arena %s spawn point %s is outside arena bounds" % [arena.id, spawn_id])
			if not _has_floor_under(spawn_pos):
				errors.append("arena %s spawn point %s has no floor" % [arena.id, spawn_id])
			elif _point_in_solid(spawn_pos + Vector3(0.0, 0.2, 0.0)):
				errors.append("arena %s spawn point %s is inside solid geometry" % [arena.id, spawn_id])

		if arena.waves.is_empty():
			errors.append("arena %s has no waves" % arena.id)
		for wave_index: int in arena.waves.size():
			var wave: Dictionary = arena.waves[wave_index]
			var enemies: Array = wave.get("enemies", [])
			var wave_enemy_count: int = 0
			if enemies.is_empty():
				errors.append("arena %s wave %d has no enemies" % [arena.id, wave_index])
			for enemy_entry_variant: Variant in enemies:
				var enemy_entry: Dictionary = enemy_entry_variant
				var enemy_id: String = String(enemy_entry.get("id", ""))
				var count: int = int(enemy_entry.get("count", 0))
				if enemy_id.is_empty() or count <= 0:
					errors.append("arena %s wave %d has invalid enemy entry" % [arena.id, wave_index])
				wave_enemy_count += maxi(count, 0)
				var entry_spawn_ids: Array = enemy_entry.get("spawn_points", [])
				if entry_spawn_ids.is_empty():
					errors.append("arena %s wave %d enemy %s has no spawn points" % [arena.id, wave_index, enemy_id])
				for referenced_spawn: Variant in entry_spawn_ids:
					if not spawn_ids.has(String(referenced_spawn)):
						errors.append("arena %s wave %d references unknown spawn point: %s" % [arena.id, wave_index, String(referenced_spawn)])
			total_enemy_count += wave_enemy_count
			if wave_enemy_count > 12:
				errors.append("arena %s wave %d exceeds Normal active enemy budget (12): %d" % [arena.id, wave_index, wave_enemy_count])
			if wave_enemy_count > 16:
				errors.append("arena %s wave %d exceeds absolute enemy cap (16): %d" % [arena.id, wave_index, wave_enemy_count])
		for drop: Dictionary in arena.guaranteed_drops:
			_validate_pickup(drop, "arena %s guaranteed drop" % arena.id)

	var seen_secret_ids: Dictionary = {}
	for secret: Dictionary in secrets:
		var secret_id: String = String(secret.get("id", ""))
		if secret_id.is_empty() or seen_secret_ids.has(secret_id):
			errors.append("secret id missing or duplicated: %s" % secret_id)
		seen_secret_ids[secret_id] = true
		if String(secret.get("label_key", "")).is_empty():
			errors.append("secret %s missing label_key" % secret_id)
		if not _aabb_valid(secret.get("min", Vector3.ZERO), secret.get("max", Vector3.ZERO)):
			errors.append("secret %s region is invalid" % secret_id)
		if not _has_floor_under(secret.get("position", Vector3.ZERO)):
			errors.append("secret %s reward point has no floor" % secret_id)

	_validate_reachability()


func validate_references(enemy_ids: Dictionary, music_ids: Dictionary, weapon_ids: Dictionary = {}) -> void:
	if not music_ids.has(music_id):
		errors.append("level %s references unknown music track: %s" % [id, music_id])
	for arena: ArenaDef in arenas:
		for wave: Dictionary in arena.waves:
			var enemies: Array = wave.get("enemies", [])
			for enemy_entry_variant: Variant in enemies:
				var enemy_entry: Dictionary = enemy_entry_variant
				var enemy_id: String = String(enemy_entry.get("id", ""))
				if not enemy_ids.has(enemy_id):
					errors.append("arena %s references unknown enemy: %s" % [arena.id, enemy_id])
				else:
					var enemy_def: EnemyDef = enemy_ids[enemy_id]
					if enemy_def.is_boss and mode != "boss_rush" and enemy_def.boss_level_id != id:
						errors.append("boss %s belongs to %s, not %s" % [enemy_id, enemy_def.boss_level_id, id])
	# Every arena must be followed by a reachable later arena or the level exit.
	if arenas.size() > 0:
		var final_exit := Vector3((exit_min.x + exit_max.x) * 0.5, exit_min.y + 0.1, (exit_min.z + exit_max.z) * 0.5)
		if not _reachable_from_spawn(final_exit):
			errors.append("level %s exit is not reachable from spawn" % id)
	if weapon_ids.is_empty():
		return


func _validate_pickup(pickup: Dictionary, label: String) -> void:
	var kind: String = String(pickup.get("kind", ""))
	if not kind in ["health", "armor", "ammo"]:
		errors.append("%s has unknown kind: %s" % [label, kind])
	if int(pickup.get("amount", 0)) <= 0:
		errors.append("%s amount must be > 0" % label)
	var pos: Vector3 = pickup.get("position", Vector3.ZERO)
	if not _has_floor_under(pos):
		errors.append("%s has no floor beneath it" % label)
	elif _point_in_solid(pos + Vector3(0.0, 0.2, 0.0)):
		errors.append("%s is inside solid geometry" % label)


func _validate_reachability() -> void:
	if boxes.is_empty():
		return
	if not _reachable_from_spawn(spawn_position):
		errors.append("level %s spawn is not on a walkable surface" % id)
	var arena_entries: Array[Vector3] = []
	var arena_spawns: Array[Vector3] = []
	for arena: ArenaDef in arenas:
		arena_entries.append(arena.entry_position)
		for spawn_point: Dictionary in arena.spawn_points:
			arena_spawns.append(spawn_point.get("position", Vector3.ZERO))
		for drop: Dictionary in arena.guaranteed_drops:
			arena_spawns.append(drop.get("position", Vector3.ZERO))
	var points: Array[Vector3] = []
	points.append_array(arena_entries)
	points.append_array(arena_spawns)
	for pickup: Dictionary in initial_pickups:
		points.append(pickup.get("position", Vector3.ZERO))
	for secret: Dictionary in secrets:
		points.append(secret.get("position", Vector3.ZERO))
	var exit_center := Vector3(
		(exit_min.x + exit_max.x) * 0.5,
		exit_min.y + 0.1,
		(exit_min.z + exit_max.z) * 0.5
	)
	points.append(exit_center)
	for point: Vector3 in points:
		if not _reachable_from_spawn(point):
			errors.append("level %s point %s is not reachable from spawn" % [id, str(point)])


func _walkable_nodes() -> Array[Dictionary]:
	var nodes: Array[Dictionary] = []
	for box: BoxDef in boxes:
		if box.size.x < 0.5 or box.size.z < 0.5:
			continue
		if box.size.y > 3.2:
			continue
		nodes.append({
			"index": nodes.size(),
			"box": box,
			"top": box.aabb.end.y,
			"min_x": box.aabb.position.x,
			"max_x": box.aabb.end.x,
			"min_z": box.aabb.position.z,
			"max_z": box.aabb.end.z,
		})
	return nodes


func _node_for_point(point: Vector3, nodes: Array[Dictionary]) -> int:
	for node: Dictionary in nodes:
		if (
			point.x >= float(node["min_x"]) - 0.15 and point.x <= float(node["max_x"]) + 0.15
			and point.z >= float(node["min_z"]) - 0.15 and point.z <= float(node["max_z"]) + 0.15
			and absf(point.y - float(node["top"])) <= 0.35
		):
			return int(node["index"])
	return -1


func _reachable_from_spawn(point: Vector3) -> bool:
	var nodes: Array[Dictionary] = _walkable_nodes()
	if nodes.is_empty():
		return false
	var start: int = _node_for_point(spawn_position, nodes)
	var target: int = _node_for_point(point, nodes)
	if start < 0 or target < 0:
		return false
	var visited: Dictionary = {start: true}
	var queue: Array[int] = [start]
	while not queue.is_empty():
		var current: int = queue.pop_front()
		if current == target:
			return true
		var a: Dictionary = nodes[current]
		for candidate: Dictionary in nodes:
			var candidate_index: int = int(candidate["index"])
			if visited.has(candidate_index):
				continue
			var dy: float = float(candidate["top"]) - float(a["top"])
			if dy > STEP_UP_LIMIT or dy < -DROP_DOWN_LIMIT:
				continue
			var gap_x: float = maxf(0.0, maxf(float(a["min_x"]) - float(candidate["max_x"]), float(candidate["min_x"]) - float(a["max_x"])))
			var gap_z: float = maxf(0.0, maxf(float(a["min_z"]) - float(candidate["max_z"]), float(candidate["min_z"]) - float(a["max_z"])))
			if gap_x <= JUMP_GAP_LIMIT and gap_z <= JUMP_GAP_LIMIT:
				visited[candidate_index] = true
				queue.append(candidate_index)
	return visited.has(target)


func _point_in_solid(point: Vector3) -> bool:
	for box: BoxDef in boxes:
		if box.aabb.has_point(point):
			return true
	return false


func _has_floor_under(point: Vector3) -> bool:
	for box: BoxDef in boxes:
		if (
			point.x > box.aabb.position.x and point.x < box.aabb.end.x
			and point.z > box.aabb.position.z and point.z < box.aabb.end.z
			and absf(point.y - box.aabb.end.y) <= 0.35
		):
			return true
	return false


static func _aabb_valid(min_v: Vector3, max_v: Vector3) -> bool:
	return min_v.x < max_v.x and min_v.y < max_v.y and min_v.z < max_v.z


static func _point_in_aabb(point: Vector3, min_v: Vector3, max_v: Vector3, margin: float = 0.0) -> bool:
	return (
		point.x >= min_v.x - margin and point.x <= max_v.x + margin
		and point.y >= min_v.y - margin and point.y <= max_v.y + margin
		and point.z >= min_v.z - margin and point.z <= max_v.z + margin
	)


func box_index(box_id: String) -> int:
	return int(box_index_by_id.get(box_id, -1))


func arena_spawn_position(arena: ArenaDef, spawn_id: String) -> Vector3:
	for spawn_point: Dictionary in arena.spawn_points:
		if String(spawn_point.get("id", "")) == spawn_id:
			return spawn_point.get("position", Vector3.ZERO)
	return arena.entry_position


static func _vec3(value: Variant) -> Vector3:
	if typeof(value) == TYPE_ARRAY:
		var arr: Array = value
		if arr.size() >= 3:
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO
