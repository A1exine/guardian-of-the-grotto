class_name MageEnemy
extends CharacterBody2D

const PROJECTILE_SCENE: PackedScene = preload("res://Scenes/MageProjectile.tscn")

@export var max_hp: float = 45.0
@export var move_speed: float = 220.0
@export var water_steal: float = 5.0
@export var attack_damage: float = 12.0
@export var attack_range: float = 420.0
@export var attack_cooldown: float = 2.2
@export var cast_frame: int = 2
@export var attack_offset: Vector2 = Vector2(100.0, -200.0)

@onready var hp_bar: ProgressBar = $EnemyHP
@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var water_mark: Sprite2D = $WaterMark
@onready var hurtbox: Area2D = $HurtBox
@onready var damage_numbers_origin: Node2D = $DamageNumbersOrigin
@onready var cast_point: Marker2D = $CastPoint

var current_hp: float
var is_slimed: bool = false
var is_fleeing: bool = false
var is_attacking: bool = false
var is_dead: bool = false
var carried_water: float = 0.0
var spawn_x: float
var pool_x: float
var player_ref: Node2D = null
var _hit_tween: Tween
var hurt_timer: float = 0.0
var cooldown_timer: float = 0.0
var _has_fired_this_cast: bool = false
var _cast_point_base_x: float = 32.0

func _ready() -> void:
	add_to_group("enemies")
	current_hp = max_hp
	spawn_x = global_position.x
	player_ref = get_tree().get_first_node_in_group("player")

	if cast_point:
		_cast_point_base_x = absf(cast_point.position.x)

	if hp_bar:
		hp_bar.init_health(max_hp)

	if water_mark:
		water_mark.visible = false

	if anim_sprite:
		anim_sprite.animation_finished.connect(_on_animation_finished)
		anim_sprite.frame_changed.connect(_on_frame_changed)

	var pool := get_tree().get_first_node_in_group("holy_water_pool")
	pool_x = pool.global_position.x if pool else 960.0

func _physics_process(delta: float) -> void:
	if is_dead:
		return

	velocity.y += 1800.0 * delta

	if cooldown_timer > 0.0:
		cooldown_timer -= delta

	if hurt_timer > 0.0:
		hurt_timer -= delta
		velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
		move_and_slide()
		return

	# 1. Stop hovering horizontally while casting a projectile
	if is_attacking:
		velocity.x = 0.0
		move_and_slide()
		return

	# 2. Cast projectile at Droppy if in ranged distance & off cooldown
	if not is_fleeing and cooldown_timer <= 0.0 and is_instance_valid(player_ref):
		if global_position.distance_to(player_ref.global_position) <= attack_range:
			_start_attack()
			return

	# 3. Hover to pool -> steal water -> flee back to spawn portal
	var target_x: float = spawn_x if is_fleeing else pool_x
	var dir_x: float = sign(target_x - global_position.x)
	var speed: float = move_speed * (0.6 if is_slimed else 1.0) * (0.85 if is_fleeing else 1.0)

	velocity.x = dir_x * speed
	move_and_slide()

	_update_movement_anim(dir_x)

	if not is_fleeing and abs(pool_x - global_position.x) < 48.0:
		is_fleeing = true
		carried_water = water_steal
		if water_mark:
			water_mark.visible = true
		get_tree().call_group("holy_water_pool", "steal_water", carried_water)
	elif is_fleeing and abs(spawn_x - global_position.x) < 32.0:
		queue_free()

func _start_attack() -> void:
	is_attacking = true
	_has_fired_this_cast = false
	velocity.x = 0.0

	if anim_sprite and is_instance_valid(player_ref):
		anim_sprite.flip_h = player_ref.global_position.x < global_position.x
		if cast_point:
			cast_point.position.x = -_cast_point_base_x if anim_sprite.flip_h else _cast_point_base_x

	_play_anim("attack")

