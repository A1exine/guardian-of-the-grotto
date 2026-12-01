extends Node2D

@export var glow_radius: float = 280.0
@export var min_alpha: float = 0.08
@export var max_alpha: float = 0.90
@export var line_width: float = 3.0
@export var glow_color: Color = Color(1.4, 1.45, 1.6, 1.0)

var _shapes: Array[Dictionary] = []

func _ready() -> void:
	z_index = 2
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat

	# Wait 1 frame so all arena colliders are ready, then scan from root
	await get_tree().process_frame
	_collect_colliders(get_tree().root)
	print("ColliderGlow found total world/boomerang shapes: ", _shapes.size())

func _collect_colliders(node: Node) -> void:
	if node == null:
		return
	for child in node.get_children():
		var parent := child.get_parent()
		
		var is_world_body := parent is StaticBody2D or parent is AnimatableBody2D
		
		if is_world_body and not child.disabled:
			if child is CollisionPolygon2D and child.polygon.size() >= 3:
				var closed_pts: PackedVector2Array = child.polygon.duplicate()
				closed_pts.append(child.polygon[0])
				_shapes.append({
					"node": child,
					"points": closed_pts
				})
			elif child is CollisionShape2D and child.shape is RectangleShape2D:
				var ext: Vector2 = child.shape.size * 0.5
				var rect_pts := PackedVector2Array([
					Vector2(-ext.x, -ext.y),
					Vector2(ext.x, -ext.y),
					Vector2(ext.x, ext.y),
					Vector2(-ext.x, ext.y),
					Vector2(-ext.x, -ext.y)
				])
				_shapes.append({
					"node": child,
					"points": rect_pts
				})
		_collect_colliders(child)

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var sources: Array[Vector2] = []
	var player := get_tree().get_first_node_in_group("player")
	if not is_instance_valid(player):
		player = get_tree().root.find_child("Droppy", true, false)

	if is_instance_valid(player) and is_instance_valid(player.get("active_boomerang")):
		sources.append(player.active_boomerang.global_position)

	for item in _shapes:
		var col_node: Node2D = item["node"]
		if not is_instance_valid(col_node):
			continue
		var pts: PackedVector2Array = item["points"]

		for i in range(pts.size() - 1):
			var p1_global: Vector2 = col_node.to_global(pts[i])
			var p2_global: Vector2 = col_node.to_global(pts[i + 1])

			var min_dist: float = INF
			for src in sources:
				min_dist = minf(min_dist, _dist_to_segment(src, p1_global, p2_global))

			var t: float = clampf(1.0 - (min_dist / glow_radius), 0.0, 1.0)
			t = t * t * (3.0 - 2.0 * t)
			var alpha: float = lerpf(min_alpha, max_alpha, t)

			if alpha <= 0.01:
				continue

			var p1_local := to_local(p1_global)
			var p2_local := to_local(p2_global)

			var outer_col := glow_color
			outer_col.a = alpha * 0.35
			draw_line(p1_local, p2_local, outer_col, line_width * 2.8, true)

			var inner_col := glow_color
			inner_col.a = alpha
			draw_line(p1_local, p2_local, inner_col, line_width, true)

func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq == 0.0:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)
