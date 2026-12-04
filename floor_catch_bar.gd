class_name CatchBar

extends Node2D

@onready var hbox: HBoxContainer = $HBoxContainer
@onready var pointer: Node2D = $Pointer
@onready var player: Node2D = get_tree().get_first_node_in_group("player")

@onready var sections: Array[ColorRect] = [
	$HBoxContainer/sect1, 
	$HBoxContainer/sect2, 
	$HBoxContainer/sect3, 
	$HBoxContainer/sect4, 
	$HBoxContainer/sect5
]

@export var dim_color: Color = Color(0.273, 0.302, 0.348, 1.0)          # Inactive: gray
@export var active_lane_color: Color = Color(0.749, 0.902, 1.0, 1.0)    # In lane: white-blue
@export var good_catch_color: Color = Color(0.348, 0.709, 1.11, 1.0)     # Good: cyan
@export var perfect_catch_color: Color = Color(1.199, 0.802, 0.0, 1.0)  # Perfect: gold
@export var almost_miss_color: Color = Color(1.35, 0.2, 0.2, 1.0)       # Bright red (right before 36px auto-miss)
@export var auto_miss_radius: float = 36.0                              # Matches distance_to(get_target()) < 36.0 in boomerang.gd

@export var good_radius: float = 520.0
@export var perfect_radius: float = 320.0
@export var outer_margin: float = 80.0
@export var catch_slowmo_scale: float = 0.2

var _is_slowmo_active: bool = false

enum CatchGrade { MISS, GOOD, PERFECT }

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		_set_catch_slowmo(false)
		return

	var boom: Node2D = player.get("active_boomerang")
	var has_boom := is_instance_valid(boom)
	pointer.visible = has_boom

	if has_boom:
		var left_edge := sections[0].get_global_rect().position.x
		var right_edge := sections[4].get_global_rect().end.x
		pointer.global_position.x = clampf(boom.global_position.x, left_edge, right_edge)

		var is_returning: bool = (boom.state == boom.RETURN)
		var grade := _update_bar(boom, is_returning)
		var target_pos := player.global_position + Vector2(0, -32)
		var dist := target_pos.distance_to(boom.global_position)

		_set_catch_slowmo(is_returning and dist <= good_radius)

		if is_instance_valid(player.catch_ring):
			if is_returning and dist <= good_radius:
				var close_progress := clampf(inverse_lerp(good_radius, auto_miss_radius, dist), 0.0, 1.0)
				player.catch_ring.update_closing(true, close_progress, _get_active_section_color())
			else:
				player.catch_ring.update_closing(false)

		if is_returning and Input.is_action_just_pressed("throw_recall"):
			_set_catch_slowmo(false)
			if is_instance_valid(player.catch_ring):
				player.catch_ring.play_burst(grade, _get_active_section_color())
			boom.resolve_catch(grade)
	else:
		_set_catch_slowmo(false)
		_update_bar(null, false)
		if is_instance_valid(player.catch_ring):
			player.catch_ring.update_closing(false)

func _set_catch_slowmo(enabled: bool) -> void:
	if _is_slowmo_active == enabled:
		return
	_is_slowmo_active = enabled
	Engine.time_scale = catch_slowmo_scale if enabled else 1.0

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _update_bar(boom: Node2D, is_returning: bool) -> CatchGrade:
	var on_cooldown: bool = is_instance_valid(player.ThrowCooldownTimer) and not player.ThrowCooldownTimer.is_stopped()
	if on_cooldown:
		for sect in sections:
			sect.color = dim_color
		return CatchGrade.MISS

	var grade := CatchGrade.MISS
	var has_boom := is_instance_valid(boom)
	var target_pos := player.global_position + Vector2(0, -32)
	var dist := target_pos.distance_to(boom.global_position) if has_boom else INF

	var left_edge := sections[0].get_global_rect().position.x
	var right_edge := sections[4].get_global_rect().end.x
	var droppy_x := player.global_position.x

	var active_sect: ColorRect = null
	if droppy_x >= left_edge - outer_margin and droppy_x <= right_edge + outer_margin:
		var best_dist := INF
		for sect in sections:
			var center_x := sect.get_global_rect().get_center().x
			var d := absf(droppy_x - center_x)
			if d < best_dist:
				best_dist = d
				active_sect = sect

	var pointer_in_lane := false
	if has_boom and active_sect != null:
		var rect := active_sect.get_global_rect()
		var pad := hbox.get_theme_constant("separation") * 0.5
		var bx := boom.global_position.x
		pointer_in_lane = (bx >= rect.position.x - pad and bx <= rect.end.x + pad) or absf(bx - droppy_x) <= 165.0

	for sect in sections:
		if sect == active_sect:
			if pointer_in_lane and is_returning:
				if dist <= perfect_radius:
					var raw_t := clampf(inverse_lerp(perfect_radius, auto_miss_radius, dist), 0.0, 1.0)
					var danger_t := pow(raw_t, 2.2)
					sect.color = perfect_catch_color.lerp(almost_miss_color, danger_t)
					grade = CatchGrade.PERFECT
				elif dist <= good_radius:
					sect.color = good_catch_color
					grade = CatchGrade.GOOD
				else:
					sect.color = active_lane_color
			else:
				sect.color = active_lane_color
		else:
			sect.color = dim_color

	return grade

func _get_active_section_color() -> Color:
	var droppy_x := player.global_position.x
	var best_sect := sections[0]
	var best_dist := INF
	for sect in sections:
		var d := absf(droppy_x - sect.get_global_rect().get_center().x)
		if d < best_dist:
			best_dist = d
			best_sect = sect
	return best_sect.color
