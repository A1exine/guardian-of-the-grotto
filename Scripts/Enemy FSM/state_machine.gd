class_name StateMachine
extends Node

@export var initial_state: BaseEnemyState
var current_state: BaseEnemyState
var states: Dictionary = {}

func _ready() -> void:
	await owner.ready
	for child in get_children():
		if child is BaseEnemyState:
			states[child.name.to_lower()] = child
			child.state_machine = self
			child.enemy = owner as BaseEnemy
			
	if initial_state:
		change_state(initial_state.name.to_lower())

func _process(delta: float) -> void:
	if current_state:
		current_state.update(delta)

func _physics_process(delta: float) -> void:
	if current_state:
		current_state.physics_update(delta)

func change_state(new_state_name: String) -> void:
	if current_state:
		current_state.exit()
		
	current_state = states.get(new_state_name.to_lower())
	
	if current_state:
		current_state.enter()
