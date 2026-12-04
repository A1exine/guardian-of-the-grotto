extends CharacterBody2D

@warning_ignore("shadowed_global_identifier")
@onready var BoomerangHitBox: Area2D = $BoomerangHitBox
@onready var sprite: Sprite2D = $Sprite2D

enum {IDLE, AIM, FLY, RETURN, KNOCKBACK}

@export var hit_damage: float = 15.0
@export var max_bounces: int = 5
@export var max_hits_per_target: int = 2
@export var same_target_hit_cooldown: float = 0.12
var bounce_count: int = 0

@export var throw_speed: float = 2500.0
@export var min_throw_speed: float = 1500.0
@export var wall_bounce_retention: float = 0.96
@export var pinball_speed_boost: float = 1.2
@export var max_pinball_speed: float = 3800.0
@export var return_speed: float = 1350.0
@export var return_accel: float = 4800.0
@export var spin_speed: float = 34.0
@export var boomerang_damage: float = 15.0

@export_group("Slime Spring Damper")
@export var squash_spring: float = 460.0
@export var squash_damp: float = 9.0
@export var max_squash: float = 0.45

var return_time: float = 0.0
var slowmo_triggered: bool = false

var stuck_timer: float = 0.0
var last_pos: Vector2 = Vector2.ZERO

var parent: Node2D = null
var can_return: bool = false
var state = FLY
var vel := Vector2.ZERO
var hit_enemies: Array[Node2D] = []
var target_hit_counts: Dictionary = {}
var target_last_hit_time: Dictionary = {}

var base_sprite_scale: Vector2 = Vector2.ONE
var squash_displacement: float = 0.0
var squash_velocity: float = 0.0
var wobble_time: float = 0.0

func _ready() -> void:
	if sprite:
		base_sprite_scale = sprite.scale
	if BoomerangHitBox and not BoomerangHitBox.area_entered.is_connected(_on_boomerang_hitbox_area_entered):
		BoomerangHitBox.area_entered.connect(_on_boomerang_hitbox_area_entered)

func _physics_process(delta: float) -> void:
	match state:
		FLY:
			fly(delta)
		RETURN:
			boomerang_return(delta)
		KNOCKBACK:
			knockback()

	_update_slime_spring(delta)

func get_target() -> Vector2:
	return parent.global_position + Vector2(0, -32)

func throw(owner_node: Node2D, launch_vector: Vector2, max_aim_length: float = 200.0) -> void:
	parent = owner_node
	global_position = get_target()
	last_pos = global_position
	stuck_timer = 0.0
	return_time = 0.0
	bounce_count = 0
	slowmo_triggered = false
	hit_enemies.clear()
	target_hit_counts.clear()
	target_last_hit_time.clear()
	state = FLY
	can_return = false
	BoomerangHitBox.reset_hits()
	$Timer.start()
	
	set_collision_mask_value(1, true)
	set_collision_mask_value(3, true)
	
	var power_ratio: float = clampf(launch_vector.length() / max_aim_length, 0.0, 1.0)
	var speed: float = lerpf(min_throw_speed, throw_speed, power_ratio)
	vel = launch_vector.normalized() * speed
	apply_squash_impulse(11.0)

func recall() -> void:
	if state == FLY:
		can_return = true
		state = RETURN
		$Timer.stop()
		set_collision_mask_value(1, false)
		set_collision_mask_value(9, false)
		vel *= 0.55
		apply_squash_impulse(-9.5)

func fly(delta: float) -> void:
	if sprite:
		sprite.rotation += spin_speed * delta

	vel = vel.move_toward(Vector2.ZERO, 650.0 * delta)
	
	if global_position.distance_to(last_pos) < 4.0:
		stuck_timer += delta
		if stuck_timer >= 0.08:
			recall()
			return
	else:
		stuck_timer = 0.0
	last_pos = global_position
	
	if can_return or ($Timer.is_stopped() and vel.length() < 420.0):
		recall()
		return
		
	_move_and_pinball(delta)

func boomerang_return(delta: float) -> void:
	if sprite:
		sprite.rotation += spin_speed * 1.35 * delta
	if not is_instance_valid(parent):
		queue_free()
		return
		
	return_time += delta
	var urgency: float = clampf(return_time / 0.55, 0.0, 1.0)
	var current_return_speed: float = lerpf(return_speed * 0.9, return_speed * 1.45, urgency)
	var steer_strength: float = lerpf(10.0, 26.0, urgency)
	
	var to_target: Vector2 = (get_target() - global_position).normalized()
	vel = vel.lerp(to_target * current_return_speed, 1.0 - exp(-steer_strength * delta))
	
	if global_position.distance_to(get_target()) < 36.0:
		_miss()
		return
	
	global_position += vel * delta

