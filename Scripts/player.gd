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
@onready var DashCoolDownTimer: Timer = $DashCoolDownTimer

@onready var SlamHitBox: HitBox = $SlamHitBox
@onready var SlamShape: CollisionShape2D = $SlamHitBox/CollisionShape2D

@onready var visual: Node2D = $Visual
var base_visual_scale: Vector2 = Vector2.ONE

@onready var hp_bar: ProgressBar = $CanvasLayer/DroppyHP

const RUN_SPEED: float = 800.0

const RUN_JUMP_HEIGHT: float = -1250.0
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

const DASH_ARC_VELOCITY = -500.0
const AIR_DASH_ARC_VELOCITY = -240.0

# ==============================================================================
# EXPORTED TUNING VARIABLES
# ==============================================================================

@export var jump_height: float = -1200.0
@export var current_speed: float = 350.0
@export var max_speed: float = 1150.0
@export var gravity_normal: float = 2400.0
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
@export var has_kinetic_rebound: bool = false
@export var has_viscous_trail: bool = false
@export var has_heavy_splash: bool = false

@export_group("Jelly Squash Spring")
@export var squash_spring: float = 380.0
@export var squash_damp: float = 10.5
@export var max_squash: float = 0.45

var squash_displacement: float = 0.0
var squash_velocity: float = 0.0

# ==============================================================================
# STATE VARIABLES
# ==============================================================================
var wiggle_time: float = 0.0
var was_on_floor: bool = false
var coyote_time_activated: bool = false
var wall_contact_coyote: float = 0.0
var wall_jump_lock: float = 0.0
var wall_normal_x: float = 0.0
var wall_normal: Vector2 = Vector2.RIGHT
var look_dir_x: int = 1

var is_tweening_scale: bool = false
var scale_tween: Tween
var base_collision_pos: Vector2 = Vector2.ZERO
var collision_half_height: float = 50.0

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

#region HELPER FUNCTIONS

func _ready() -> void:
	base_visual_scale = visual.scale
	base_collision_pos = $CollisionShape2D.position
	if hp_bar:
		hp_bar.init_health(max_hp, current_hp)

func _physics_process(delta: float) -> void:

	if not is_alive:
		return

	#EXPRESSIONS AND VISUALS
	visual.update_state(
		look_dir_x,
		Input.is_action_pressed("throw_recall") and not is_boomerang_out,
		is_dashing,
		is_plunging,
		is_on_wall() and not is_on_floor(),
		not is_on_floor()
	)

	var x_input: float = get_x_input()

	update_timers(delta)
	update_facing_direction(x_input)

	handle_horizontal_movement(delta, x_input)
	handle_dash()
	handle_jumps()
	handle_verticle_movement(delta, x_input)

	handle_corner_correction()

	var pre_land_vy := velocity.y
	was_on_floor = is_on_floor()
	move_and_slide()

	handle_landing_effects(was_on_floor, pre_land_vy, x_input)
	update_squash_and_stretch(delta)

func get_x_input() -> float:
	return Input.get_action_strength("move_right") - Input.get_action_strength("move_left")

func update_timers(delta) -> void:
	
	if invuln_timer > 0.0:
		invuln_timer -= delta
	
	if wall_jump_lock > 0.0:
		wall_jump_lock -= delta

	# Floor vs. Air Coyote State
	if is_on_floor() and velocity.y >= 0.0:
		has_air_dashed = false
		has_jumped = false
		has_plunged = false
		is_wall_jumping = false
		coyote_time_activated = false
		wall_contact_coyote = 0.0
		PlungeLockTimer.stop()
	else:
		if CoyoteTimer.is_stopped() and !coyote_time_activated and not has_jumped:
			CoyoteTimer.start()
			coyote_time_activated = true
		if is_on_wall():
			wall_normal = get_wall_normal()
			wall_normal_x = wall_normal.x
			has_air_dashed = false
			has_plunged = false
			CoyoteTimer.stop()
			coyote_time_activated = true
			if velocity.y >= 0.0:
				has_jumped = false
				is_wall_jumping = false
			wall_normal_x = get_wall_normal().x
			wall_contact_coyote = WALL_CONTACT_COYOTE_TIME
			PlungeLockTimer.stop()
		elif wall_contact_coyote > 0.0:
			wall_contact_coyote -= delta