func _on_frame_changed() -> void:
	if not anim_sprite or is_dead:
		return

	if anim_sprite.animation == "attack" and anim_sprite.frame == cast_frame and not _has_fired_this_cast:
		_has_fired_this_cast = true
		_fire_projectile()

func _fire_projectile() -> void:
	if not is_instance_valid(player_ref):
		return

	var proj := PROJECTILE_SCENE.instantiate()
	get_parent().add_child(proj)

	var origin := cast_point.global_position if cast_point else global_position + Vector2(0, -32)
	var target := player_ref.global_position + Vector2(0, -32)
	proj.global_position = origin
	proj.launch(target - origin, attack_damage)

func _update_movement_anim(dir_x: float) -> void:
	if not anim_sprite:
		return
	if dir_x != 0.0:
		anim_sprite.flip_h = dir_x < 0.0
	_play_anim("idle_hover")

func _play_anim(anim_name: String) -> void:
	if not anim_sprite:
		return
	if anim_sprite.animation != anim_name:
		anim_sprite.play(anim_name)

	if anim_name == "attack":
		var dir_sign := -1.0 if anim_sprite.flip_h else 1.0
		anim_sprite.offset = Vector2(attack_offset.x * dir_sign, attack_offset.y)
	else:
		anim_sprite.offset = Vector2.ZERO

func _on_animation_finished() -> void:
	if anim_sprite and anim_sprite.animation == "attack":
		is_attacking = false
		cooldown_timer = attack_cooldown * (1.25 if is_slimed else 1.0)
		_play_anim("idle_hover")

func take_damage(amount: float, from_boomerang: bool = false, source_x: float = global_position.x) -> void:
	if is_dead:
		return

	current_hp = max(0.0, current_hp - amount)
	if hp_bar:
		hp_bar.health = current_hp

	# Interrupt spell cast if hit mid-windup
	is_attacking = false

	var knock_dir: float = signf(global_position.x - source_x)
	if knock_dir == 0.0 and anim_sprite:
		knock_dir = 1.0 if anim_sprite.flip_h else -1.0
	velocity = Vector2(knock_dir * 260.0, -160.0)
	hurt_timer = 0.16

	_flash_hit()

	var hit_type := DamageNumbers.HitType.NORMAL
	if from_boomerang:
		hit_type = DamageNumbers.HitType.BOOMERANG
	elif is_slimed:
		hit_type = DamageNumbers.HitType.SLIMED_CRIT

	if damage_numbers_origin:
		DamageNumbers.display_number(amount, damage_numbers_origin.global_position, hit_type)

	if current_hp <= 0.0:
		_die()

func apply_slime() -> void:
	is_slimed = true
	if anim_sprite and not is_dead:
		if _hit_tween and _hit_tween.is_valid():
			_hit_tween.kill()
		anim_sprite.modulate = Color(0.45, 1.0, 0.85, 1.0)
		anim_sprite.speed_scale = 0.8

func _flash_hit() -> void:
	if not anim_sprite:
		return
	if _hit_tween and _hit_tween.is_valid():
		_hit_tween.kill()

	var base_tint := Color(0.45, 1.0, 0.85, 1.0) if is_slimed else Color.WHITE
	anim_sprite.modulate = Color(2.2, 0.7, 0.7, 1.0)
	_hit_tween = create_tween()
	_hit_tween.tween_property(anim_sprite, "modulate", base_tint, 0.12)

func _die() -> void:
	if is_dead:
		return
	is_dead = true

	if hurtbox:
		hurtbox.set_deferred("monitorable", false)
		hurtbox.set_deferred("monitoring", false)

	if carried_water > 0.0:
		get_tree().call_group("holy_water_pool", "restore_water", carried_water)
		carried_water = 0.0

	if anim_sprite:
		var tween := create_tween()
		tween.tween_property(anim_sprite, "modulate:a", 0.0, 1.0)
		await tween.finished

	queue_free()
