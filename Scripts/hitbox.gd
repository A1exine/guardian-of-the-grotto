class_name HitBox
extends Area2D

@export var damage: float = 15

var hit_targets: Array[Node] = []

func reset_hits() -> void:
	hit_targets.clear()

func can_hit(target: Node) -> bool:
	if target in hit_targets:
		return false
	hit_targets.append(target)
	return true
