class_name BoomerangHitBox
extends HitBox

func reset_hits() -> void:
	hit_targets.clear()

func can_hit(target: Node) -> bool:
	if target in hit_targets:
		return false
	hit_targets.append(target)
	return true
