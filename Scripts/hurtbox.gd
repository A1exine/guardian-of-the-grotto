class_name HurtBox
extends Area2D

func _ready() -> void:
	area_entered.connect(_on_area_entered)

func _on_area_entered(area: Area2D) -> void:
	if not area is HitBox:
		return
	if not area.can_hit(owner):
		return

	var final_damage: float = area.damage

	# 1. Boomerang applies Slime slow + green tint
	if area is BoomerangHitBox and owner.has_method("apply_slime"):
		owner.apply_slime()

	# 2. Plunge Slam deals 1.5x damage (60 vs 40) to slimed enemies
	if area.name == "SlamHitBox" and owner.get("is_slimed"):
		final_damage *= 1.5

	if owner.has_method("take_damage"):
		owner.take_damage(final_damage)