func update_facing_direction(x_input: float) -> void:
	if x_input != 0.0 and wall_jump_lock <= 0.0 and not is_dashing and not is_wall_jumping:
		look_dir_x = sign(x_input)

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
			is_wall_jumping = false
			wall_normal_x = get_wall_normal().x
			look_dir_x = sign(wall_normal_x)
			wall_contact_coyote = 0.0
		elif wall_contact_coyote > 0.0:
			look_dir_x = sign(wall_normal_x)
			wall_contact_coyote = 0.0

		velocity.x = look_dir_x * (current_speed + 250.0)
		$DashTimer.start()
		$DashCoolDownTimer.start()
		apply_squash_stretch(Vector2(1.35, 0.70))

func _on_dash_timer_timeout() -> void:
	is_dashing = false

	var x_input: float = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	if x_input == 0.0:
		velocity.x = look_dir_x * 600.0 # Slides to a stop over ~0.4s (480 / 1200 decel)
	else:
		velocity.x = clamp(velocity.x, -current_speed, current_speed)

func _on_dash_cool_down_timer_timeout() -> void:
	can_dash = true

#endregion

#region MOVEMENT FUNCTIONS

func handle_jumps() -> void:
	if Input.is_action_just_pressed("jump") and JumpBufferTimer.is_stopped():
		JumpBufferTimer.start()

	if JumpBufferTimer.is_stopped():
		return

	# Normal Floor / Coyote Jump
	if (!CoyoteTimer.is_stopped() or is_on_floor()) and not has_jumped:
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
		velocity.x = wall_normal_x * wall_jump_push_force
		look_dir_x = -sign(wall_normal_x)
		apply_squash_stretch(Vector2(0.70, 1.35))
		wall_jump_lock = WALL_JUMP_LOCK_TIME
		wall_contact_coyote = 0.0
		has_plunged = false
		is_wall_jumping = true
		JumpBufferTimer.stop()

func handle_horizontal_movement(delta: float, x_input: float) -> void:

	var speed_multiplier: float = 1.5 if is_boomerang_out else 1.0
	var jump_multiplier: float = 1.25 if is_boomerang_out else 1.0

	current_speed = RUN_SPEED * speed_multiplier
	jump_height = RUN_JUMP_HEIGHT * jump_multiplier

	if is_dashing:
		velocity.x = look_dir_x * (current_speed + 250.0)
		return

	#Acceleration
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

func handle_verticle_movement(delta: float, x_input: float) -> void:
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

	# Variable Jump and Ceiling Bonk
	if Input.is_action_just_released("jump") and velocity.y < 0:
		velocity.y *= JUMP_RELEASE_MULTIPLIER
	if is_on_ceiling() and velocity.y < 0:
		velocity.y = 0.0

	# Vertical air state: Wall slide / Plunge / Normal fall
	if is_on_wall() and velocity.y > 0.0 and x_input != 0.0:
		is_plunging = false
		SlamShape.disabled = true
		SlamHitBox.reset_hits()
		look_dir_x = -sign(wall_normal_x)
		velocity.y = min(velocity.y + gravity_wall * delta, max_wall_slide_speed)
	elif (can_start_plunge or is_plunging) and not is_on_wall():
		apply_plunge(delta)
	else:
		var boomerang_grav_mult: float = 1.10 if is_boomerang_out else 1.0
		var active_gravity: float = gravity_normal * boomerang_grav_mult * (fall_multiplier if velocity.y > 0.0 else 1.0)
		velocity.y = min(velocity.y + active_gravity * delta, max_fall_speed)

func handle_corner_correction() -> void:
	#Head Nudge
	if velocity.y < jump_height / 2.0:
		var head_collision: Array = [
			$HeadNudge/Left_HeadNudge.is_colliding(),
			$HeadNudge/Left_HeadNudge2.is_colliding(),
			$HeadNudge/Right_HeadNudge.is_colliding(),
			$HeadNudge/Right_HeadNudge2.is_colliding()
		]
		if head_collision.count(true) == 1:
			if head_collision[0]:
				global_position.x += 6.0
			if head_collision[2]:
				global_position.x -= 6.0

	# Ledge Hop
	if is_on_wall() and velocity.y > -120.0 and velocity.y < -20.0 and abs(velocity.x) > 15.0:
		var ledge_hop_vy: float = jump_height / 2.2
		if $HeadNudge/Left_LedgeHop.is_colliding() and !$HeadNudge/Left_LedgeHop2.is_colliding() and velocity.x < 0:
			velocity.y = min(velocity.y, ledge_hop_vy)
		if $HeadNudge/Right_LedgeHop.is_colliding() and !$HeadNudge/Right_LedgeHop2.is_colliding() and velocity.x > 0:
			velocity.y = min(velocity.y, ledge_hop_vy)

