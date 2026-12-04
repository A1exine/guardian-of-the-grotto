extends Node2D

@export var catch_radius: float = 165.0
@export var base_shockwave_radius: float = 160.0
@export var base_shockwave_damage: float = 20.0
@export var center_offset: Vector2 = Vector2(0.0, -32.0)

var player: CharacterBody2D = null
var shockwave_visual_radius: float = 0.0
var shockwave_alpha: float = 0.0

func _ready() -> void:
	player = get_parent() as CharacterBody2D
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player) or not player.get("is_alive"):
		return

	var is_out: bool = player.get("is_boomerang_out")
	var boom: Node2D = player.get("active_boomerang")

	if is_out and is_instance_valid(boom):
		queue_redraw()
		if Input.is_action_just_pressed("throw_recall"):
			_handle_click(boom)
	elif shockwave_alpha > 0.01:
		queue_redraw()

func _handle_click(boom: Node2D) -> void:
	if boom.state != boom.RETURN:
		return

	var catch_center := player.global_position + center_offset
	var dist := catch_center.distance_to(boom.global_position)
	if dist <= catch_radius:
		_trigger_shockwave(boom.get_hit_count() if boom.has_method("get_hit_count") else 0)
		if boom.has_method("resolve_catch"):
			boom.resolve_catch(true)
	else:
		_apply_miss_knockback()
		if boom.has_method("resolve_catch"):
			boom.resolve_catch(false)
			
func _trigger_shockwave(hit_stacks: int) -> void:
	var scale_mult: float = 1.0 + (mini(hit_stacks, 5) * 0.25)
	var final_radius: float = base_shockwave_radius * scale_mult
	var final_damage: float = base_shockwave_damage * scale_mult

	shockwave_visual_radius = 12.0
	shockwave_alpha = 1.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "shockwave_visual_radius", final_radius, 0.28).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "shockwave_alpha", 0.0, 0.28).set_ease(Tween.EASE_IN)

	get_tree().call_group("camera", "apply_shake", 3.5 + hit_stacks * 1.1)

	var origin := player.global_position + center_offset
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy is Node2D and origin.distance_to(enemy.global_position) <= final_radius:
			if enemy.has_method("take_damage"):
				enemy.take_damage(final_damage, false, player.global_position.x)

func _apply_miss_knockback() -> void:
	if is_instance_valid(player):
		var dir: int = player.get("look_dir_x")
		player.velocity = Vector2(-dir * 360.0, -280.0)
		get_tree().call_group("camera", "apply_shake", 3.5)

func _draw() -> void:
	if not is_instance_valid(player):
		return

	var boom: Node2D = player.get("active_boomerang")
	if player.get("is_boomerang_out") and is_instance_valid(boom) and boom.state == boom.RETURN:
		var catch_center := player.global_position + center_offset
		var dist := catch_center.distance_to(boom.global_position)
		var in_zone := dist <= catch_radius
		var ring_color := Color(0.4, 1.6, 1.5, 0.9) if in_zone else Color(0.3, 0.85, 1.0, 0.35)
		draw_arc(center_offset, catch_radius, 0.0, TAU, 48, ring_color, 3.0 if in_zone else 1.5, true)

	if shockwave_alpha > 0.01:
		var wave_color := Color(0.5, 1.5, 1.6, shockwave_alpha)
		draw_arc(center_offset, shockwave_visual_radius, 0.0, TAU, 64, wave_color, 5.0, true)
