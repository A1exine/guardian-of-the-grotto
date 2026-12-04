extends CharacterBody2D
signal died

#region VARIABLES
# ==============================================================================
# NODES & CONSTANTS
# ==============================================================================
const BOOMERANG_SCENE: PackedScene = preload("res://Scenes/boomerang.tscn")

@onready var CoyoteTimer: Timer = $CoyoteTimer
@onready var JumpBufferTimer: Timer = $JumpBufferTimer
@onready var PlungeLockTimer: Timer = $PlungeLockTimer
@onready var DashTimer: Timer = $DashTimer
@onready var DashCoolDownTimer: Timer = $DashCoolDownTimer

@onready var CollisionShape: CollisionShape2D = $CollisionShape2D
@onready var SlamHitBox: HitBox = $SlamHitBox
@onready var SlamShape: CollisionShape2D = $SlamHitBox/CollisionShape2D

@onready var visual: Node2D = $Visual
@onready var hp_bar: ProgressBar = $CanvasLayer/HP/DroppyHP
@onready var ThrowCooldownTimer: Timer = $ThrowCooldownTimer
@onready var cooldown_visual: Control = $CanvasLayer/CooldownVisual
@onready var cooldown_label: Label = $CanvasLayer/CooldownLabel
@onready var cooldown_fill: CanvasItem = $CanvasLayer/CooldownVisual/Fill
@onready var cd_glow: PointLight2D = $CanvasLayer/CooldownVisual/CDGlow

@onready var catch_ring: CatchRing = $CatchRing

const RUN_SPEED: float = 900.0
const RUN_JUMP_HEIGHT: float = -1100.0
const JUMP_RELEASE_MULTIPLIER: float = 0.5

const WALL_CONTACT_COYOTE_TIME: float = 0.2
const WALL_JUMP_LOCK_TIME: float = 0.05
const WALL_JUMP_HEIGHT: float = -1000.0

const FAST_FALL_MULTIPLIER: float = 3.0
const MAX_FAST_FALL_SPEED: float = 3400.0
const PLUNGE_START_SPEED: float = 1250.0

const PLUNGE_MIN_IMPACT_VY: float = 1550.0
const PLUNGE_LAND_GLIDE_SPEED: float = 400.0
const PLUNGE_MICRO_HOP_VELOCITY: float = -500.0

const DASH_ARC_VELOCITY: float = -500.0
const AIR_DASH_ARC_VELOCITY: float = -240.0

# ==============================================================================
# EXPORTED TUNING VARIABLES
# ==============================================================================
@export var jump_height: float = -1200.0
@export var current_speed: float = 350.0
@export var max_speed: float = 2000.0
@export var gravity_normal: float = 2500.0
@export var gravity_wall: float = 250.0
@export var max_fall_speed: float = 1400.0
@export var max_wall_slide_speed: float = 180.0
@export var wall_jump_push_force: float = 380.0
@export var fall_multiplier: float = 1.55

@export var acceleration: float = 2100.0
@export var deceleration: float = 1750.0
@export var air_acceleration: float = 1500.0
@export var air_deceleration: float = 850.0
@export var transition_jump: float = -500.0

@export_group("Combat & Blessing Stats")
@export var max_hp: float = 100.0
@export var current_hp: float = 100.0
@export var boomerang_hp_cost: float = 12.0
@export var slam_damage: float = 40.0
@export var slam_radius_mult: float = 1.0
@export var perfect_shockwave_damage: float = 30.0
@export var good_shockwave_damage: float = 15.0
@export var max_shockwave_bounce_mult: int = 5
@export var throw_cooldown: float = 5.0
@export var miss_cooldown_penalty: float = 7.0
@export var has_kinetic_rebound: bool = false
@export var has_viscous_trail: bool = false
@export var has_heavy_splash: bool = false
@export var perfect_knockback_force: float = 1000.0
@export var good_knockback_force: float = 500.0
@export var perfect_knockback_radius: float = 460.0
@export var good_knockback_radius: float = 240.0


@export_group("Jelly Squash Spring")
@export var squash_spring: float = 380.0
@export var squash_damp: float = 10.5
@export var max_squash: float = 0.45

# ==============================================================================
# STATE VARIABLES
# ==============================================================================
var base_visual_scale: Vector2 = Vector2.ONE
var base_collision_pos: Vector2 = Vector2.ZERO
var collision_half_height: float = 50.0