func apply_squash_impulse(impulse: float) -> void:
	squash_velocity += impulse

func _update_slime_spring(delta: float) -> void:
	if not sprite:
		return

	var force: float = -squash_spring * squash_displacement - squash_damp * squash_velocity
	squash_velocity += force * delta
	squash_displacement = clampf(squash_displacement + squash_velocity * delta, -max_squash, max_squash)

	wobble_time += delta * 24.0
	var wobble: float = sin(wobble_time) * 0.08

	var speed_stretch: float = clampf(vel.length() / throw_speed, 0.0, 1.0) * 0.28
	var stretch_x: float = 1.0 + speed_stretch + squash_displacement + wobble
	var stretch_y: float = 1.0 - (speed_stretch * 0.55) - (squash_displacement * 0.75) - wobble

	if vel.length_squared() > 10.0:
		rotation = vel.angle()
	scale = Vector2(stretch_x, stretch_y)
	sprite.scale = base_sprite_scale

func get_hit_count() -> int:
	return mini(hit_enemies.size(), 5)

func resolve_catch(grade: int) -> void:
	if is_instance_valid(parent):
		parent.set("active_boomerang", null)
		if parent.has_method("set_boomerang_out"):
			parent.set_boomerang_out(false, grade)
	queue_free()

func _miss() -> void:
	resolve_catch(0)

func _try_register_enemy_hit(enemy: Node2D, dmg: float) -> bool:
	if not is_instance_valid(enemy) or not enemy.is_in_group("enemies"):
		return false

	var id := enemy.get_instance_id()
	var count: int = target_hit_counts.get(id, 0)
	if count >= max_hits_per_target:
		return false

	var now: float = Time.get_ticks_msec() * 0.001
	var last_t: float = target_last_hit_time.get(id, -999.0)
	if now - last_t < same_target_hit_cooldown:
		return false

	target_hit_counts[id] = count + 1
	target_last_hit_time[id] = now

	if enemy.has_method("take_damage"):
		enemy.take_damage(dmg, true, global_position.x)
	if enemy.has_method("apply_slime"):
		enemy.apply_slime()
	else:
		enemy.set("is_slimed", true)

	if not hit_enemies.has(enemy):
		hit_enemies.append(enemy)

	if count + 1 >= max_hits_per_target:
		add_collision_exception_with(enemy)

	return true

func _move_and_pinball(delta: float) -> void:
	var collision := move_and_collide(vel * delta)
	if collision:
		var normal := collision.get_normal()
		var bounced_dir := vel.bounce(normal).normalized()
		bounce_count = min(max_bounces, bounce_count + 1)

		global_position += normal * 6.0
		apply_squash_impulse(-12.0)
		
		var hit_body := collision.get_collider()
		if hit_body and hit_body.is_in_group("enemies"):
			var id := hit_body.get_instance_id()
			var count: int = target_hit_counts.get(id, 0)

			_try_register_enemy_hit(hit_body, hit_damage)

			if count < max_hits_per_target:
				var next_dir := _get_pinball_target_dir(hit_body, bounced_dir)
				var boosted_speed: float = minf(vel.length() * pinball_speed_boost, max_pinball_speed)
				vel = next_dir * boosted_speed
				if state == FLY and not $Timer.is_stopped():
					$Timer.start(minf($Timer.time_left + 0.15, 1.2))
			else:
				add_collision_exception_with(hit_body)
		else:
			vel = bounced_dir * (vel.length() * wall_bounce_retention)
			if bounce_count >= max_bounces and $Timer.is_stopped():
				recall()

func _get_pinball_target_dir(ignored_enemy: Node2D, fallback_dir: Vector2) -> Vector2:
	var best_target: Node2D = null
	var best_dist: float = 550.0

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not (enemy is Node2D) or enemy == ignored_enemy:
			continue
		if enemy.get("is_dead"):
			continue
		if target_hit_counts.get(enemy.get_instance_id(), 0) >= max_hits_per_target:
			continue

		var dist := global_position.distance_to(enemy.global_position)
		if dist < best_dist:
			best_dist = dist
			best_target = enemy

	if best_target:
		var aim_pos := best_target.global_position + Vector2(0, -32)
		var to_enemy := (aim_pos - global_position).normalized()
		return fallback_dir.lerp(to_enemy, 0.75).normalized()

	return fallback_dir

func _on_boomerang_hitbox_area_entered(area: Area2D) -> void:
	var enemy := area.owner
	if _try_register_enemy_hit(enemy, boomerang_damage):
		apply_squash_impulse(-8.5)
		bounce_count = min(max_bounces, bounce_count + 1)

func _on_timer_timeout() -> void:
	can_return = true

func can_be_caught() -> bool:
	return state == RETURN and return_time > 0.04

func knockback() -> void:
	pass
