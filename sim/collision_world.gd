class_name CollisionWorld
extends RefCounted
## Axis-aligned greybox collision for the fixed-tick simulation.
## The sim never depends on Godot physics bodies, so it runs identically in headless tests.

const SKIN: float = 0.0005
const FLOOR_PROBE: float = 0.03

var boxes: Array[AABB] = []
var gate_index: int = -1
var gate_open: bool = false


func add_box(box: AABB) -> int:
	boxes.append(box)
	return boxes.size() - 1


func set_gate_open(open: bool) -> void:
	gate_open = open


func is_solid(index: int) -> bool:
	return not (gate_open and index == gate_index)


func _overlaps_box(foot: Vector3, radius: float, height: float, box: AABB) -> bool:
	var min_x: float = foot.x - radius
	var max_x: float = foot.x + radius
	var min_y: float = foot.y
	var max_y: float = foot.y + height
	var min_z: float = foot.z - radius
	var max_z: float = foot.z + radius
	return (
		min_x < box.end.x and max_x > box.position.x
		and min_y < box.end.y and max_y > box.position.y
		and min_z < box.end.z and max_z > box.position.z
	)


## Moves a foot-anchored AABB and resolves each axis independently.
## Returns {"position": Vector3, "hit_x": bool, "hit_y": bool, "hit_z": bool, "grounded": bool}.
func move_foot_box(foot: Vector3, radius: float, height: float, delta: Vector3) -> Dictionary:
	var p: Vector3 = foot
	var hit_x: bool = false
	var hit_y: bool = false
	var hit_z: bool = false
	var grounded: bool = false

	if delta.x != 0.0:
		p.x += delta.x
		for i: int in boxes.size():
			if not is_solid(i):
				continue
			var box: AABB = boxes[i]
			if _overlaps_box(p, radius, height, box):
				if delta.x > 0.0:
					p.x = box.position.x - radius - SKIN
				else:
					p.x = box.end.x + radius + SKIN
				hit_x = true

	if delta.z != 0.0:
		p.z += delta.z
		for i: int in boxes.size():
			if not is_solid(i):
				continue
			var box: AABB = boxes[i]
			if _overlaps_box(p, radius, height, box):
				if delta.z > 0.0:
					p.z = box.position.z - radius - SKIN
				else:
					p.z = box.end.z + radius + SKIN
				hit_z = true

	if delta.y != 0.0:
		p.y += delta.y
		for i: int in boxes.size():
			if not is_solid(i):
				continue
			var box: AABB = boxes[i]
			if _overlaps_box(p, radius, height, box):
				if delta.y < 0.0:
					p.y = box.end.y
					grounded = true
				else:
					p.y = box.position.y - height - SKIN
				hit_y = true

	return {
		"position": p,
		"hit_x": hit_x,
		"hit_y": hit_y,
		"hit_z": hit_z,
		"grounded": grounded,
	}


func is_on_floor(foot: Vector3, radius: float) -> bool:
	for i: int in boxes.size():
		if not is_solid(i):
			continue
		var box: AABB = boxes[i]
		var overlaps_xz: bool = (
			foot.x + radius > box.position.x and foot.x - radius < box.end.x
			and foot.z + radius > box.position.z and foot.z - radius < box.end.z
		)
		if overlaps_xz and absf(foot.y - box.end.y) <= FLOOR_PROBE:
			return true
	return false


func point_in_solid(point: Vector3) -> bool:
	for i: int in boxes.size():
		if not is_solid(i):
			continue
		var box: AABB = boxes[i]
		if box.has_point(point):
			return true
	return false


func sphere_hits_solid(center: Vector3, radius: float) -> bool:
	var r2: float = radius * radius
	for i: int in boxes.size():
		if not is_solid(i):
			continue
		var box: AABB = boxes[i]
		var closest := Vector3(
			clampf(center.x, box.position.x, box.end.x),
			clampf(center.y, box.position.y, box.end.y),
			clampf(center.z, box.position.z, box.end.z)
		)
		if center.distance_squared_to(closest) < r2:
			return true
	return false
