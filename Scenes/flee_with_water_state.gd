extends BaseEnemyState

var exit_x: float

func enter() -> void:
	# Flee back toward the portal side the enemy spawned from
	exit_x = enemy.spawn_position.x

func physics_update(delta: float) -> void:
	var dir_x: float = sign(exit_x - enemy.global_position.x)
	# Flee at 85% speed (also respects Slime slow)
	enemy.velocity.x = dir_x * (enemy.get_effective_speed() * 0.85)
	enemy.velocity.y += enemy.gravity * delta
	enemy.move_and_slide()
	
	# Escaped through portal with stolen water
	if abs(exit_x - enemy.global_position.x) < 32.0:
		enemy.queue_free()