var squash_displacement: float = 0.0
var squash_velocity: float = 0.0
var wiggle_time: float = 0.0

var was_on_floor: bool = false
var coyote_time_activated: bool = false
var wall_contact_coyote: float = 0.0
var wall_jump_lock: float = 0.0
var wall_normal: Vector2 = Vector2.RIGHT
var look_dir_x: int = 1

var is_plunging: bool = false
var is_wall_jumping: bool = false
var has_jumped: bool = false
var has_plunged: bool = false

var is_dashing: bool = false
var can_dash: bool = true
var has_air_dashed: bool = false

var is_boomerang_out: bool = false
var mass_scale: float = 1.0
var active_boomerang: Node2D = null
var temp_spent_hp: float = 0.0

var is_alive: bool = true
var invuln_timer: float = 0.0
#endregion

#region LIFECYCLE & TIMERS
func _ready() -> void:
	base_visual_scale = visual.scale
	base_collision_pos = CollisionShape.position
	if hp_bar:
		hp_bar.init_health(max_hp, current_hp)

func _physics_process(delta: float) -> void:
	if not is_alive:
		return

	visual.update_state(
		look_dir_x,
		Input.is_action_pressed("throw_recall") and can_throw_boomerang(),
		is_dashing,
		is_plunging,
		is_on_wall() and not is_on_floor(),
		not is_on_floor()
	)

	if not ThrowCooldownTimer.is_stopped():
		cooldown_label.visible = true
		cd_glow.enabled = false
		cooldown_label.text = "%.1f" % ThrowCooldownTimer.time_left
		cooldown_visual.modulate = Color(0.638, 0.638, 0.638, 0.851)
	elif is_boomerang_out:
		cooldown_label.visible = false
		cd_glow.enabled = false
	else:
		cooldown_label.visible = false
		cd_glow.enabled = true
		cooldown_visual.modulate = Color(1.0, 1.0, 1.0, 1.0)
		cd_glow.modulate = Color(0.18, 0.737, 1.0, 1.0)

	var x_input: float = get_x_input()

	update_timers(delta)
	update_facing_direction(x_input)

	handle_horizontal_movement(delta, x_input)
	handle_dash()
	handle_jumps()
	handle_vertical_movement(delta, x_input)
	handle_corner_correction()

	var pre_land_vy: float = velocity.y
	was_on_floor = is_on_floor()
	move_and_slide()

	handle_landing_effects(was_on_floor, pre_land_vy, x_input)
	update_squash_and_stretch(delta)

func get_x_input() -> float:
	return Input.get_action_strength("move_right") - Input.get_action_strength("move_left")

func update_timers(delta: float) -> void:
	if invuln_timer > 0.0:
		invuln_timer -= delta
	if wall_jump_lock > 0.0:
		wall_jump_lock -= delta

	if is_on_floor() and velocity.y >= 0.0:
		has_air_dashed = false
		has_jumped = false
		has_plunged = false
		is_wall_jumping = false
		coyote_time_activated = false
		wall_contact_coyote = 0.0
		PlungeLockTimer.stop()
	else:
		if CoyoteTimer.is_stopped() and not coyote_time_activated and not has_jumped:
			CoyoteTimer.start()
			coyote_time_activated = true
		if is_on_wall():
			wall_normal = get_wall_normal()
			has_air_dashed = false
			has_plunged = false
			CoyoteTimer.stop()
			coyote_time_activated = true
			if velocity.y >= 0.0:
				has_jumped = false
				is_wall_jumping = false
			wall_contact_coyote = WALL_CONTACT_COYOTE_TIME
			PlungeLockTimer.stop()
		elif wall_contact_coyote > 0.0:
			wall_contact_coyote -= delta

func update_facing_direction(x_input: float) -> void:
	if x_input != 0.0 and wall_jump_lock <= 0.0 and not is_dashing and not is_wall_jumping:
		look_dir_x = sign(x_input)
#endregion

