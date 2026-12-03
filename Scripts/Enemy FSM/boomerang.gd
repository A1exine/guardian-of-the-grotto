extends CharacterBody2D

@onready var BoomerangHitBox: Area2D = $BoomerangHitBox

enum {IDLE, AIM, FLY, RETURN, KNOCKBACK}

@export var hit_damage: float = 15.0
@export var max_bounces: int = 5
var bounce_count: int = 0

@export var throw_speed: float = 2000.0
@export var min_throw_speed: float = 1000.0
@export var wall_bounce_retention: float = 0.95 # Keeps 95% speed on wall hits so it crosses the room
@export var pinball_speed_boost: float = 1.15
@export var max_pinball_speed: float = 3000.0
@export var return_speed: float = 1450.0
@export var return_accel: float = 3500.0
@export var spin_speed: float = 26.0
@export var boomerang_damage: float = 15.0

var return_time: float = 0.0
var slowmo_triggered: bool = false

var stuck_timer: float = 0.0
var last_pos: Vector2 = Vector2.ZERO

var parent: Node2D = null
var can_return: bool = false
var state = FLY
var vel := Vector2.ZERO

func _ready() -> void:
	if BoomerangHitBox and not BoomerangHitBox.area_entered.is_connected(_on_boomerang_hitbox_area_entered):
		BoomerangHitBox.area_entered.connect(_on_boomerang_hitbox_area_entered)

func _physics_process(delta: float) -> void:
	match state:
		FLY:
			fly(delta)
		RETURN:
			boomerang_return(delta)
			if not slowmo_triggered and is_instance_valid(parent):
				if global_position.distance_to(get_target()) <= 650.0:
					slowmo_triggered = true
					if parent.has_method("set_catch_slowmo"):
						parent.set_catch_slowmo(true)
		KNOCKBACK:
			knockback()

func get_target() -> Vector2:
	return parent.global_position + Vector2(0, -32)

func throw(owner_node: Node2D, launch_vector: Vector2, max_aim_length: float = 200.0) -> void:
	parent = owner_node
	global_position = get_target()
	last_pos = global_position
	stuck_timer = 0.0
	return_time = 0.0
	bounce_count = 0
	state = FLY
	can_return = false
	BoomerangHitBox.reset_hits()
	$Timer.start()
	
	set_collision_mask_value(1, true)
	set_collision_mask_value(3, true)
	
	var power_ratio: float = clampf(launch_vector.length() / max_aim_length, 0.0, 1.0)
	var speed: float = lerpf(min_throw_speed, throw_speed, power_ratio)
	vel = launch_vector.normalized() * speed

func recall() -> void:
	if state == FLY:
		can_return = true
		state = RETURN
		# Ignore World walls (Layer 1) on return so it never gets trapped behind geometry
		set_collision_mask_value(1, false)
		set_collision_mask_value(9, false)

func fly(delta: float) -> void:
	$Sprite2D.rotation += spin_speed * delta
	
	# Stuck failsafe: if wedged in a tight corner for 0.2s, force return immediately
	if global_position.distance_to(last_pos) < 4.0:
		stuck_timer += delta
		if stuck_timer >= 0.1:
			recall()
			return
	else:
		stuck_timer = 0.0
	last_pos = global_position
	
	if can_return:
		recall()
		return
		
	_move_and_pinball(delta)

func boomerang_return(delta: float) -> void:
	$Sprite2D.rotation += spin_speed * delta
	if not is_instance_valid(parent):
		queue_free()
		return
		
	return_time += delta
	var urgency: float = clampf(return_time / 1.0, 0.0, 1.0)
	var current_return_speed: float = lerpf(return_speed, return_speed * 2.0, urgency)
	var current_return_accel: float = lerpf(return_accel, return_accel * 4.0, urgency)
	
	var to_target: Vector2 = (get_target() - global_position).normalized()
	vel = vel.move_toward(to_target * current_return_speed, current_return_accel * delta)
	
	if global_position.distance_to(get_target()) < 36.0:
		_catch()
		return
		
	_move_and_pinball(delta)
	
func _catch() -> void:
	if is_instance_valid(parent) and parent.has_method("set_boomerang_out"):
		parent.set_boomerang_out(false)
	queue_free()

func _move_and_pinball(delta: float) -> void:
	var collision := move_and_collide(vel * delta)
	if collision:
		var normal := collision.get_normal()
		var bounced_dir := vel.bounce(normal).normalized()
		bounce_count = min(max_bounces, bounce_count + 1)

		global_position += normal * 4.0
		
		var hit_body := collision.get_collider()
		if hit_body and hit_body.is_in_group("enemies"):
			if BoomerangHitBox.can_hit(hit_body):
				if hit_body.has_method("apply_slime"):
					hit_body.apply_slime()
				else:
					hit_body.set("is_slimed", true)
				if hit_body.has_method("take_damage"):
					hit_body.take_damage(hit_damage)
					
			var boosted_speed: float = minf(vel.length() * pinball_speed_boost, max_pinball_speed)
			vel = bounced_dir * boosted_speed
			BoomerangHitBox.reset_hits()
			
			if state == FLY and not $Timer.is_stopped():
				$Timer.start(minf($Timer.time_left + 0.15, 1.2))
		else:
			vel = bounced_dir * (vel.length() * wall_bounce_retention)
			BoomerangHitBox.reset_hits()

func _on_boomerang_hitbox_area_entered(area: Area2D) -> void:
	var enemy := area.owner
	if not is_instance_valid(enemy) or not enemy.is_in_group("enemies"):
		return
	if not BoomerangHitBox.can_hit(enemy):
		return
		
	if enemy.has_method("take_damage"):
		enemy.take_damage(boomerang_damage, true)
			
	if enemy.has_method("apply_slime"):
		enemy.apply_slime()
	else:
		enemy.set("is_slimed", true)

	

	bounce_count = min(max_bounces, bounce_count + 1)

func _on_timer_timeout() -> void:
	can_return = true

func knockback() -> void:
	pass