func start_charged_jump() -> void:
	has_jumped = true
	velocity.y = jump_height
	PlungeLockTimer.start(0.08)
	apply_squash_stretch(Vector2(0.70, 1.35))

func apply_plunge(delta) -> void:
	is_wall_jumping = false
	if not is_plunging:
		SlamHitBox.reset_hits()
	SlamShape.disabled = false
	is_plunging = true
	has_plunged = true
	is_dashing = false
	if velocity.y < PLUNGE_START_SPEED:
		velocity.y = PLUNGE_START_SPEED

	var plunge_gravity: float = gravity_normal * fall_multiplier * FAST_FALL_MULTIPLIER
	velocity.y = min(velocity.y + plunge_gravity * delta, MAX_FAST_FALL_SPEED)
	visual.scale = visual.scale.lerp(base_visual_scale * Vector2(0.75, 1.30) * mass_scale, 12.0 * delta)

func handle_landing_effects(was_grounded: bool, pre_land_vy: float, x_input: float) -> void:
	if is_on_floor() and not was_grounded:
		var impact: float = clamp((pre_land_vy - 450.0) / 1800.0, 0.0, 1.0)
		var squash_x: float = lerp(1.12, 1.75, impact)
		var squash_y: float = lerp(0.88, 0.45, impact)
		apply_squash_stretch(Vector2(squash_x, squash_y))

		# Reset landing flags immediately so nothing blocks an instant jump
		has_air_dashed = false
		has_jumped = false
		has_plunged = false
		coyote_time_activated = false
		PlungeLockTimer.stop()

		if is_plunging:
			is_plunging = false
			has_plunged = true # Blocks S-spam during the tiny hop
			_trigger_plunge_slam()
			visual.trigger_plunge(0.6)
			if pre_land_vy > PLUNGE_MIN_IMPACT_VY:
				var glide_dir: float = sign(x_input) if x_input != 0.0 else look_dir_x
				velocity.x = glide_dir * PLUNGE_LAND_GLIDE_SPEED
				get_tree().call_group("camera", "apply_shake", 5.0)
			else:
				get_tree().call_group("camera", "apply_shake", 3.0)

			# If Jump was buffered before landing, jump immediately instead of doing the micro-hop
			if not JumpBufferTimer.is_stopped():
				JumpBufferTimer.stop()
				has_jumped = true
				has_plunged = false
				coyote_time_activated = true
				velocity.y = jump_height
				PlungeLockTimer.start(0.08)
				apply_squash_stretch(Vector2(0.72, 1.32))
				return

			# Otherwise do the tiny visual/physical bounce
			velocity.y = PLUNGE_MICRO_HOP_VELOCITY
			play_visual_slime_bounce()
			return

		# Normal landing (not from a plunge): fire any buffered jump on frame 1
		if not JumpBufferTimer.is_stopped():
			JumpBufferTimer.stop()
			CoyoteTimer.stop()
			has_jumped = true
			coyote_time_activated = true
			start_charged_jump()

#endregion

#region VISUAL FUNCTIONS

