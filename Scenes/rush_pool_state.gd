extends BaseEnemyState

var pool_target: Node2D

func enter() -> void:
	pool_target = get_tree().get_first_node_in_group("holy_water_pool")

func physics_update(delta: float) -> void:
	if not is_instance_valid(pool_target):
		return
		
	var dir_x: float = sign(pool_target.global_position.x - enemy.global_position.x)
	enemy.velocity.x = dir_x * enemy.get_effective_speed()
	enemy.velocity.y += enemy.gravity * delta
	enemy.move_and_slide()
	
	# Scoop water when reaching the center pool
	if abs(pool_target.global_position.x - enemy.global_position.x) < 48.0:
		enemy.scoop_water(pool_target)
		state_machine.change_state("fleewithwater")