#region MOVEMENT FUNCTIONS
func handle_dash() -> void:
	if Input.is_action_just_pressed("dash") and can_dash and (is_on_floor() or not has_air_dashed):
		var was_grounded: bool = is_on_floor()
		if not was_grounded:
			has_air_dashed = true
			has_plunged = false

		is_dashing = true
		is_plunging = false
		is_wall_jumping = false
		can_dash = false
		SlamShape.disabled = true
		SlamHitBox.reset_hits()

		if was_grounded:
			velocity.y = DASH_ARC_VELOCITY
			coyote_time_activated = true
			CoyoteTimer.stop()
		else:
			velocity.y = AIR_DASH_ARC_VELOCITY

		if is_on_wall():
			wall_normal = get_wall_normal()
			look_dir_x = sign(wall_normal.x)
			wall_contact_coyote = 0.0
		elif wall_contact_coyote > 0.0:
			look_dir_x = sign(wall_normal.x)
			wall_contact_coyote = 0.0

		velocity.x = look_dir_x * (current_speed + 250.0)
		DashTimer.start()
		DashCoolDownTimer.start()
		apply_squash_impulse(-7.0)

func _on_dash_timer_timeout() -> void:
	is_dashing = false
	if get_x_input() == 0.0:
		velocity.x = look_dir_x * 600.0
	else:
		velocity.x = clamp(velocity.x, -current_speed, current_speed)

func _on_dash_cool_down_timer_timeout() -> void:
	can_dash = true

func handle_jumps() -> void:
	if Input.is_action_just_pressed("jump") and JumpBufferTimer.is_stopped():
		JumpBufferTimer.start()

	if JumpBufferTimer.is_stopped():
		return

	# Normal Floor / Coyote Jump
	if (not CoyoteTimer.is_stopped() or is_on_floor()) and not has_jumped:
		is_dashing = false
		has_jumped = true
		has_plunged = false
		is_wall_jumping = false
		start_charged_jump()
		JumpBufferTimer.stop()
		CoyoteTimer.stop()
		coyote_time_activated = true
	# Wall Jump
	elif wall_contact_coyote > 0.0:
		velocity.y = WALL_JUMP_HEIGHT
		velocity.x = wall_normal.x * wall_jump_push_force
		look_dir_x = -sign(wall_normal.x)
		apply_squash_impulse(9.5)
		wall_jump_lock = WALL_JUMP_LOCK_TIME
		wall_contact_coyote = 0.0
		has_plunged = false
		is_wall_jumping = true
		JumpBufferTimer.stop()

func handle_horizontal_movement(delta: float, x_input: float) -> void:
	current_speed = RUN_SPEED * (1.5 if is_boomerang_out else 1.0)
	jump_height = RUN_JUMP_HEIGHT * (1.25 if is_boomerang_out else 1.0)

	if is_dashing:
		velocity.x = look_dir_x * (current_speed + 250.0)
		return

	var accel: float = (acceleration if is_on_floor() else air_acceleration) * 1.75
	var decel: float = (deceleration * 0.8) if is_on_floor() else air_deceleration

	if is_boomerang_out:
		accel *= 1.3
		decel *= 1.6

	if wall_jump_lock > 0.0:
		velocity.x = move_toward(velocity.x, x_input * current_speed, (accel * 0.25) * delta)
	elif x_input != 0.0:
		var turn_boost: float = 2.0 if sign(x_input) != sign(velocity.x) and velocity.x != 0.0 else 1.0
		velocity.x = move_toward(velocity.x, x_input * current_speed, accel * turn_boost * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, decel * delta)

	velocity.x = clamp(velocity.x, -max_speed, max_speed)

func handle_vertical_movement(delta: float, x_input: float) -> void:
	if is_on_floor():
		return

	var can_start_plunge: bool = (
		Input.is_action_just_pressed("move_down")
		and not has_plunged
		and PlungeLockTimer.is_stopped()
	)

	if is_dashing:
		if can_start_plunge or is_plunging:
			apply_plunge(delta)
			return
		if velocity.y == 0.0:
			return

	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= JUMP_RELEASE_MULTIPLIER
	if is_on_ceiling() and velocity.y < 0.0:
		velocity.y = 0.0

	if is_on_wall() and velocity.y > 0.0 and x_input != 0.0:
		is_plunging = false
		SlamShape.disabled = true
		SlamHitBox.reset_hits()
		look_dir_x = -sign(wall_normal.x)
		velocity.y = min(velocity.y + gravity_wall * delta, max_wall_slide_speed)
	elif (can_start_plunge or is_plunging) and not is_on_wall():
		apply_plunge(delta)
	else:
		var boomerang_grav_mult: float = 1.10 if is_boomerang_out else 1.0
		var active_gravity: float = gravity_normal * boomerang_grav_mult * (fall_multiplier if velocity.y > 0.0 else 1.0)
		velocity.y = min(velocity.y + active_gravity * delta, max_fall_speed)