func play_visual_slime_bounce() -> void:
	if scale_tween and scale_tween.is_valid():
		scale_tween.kill()
	is_tweening_scale = true

	var base := base_visual_scale * mass_scale
	scale_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	scale_tween.tween_property(visual, "scale", base_visual_scale * Vector2(1.35, 0.70) * mass_scale, 0.05)
	scale_tween.tween_property(visual, "scale", base_visual_scale * Vector2(0.86, 1.18) * mass_scale, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	scale_tween.tween_property(visual, "scale", base, 0.08)

func apply_squash_stretch(new_scale: Vector2) -> void:
	if scale_tween and scale_tween.is_valid():
		scale_tween.kill()
	is_tweening_scale = false
	visual.scale = base_visual_scale * new_scale * mass_scale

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

	if not is_tweening_scale:
		var scale_weight: float = 1.0 - exp(-16.0 * delta)
		visual.scale = visual.scale.lerp(target_scale, scale_weight)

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

	# Flashes white and cools off to show dash cooldown
	if _slowmo_active:
		visual.modulate = visual.modulate.lerp(Color(0.589, 0.589, 0.589, 1.0), 15.0 * delta)
	elif not $DashCoolDownTimer.is_stopped():
		var progress: float = $DashCoolDownTimer.time_left / $DashCoolDownTimer.wait_time
		var flash_tint := Color(1.8, 1.8, 1.8, 1.0)
		visual.modulate = Color.WHITE.lerp(flash_tint, progress)
	else:
		visual.modulate = visual.modulate.lerp(Color.WHITE, 15.0 * delta)

#endregion

#===============================================================================
# BOOMERANG AND ATTACKS
#===============================================================================

#region ATTACK FUNCTIONS

func set_boomerang_out(out: bool, catch_success: bool = true) -> void:
	is_boomerang_out = out
	mass_scale = 0.8 if out else 1.0

	if out:
		spend_temp_hp_for_throw()
	else:
		set_catch_slowmo(false)
		resolve_boomerang_catch(catch_success)
		if catch_success and visual.has_method("trigger_happy"):
			visual.trigger_happy(0.6)

	velocity.y = transition_jump

	$CollisionShape2D.scale = Vector2.ONE * mass_scale
	$CollisionShape2D.position.y = base_collision_pos.y + (1.0 - mass_scale) * collision_half_height
	visual.scale = base_visual_scale * mass_scale
	
func _on_aim_released(vector: Variant) -> void:
	if is_boomerang_out or vector.length() < 5.0:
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
				target.take_damage(final_damage)

	await get_tree().create_timer(0.12).timeout
	SlamShape.disabled = true

func take_damage(amount: float, source_x: float = global_position.x) -> void:
	if not is_alive or invuln_timer > 0.0 or is_dashing:
		return

	current_hp = max(0.0, current_hp - amount)
	invuln_timer = 0.65 # Brief i-frames so one slash can't hit twice

	if hp_bar:
		hp_bar.health = current_hp

	var knock_dir := signf(global_position.x - source_x)
	if knock_dir == 0.0:
		knock_dir = -look_dir_x
	velocity = Vector2(knock_dir * 420.0, -320.0)
	visual.modulate = Color(2.2, 0.45, 0.45, 1.0)
	get_tree().call_group("camera", "apply_shake", 4.5)

	if visual.has_method("trigger_hurt"):
		visual.trigger_hurt(0.4)

	if current_hp <= 0.0:
		_die()

func heal(amount: float) -> void:
	# Cap healing so current_hp + temp_spent_hp never exceeds max_hp
	var max_allowed := max_hp - temp_spent_hp
	current_hp = min(max_allowed, current_hp + amount)
	if hp_bar:
		hp_bar.health = current_hp

# Call this when throwing the boomerang
func spend_temp_hp_for_throw() -> void:
	# Non-lethal: always leave Droppy with at least 1.0 HP
	var actual_cost: float = min(boomerang_hp_cost, max(0.0, current_hp - 1.0))
	current_hp -= actual_cost
	temp_spent_hp = actual_cost

	if hp_bar:
		hp_bar.temp_spent_hp = temp_spent_hp
		hp_bar.health = current_hp

# Call this when catching the boomerang:
# catch_success = true for Perfect/Good catch (refunds temp HP)
# catch_success = false for Missed catch (forfeits temp HP and triggers damage trail)
func resolve_boomerang_catch(catch_success: bool) -> void:
	if catch_success:
		current_hp = min(max_hp, current_hp + temp_spent_hp)

	temp_spent_hp = 0.0
	if hp_bar:
		hp_bar.temp_spent_hp = 0.0
		hp_bar.health = current_hp

func _die() -> void:
	if not is_alive:
		return
	is_alive = false
	velocity = Vector2.ZERO
	
	
	SlamShape.set_deferred("disabled", true)
	if has_node("HurtBox/CollisionShape2D"):
		$HurtBox/CollisionShape2D.set_deferred("disabled", true)

	# Clean up active boomerang if one is flying
	if is_instance_valid(active_boomerang):
		active_boomerang.queue_free()
		active_boomerang = null

	# Play hurt/closed eyes and squish flat into a puddle
	if visual.has_method("trigger_hurt"):
		visual.trigger_hurt(999.0)
	apply_squash_stretch(Vector2(1.45, 0.55))

	died.emit()
	set_catch_slowmo(false)
	GameManager.trigger_defeat()


var _slowmo_active: bool = false

func set_catch_slowmo(active: bool) -> void:
	if _slowmo_active == active or get_tree().paused:
		return
	_slowmo_active = active
	Engine.time_scale = 0.9 if active else 1.0
	
#endregion
