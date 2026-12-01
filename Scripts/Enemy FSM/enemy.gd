extends CharacterBody2D

@export var max_hp: float = 50.0
@export var move_speed: float = 260.0
@export var water_steal: float = 5.0

var current_hp: float
var is_slimed: bool = false
var is_fleeing: bool = false
var carried_water: float = 0.0
var spawn_x: float
var pool_x: float = 960.0 # Center of your arena

func _ready() -> void:
	add_to_group("enemies")
	current_hp = max_hp
	spawn_x = global_position.x
	var pool := get_tree().get_first_node_in_group("holy_water_pool")
	if pool:
		pool_x = pool.global_position.x

func _physics_process(delta: float) -> void:
	var target_x: float = spawn_x if is_fleeing else pool_x
	var dir_x: float = sign(target_x - global_position.x)
	var speed: float = move_speed * (0.6 if is_slimed else 1.0) * (0.85 if is_fleeing else 1.0)
	
	velocity.x = dir_x * speed
	velocity.y += 1800.0 * delta
	move_and_slide()
	
	if not is_fleeing and abs(pool_x - global_position.x) < 48.0:
		is_fleeing = true
		carried_water = water_steal
		get_tree().call_group("holy_water_pool", "steal_water", carried_water)
	elif is_fleeing and abs(spawn_x - global_position.x) < 32.0:
		queue_free()

func take_damage(amount: float) -> void:
	current_hp -= amount
	if current_hp <= 0.0:
		if carried_water > 0.0:
			get_tree().call_group("holy_water_pool", "restore_water", carried_water)
		queue_free()