func handle_corner_correction() -> void:
	# Head Nudge
	if velocity.y < jump_height / 2.0:
		var head_collision: Array[bool] = [
			$HeadNudge/Left_HeadNudge.is_colliding(),
			$HeadNudge/Left_HeadNudge2.is_colliding(),
			$HeadNudge/Right_HeadNudge.is_colliding(),
			$HeadNudge/Right_HeadNudge2.is_colliding()
		]
		if head_collision.count(true) == 1:
			if head_collision[0]:
				global_position.x += 6.0
			elif head_collision[2]:
				global_position.x -= 6.0

	# Ledge Hop
	if is_on_wall() and velocity.y > -120.0 and velocity.y < -20.0 and abs(velocity.x) > 15.0:
		var ledge_hop_vy: float = jump_height / 2.2
		if $HeadNudge/Left_LedgeHop.is_colliding() and not $HeadNudge/Left_LedgeHop2.is_colliding() and velocity.x < 0.0:
			velocity.y = min(velocity.y, ledge_hop_vy)
		if $HeadNudge/Right_LedgeHop.is_colliding() and not $HeadNudge/Right_LedgeHop2.is_colliding() and velocity.x > 0.0:
			velocity.y = min(velocity.y, ledge_hop_vy)

func start_charged_jump() -> void:
	has_jumped = true
	velocity.y = jump_height
	PlungeLockTimer.start(0.08)
	apply_squash_impulse(9.5)

func apply_plunge(delta: float) -> void:
	is_wall_jumping = false
	if not is_plunging:
		SlamHitBox.reset_hits()
		apply_squash_impulse(7.5)
	SlamShape.disabled = false
	is_plunging = true
	has_plunged = true
	is_dashing = false

	if velocity.y < PLUNGE_START_SPEED:
		velocity.y = PLUNGE_START_SPEED

	var plunge_gravity: float = gravity_normal * fall_multiplier * FAST_FALL_MULTIPLIER
	velocity.y = min(velocity.y + plunge_gravity * delta, MAX_FAST_FALL_SPEED)

func handle_landing_effects(was_grounded: bool, pre_land_vy: float, x_input: float) -> void:
	if is_on_floor() and not was_grounded:
		var impact: float = clamp((pre_land_vy - 450.0) / 1800.0, 0.0, 1.0)
		apply_squash_impulse(lerp(-5.0, -11.0, impact))

		has_air_dashed = false
		has_jumped = false
		has_plunged = false
		coyote_time_activated = false
		PlungeLockTimer.stop()

		if is_plunging:
			is_plunging = false
			has_plunged = true
			_trigger_plunge_slam()
			visual.trigger_plunge(0.6)
			apply_squash_impulse(-15.0)

			if pre_land_vy > PLUNGE_MIN_IMPACT_VY:
				var glide_dir: float = sign(x_input) if x_input != 0.0 else look_dir_x
				velocity.x = glide_dir * PLUNGE_LAND_GLIDE_SPEED
				get_tree().call_group("camera", "apply_shake", 5.0)
			else:
				get_tree().call_group("camera", "apply_shake", 3.0)

			if not JumpBufferTimer.is_stopped():
				JumpBufferTimer.stop()
				has_jumped = true
				has_plunged = false
				coyote_time_activated = true
				velocity.y = jump_height
				PlungeLockTimer.start(0.08)
				apply_squash_impulse(9.5)
				return

			velocity.y = PLUNGE_MICRO_HOP_VELOCITY
			return

		if not JumpBufferTimer.is_stopped():
			JumpBufferTimer.stop()
			CoyoteTimer.stop()
			has_jumped = true
			coyote_time_activated = true
			start_charged_jump()
#endregion

#region VISUAL FUNCTIONS
func apply_squash_impulse(impulse: float) -> void:
	squash_velocity += impulse

