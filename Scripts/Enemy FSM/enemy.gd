class_name Enemy

extends CharacterBody2D

@export var max_hp: float = 50.0
@export var move_speed: float = 260.0
@export var water_steal: float = 5.0
@export var attack_damage: float = 12.0
@export var attack_range: float = 85.0
@export var attack_offset: Vector2 = Vector2(100.0, -200.0)

@onready var hp_bar: ProgressBar = $EnemyHP
@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var water_mark: Sprite2D = $WaterMark
@onready var attack_hitbox: Area2D = $AttackHitBox
@onready var hurtbox: Area2D = $HurtBox
@onready var damage_numbers_origin: Node2D = $DamageNumbersOrigin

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

func _ready() -> void:
	add_to_group("enemies")
	current_hp = max_hp
	spawn_x = global_position.x
	player_ref = get_tree().get_first_node_in_group("player")
	
	
	if hp_bar:
		hp_bar.init_health(max_hp)
	
	if water_mark:
		water_mark.visible = false
	
	if attack_hitbox:
		attack_hitbox.monitoring = false
		attack_hitbox.monitorable = false
		
	if anim_sprite:
		anim_sprite.animation_finished.connect(_on_animation_finished)
		anim_sprite.frame_changed.connect(_on_frame_changed)
		
	var pool := get_tree().get_first_node_in_group("holy_water_pool")
	pool_x = pool.global_position.x if pool else 960.0

func _physics_process(delta: float) -> void:
	if is_dead:
		return
		
	velocity.y += 1800.0 * delta
	
	if hurt_timer > 0.0:
		hurt_timer -= delta
		velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
		move_and_slide()
		return
	
	# 1. Lock movement while swinging the sword
	if is_attacking:
		velocity.x = 0.0
		move_and_slide()
		return
	
	# 2. Swing at Droppy if in range (unless fleeing with stolen water)
	if not is_fleeing and is_instance_valid(player_ref):
		if global_position.distance_to(player_ref.global_position) <= attack_range:
			_start_attack()
			return
	
	# 3. Walk to pool -> steal water -> flee back to spawn portal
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
	velocity.x = 0.0
	if attack_hitbox and attack_hitbox.has_method("reset_hits"):
		attack_hitbox.reset_hits()
	if anim_sprite and is_instance_valid(player_ref):
		anim_sprite.flip_h = player_ref.global_position.x < global_position.x
	_play_anim("attack")

func _on_frame_changed() -> void:
	if not (attack_hitbox and anim_sprite):
		return
		
	var slash_active := anim_sprite.animation == "attack" and anim_sprite.frame in [2, 3]
	attack_hitbox.monitoring = slash_active
	attack_hitbox.monitorable = slash_active
	attack_hitbox.scale.x = -1.0 if anim_sprite.flip_h else 1.0
	
	if slash_active:
		for area in attack_hitbox.get_overlapping_areas():
			if area.owner and area.owner.is_in_group("player") and area.owner.has_method("take_damage"):
				if not attack_hitbox.has_method("can_hit") or attack_hitbox.can_hit(area.owner):
					area.owner.take_damage(attack_damage, global_position.x)

func _update_movement_anim(dir_x: float) -> void:
	if not anim_sprite:
		return
	if dir_x != 0.0:
		anim_sprite.flip_h = dir_x < 0.0
		
	if not is_on_floor():
		_play_anim("fall")
	elif abs(velocity.x) > 10.0:
		_play_anim("walk" if is_slimed else "run")
	else:
		_play_anim("idle")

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
		if attack_hitbox:
			attack_hitbox.monitoring = false
			attack_hitbox.monitorable = false
		_play_anim("idle")

func take_damage(amount: float, from_boomerang: bool = false, source_x: float = global_position.x) -> void:
	if is_dead:
		return

	current_hp = max(0.0, current_hp - amount)
	if hp_bar:
		hp_bar.health = current_hp

	# Interrupt sword swing if mid-attack
	is_attacking = false
	if attack_hitbox:
		attack_hitbox.set_deferred("monitoring", false)
		attack_hitbox.set_deferred("monitorable", false)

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


func apply_knockback(impulse: Vector2, stun_duration: float = 0.28) -> void:
	if is_dead:
		return

	is_attacking = false
	if attack_hitbox:
		attack_hitbox.set_deferred("monitoring", false)
		attack_hitbox.set_deferred("monitorable", false)

	velocity = impulse
	hurt_timer = stun_duration

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	
	if attack_hitbox:
		attack_hitbox.set_deferred("monitoring", false)
	if hurtbox:
		hurtbox.set_deferred("monitorable", false)
		hurtbox.set_deferred("monitoring", false)
		
	# Return stolen water back to the pool if killed before reaching the exit
	if carried_water > 0.0:
		get_tree().call_group("holy_water_pool", "restore_water", carried_water)
		carried_water = 0.0
		
	# Brief fade-out before freeing
	if anim_sprite:
		var tween := create_tween()
		tween.tween_property(anim_sprite, "modulate:a", 0.0, 1.0)
		await tween.finished
		
	queue_free()
