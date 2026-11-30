class_name BaseEnemyState
extends Node2D

@export var enemy_hp: float = 50.0
@export var move_speed: float = 400.0
@export var water_steal: float = 5.0
@export var is_slimed: bool = false

@onready var hp_bar: ProgressBar = $EnemyHP

var is_alive: bool = true
var state_machine: StateMachine

func _ready() -> void:
	hp_bar.init_health(enemy_hp)

func take_damage(amount: float) -> void:
	if not is_alive:
		return
		
	enemy_hp = max(0.0, enemy_hp - amount)
	hp_bar.health = enemy_hp
	
	if enemy_hp <= 0.0:
		_die()

func _die() -> void:
	is_alive = false
	queue_free()

func enter() -> void:
	pass
	
func exit() -> void:
	pass

func update(delta: float) -> void:
	pass
	
func physics_update(delta: float) -> void:
	pass