func update_squash_and_stretch(delta: float) -> void:
	var target_scale: Vector2 = base_visual_scale * mass_scale
	var is_on_wall_air: bool = not is_on_floor() and (is_on_wall() or wall_contact_coyote > 0.0 or wall_jump_lock > 0.0)
	var is_wall_sliding: bool = is_on_wall() and not is_on_floor() and velocity.y > 0.0 and get_x_input() != 0.0

	if is_on_floor() and get_x_input() == 0.0 and abs(velocity.x) > 150.0 and not is_dashing:
		target_scale = base_visual_scale * Vector2(1.16, 0.86) * mass_scale

	var speed_ratio: float = clamp(abs(velocity.x) / RUN_SPEED, 0.0, 1.2)
	if speed_ratio > 0.05 and not is_dashing and not is_plunging and not is_on_wall_air:
		wiggle_time += delta * lerp(5.0, 15.0, speed_ratio)
		var wave: float = sin(wiggle_time) * 0.12 * speed_ratio
		target_scale *= Vector2(1.0 + wave, 1.0 - wave)
	else:
		wiggle_time = 0.0

	# Spring-damper physics
	var force: float = -squash_spring * squash_displacement - squash_damp * squash_velocity
	squash_velocity += force * delta
	squash_displacement = clampf(squash_displacement + squash_velocity * delta, -max_squash, max_squash)

	var spring_mult := Vector2(1.0 - squash_displacement * 0.75, 1.0 + squash_displacement)
	visual.scale = target_scale * spring_mult

	var max_lean_rad: float = deg_to_rad(5.0)
	var target_rotation: float = clamp(velocity.x / RUN_SPEED, -1.2, 1.2) * max_lean_rad

	if is_plunging:
		target_rotation = 0.0
	elif is_wall_sliding or is_wall_jumping:
		target_rotation = wall_normal.angle() + (PI / 2.0)

	var rot_weight: float = 1.0 - exp(-22.0 * delta)
	visual.rotation = lerp_angle(visual.rotation, target_rotation, rot_weight)

	var half_h: float = 50.0 * base_visual_scale.y * mass_scale
	visual.position = Vector2(-sin(visual.rotation) * half_h, (cos(visual.rotation) - 1.0) * half_h)

	visual.modulate = visual.modulate.lerp(Color.WHITE, 15.0 * delta)
#endregion

#region COMBAT & BOOMERANG

func can_throw_boomerang() -> bool:
	return not is_boomerang_out and ThrowCooldownTimer.is_stopped()

func set_boomerang_out(out: bool, catch_grade: int = 2) -> void:
	is_boomerang_out = out
	mass_scale = 0.8 if out else 1.0

	if out:
		if is_instance_valid(catch_ring):
			catch_ring.reset_ring()
		spend_temp_hp_for_throw()
		apply_squash_impulse(6.0)
	else:
		var is_caught := catch_grade > 0
		var is_perfect := catch_grade == 2

		resolve_boomerang_catch(catch_grade)

		if is_perfect:
			ThrowCooldownTimer.stop()
			apply_squash_impulse(-9.5)
			if visual.has_method("trigger_happy"):
				visual.trigger_happy(0.6)
		else:
			ThrowCooldownTimer.start(throw_cooldown if is_caught else miss_cooldown_penalty)
			take_damage(0.0, global_position.x, true)
			
		if is_caught:
			var bounces: int = 0
			if is_instance_valid(active_boomerang) and active_boomerang.get("bounce_count") != null:
				bounces = active_boomerang.get("bounce_count")
			_trigger_catch_knockback(is_perfect, bounces)
		elif is_instance_valid(catch_ring):
			catch_ring.play_burst(0)

	velocity.y = transition_jump
	CollisionShape.scale = Vector2.ONE * mass_scale
	CollisionShape.position.y = base_collision_pos.y + (1.0 - mass_scale) * collision_half_height

func _on_aim_released(vector: Variant) -> void:
	if not can_throw_boomerang() or vector.length() < 5.0:
		return
	set_boomerang_out(true)

	var boom := BOOMERANG_SCENE.instantiate()
	get_parent().add_child(boom)
	boom.throw(self, vector, $Aim.maximum_length)
	active_boomerang = boom

