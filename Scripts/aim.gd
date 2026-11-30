extends Node2D

signal released(vector)

@export_flags_2d_physics var wall_collision_mask: int = 1

@export var center_offset := Vector2(0, -32)
@export var orbit_radius: float = 50.0

@export var maximum_length: int = 400
@export var dash_length: float = 10.0
@export var dot_spacing: float = 30.0
@export var glow_color := Color(1.0, 1.0, 1.0, 1.0)

var touch_down: bool = false
var position_start := Vector2.ZERO
var position_end := Vector2.ZERO
var vector := Vector2.ZERO

func _process(_delta: float) -> void:
	if touch_down:
		queue_redraw()

func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat

func _draw() -> void:
	var length: float = vector.length()
	if not touch_down or length < 5.0:
		return
		
	var dir: Vector2 = vector.normalized()
	var orbit_start: Vector2 = center_offset + dir * orbit_radius
	var end_point: Vector2 = orbit_start + vector
	
	# physics ray in global space from orbit_start to end_point
	var space_state := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(
		to_global(orbit_start),
		to_global(end_point),
		wall_collision_mask
	)
	query.exclude = [get_parent().get_rid()]
	
	var hit := space_state.intersect_ray(query)
	
	# either 1 straight segment or 2 bounced segments
	var points: Array[Vector2] = [orbit_start]
	if hit.is_empty():
		points.append(end_point)
	else:
		var hit_local: Vector2 = to_local(hit.position)
		var remaining_length: float = (end_point - hit_local).length()
		var bounced_dir: Vector2 = dir.bounce(hit.normal)
		points.append(hit_local)
		points.append(hit_local + bounced_dir * remaining_length)
	
	# walk along the segments and draw dots at even intervals
	var total_length: float = 0.0
	for i in range(points.size() - 1):
		total_length += points[i].distance_to(points[i + 1])
		
	var traveled: float = 0.0
	for i in range(points.size() - 1):
		var seg_start: Vector2 = points[i]
		var seg_end: Vector2 = points[i + 1]
		var seg_len: float = seg_start.distance_to(seg_end)
		if seg_len <= 0.001:
			continue
			
		var dist: float = fmod(dot_spacing - fmod(traveled, dot_spacing), dot_spacing)
		if i == 0:
			dist = 0.0
			
		while dist <= seg_len:
			var pos: Vector2 = seg_start.lerp(seg_end, dist / seg_len)
			var t: float = clampf((traveled + dist) / total_length, 0.0, 1.0)
			var radius: float = lerpf(6.0, 2.5, t)
			var alpha: float = lerpf(1.0, 0.45, t)
			
			draw_circle(pos, radius * 1.5, Color(glow_color.r, glow_color.g, glow_color.b, alpha * 0.14))
			draw_circle(pos, radius * 1, Color(glow_color.r, glow_color.g, glow_color.b, alpha * 0.30))
			draw_circle(pos, radius * 0.5, Color(1.0, 1.0, 1.0, alpha))
			dist += dot_spacing
			
		traveled += seg_len

func _input(event) -> void:
	if event.is_action_pressed("throw_recall"):
		if get_parent().is_boomerang_out:
			if is_instance_valid(get_parent().active_boomerang):
				get_parent().active_boomerang.recall()
			return
		touch_down = true
		position_start = get_global_mouse_position()
		position_end = position_start
		queue_redraw()
		return
	
	if not touch_down:
		return
	
	if event.is_action_released("throw_recall"):
		touch_down = false
		emit_signal("released", vector)
		_reset()
		
	if event is InputEventMouseMotion:
		position_end = get_global_mouse_position()
		vector = -(position_end - position_start).limit_length(maximum_length)
		queue_redraw()

func _reset() -> void:
	position_start = Vector2.ZERO
	position_end = Vector2.ZERO
	vector = Vector2.ZERO
	queue_redraw()