func _trigger_plunge_slam() -> void:
	SlamHitBox.reset_hits()
	SlamShape.disabled = false

	await get_tree().physics_frame
	for area in SlamHitBox.get_overlapping_areas():
		var target := area.owner
		if area is HurtBox and is_instance_valid(target) and SlamHitBox.can_hit(target):
			if target.has_method("take_damage"):
				var final_damage: float = slam_damage * 1.5 if target.get("is_slimed") else slam_damage
				target.take_damage(final_damage, false, global_position.x)

	await get_tree().create_timer(0.12).timeout
	SlamShape.disabled = true

func take_damage(amount: float, source_x: float = global_position.x, is_catch_penalty: bool = false) -> void:
	if not is_alive:
		return
	if not is_catch_penalty and (invuln_timer > 0.0 or is_dashing):
		return

	if amount > 0.0:
		current_hp = max(0.0, current_hp - amount)
		if hp_bar:
			hp_bar.health = current_hp

	if not is_catch_penalty:
		invuln_timer = 0.65
		var knock_dir: float = signf(global_position.x - source_x)
		if knock_dir == 0.0:
			knock_dir = -look_dir_x
		velocity = Vector2(knock_dir * 420.0, -320.0)

	apply_squash_impulse(-10.0)
	visual.modulate = Color(2.2, 0.45, 0.45, 1.0)
	get_tree().call_group("camera", "apply_shake", 4.5)

	if visual.has_method("trigger_hurt"):
		visual.trigger_hurt(0.4)

	if current_hp <= 0.0:
		_die()

func heal(amount: float) -> void:
	var max_allowed: float = max_hp - temp_spent_hp
	current_hp = min(max_allowed, current_hp + amount)
	if hp_bar:
		hp_bar.health = current_hp

func spend_temp_hp_for_throw() -> void:
	var actual_cost: float = min(boomerang_hp_cost, max(0.0, current_hp - 1.0))
	current_hp -= actual_cost
	temp_spent_hp = actual_cost

	if hp_bar:
		hp_bar.health = current_hp
		hp_bar.temp_spent_hp = temp_spent_hp

func resolve_boomerang_catch(catch_grade: int) -> void:
	if catch_grade > 0:
		current_hp = min(max_hp, current_hp + temp_spent_hp)

	temp_spent_hp = 0.0
	if hp_bar:
		hp_bar.temp_spent_hp = 0.0
		hp_bar.health = current_hp

func _trigger_catch_knockback(is_perfect: bool, bounce_count: int = 0) -> void:
	var radius := perfect_knockback_radius if is_perfect else good_knockback_radius
	var force := perfect_knockback_force if is_perfect else good_knockback_force
	var base_damage := perfect_shockwave_damage if is_perfect else good_shockwave_damage
	var bounce_mult := clampi(bounce_count, 1, max_shockwave_bounce_mult)
	var total_damage := base_damage * bounce_mult

	get_tree().call_group("camera", "apply_shake", 6.5 if is_perfect else 3.0)

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		if enemy.get("is_dead"):
			continue

		var dist := global_position.distance_to(enemy.global_position)
		if dist <= radius:
			if enemy.has_method("take_damage"):
				enemy.take_damage(total_damage, true, global_position.x)

			var push_dir := signf(enemy.global_position.x - global_position.x)
			if push_dir == 0.0:
				push_dir = look_dir_x

			if enemy.has_method("apply_knockback"):
				enemy.apply_knockback(Vector2(push_dir * force, -340.0 if is_perfect else -180.0))
			elif enemy is CharacterBody2D:
				enemy.velocity = Vector2(push_dir * force, -340.0 if is_perfect else -180.0)
				if enemy.get("knockback_timer") != null:
					enemy.set("knockback_timer", 0.35 if is_perfect else 0.2)

func _die() -> void:
	if not is_alive:
		return
	is_alive = false
	velocity = Vector2.ZERO

	SlamShape.set_deferred("disabled", true)
	if has_node("HurtBox/CollisionShape2D"):
		$HurtBox/CollisionShape2D.set_deferred("disabled", true)

	if is_instance_valid(active_boomerang):
		active_boomerang.queue_free()
		active_boomerang = null

	if visual.has_method("trigger_hurt"):
		visual.trigger_hurt(999.0)
	apply_squash_impulse(-14.0)

	died.emit()
	GameManager.trigger_defeat()
#endregion
