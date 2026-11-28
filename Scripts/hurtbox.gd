class_name HurtBox
extends Area2D

func _init() -> void:
	pass
	
func _ready() -> void:
	area_entered.connect(_on_area_entered)

func _on_area_entered(area: Area2D) -> void:
	print("Touched: ", area.name, " | is HitBox: ", area is HitBox, " | owner has take_damage: ", owner.has_method("take_damage"))
	if not area is HitBox:
		return
	if not area.can_hit(owner):
		return
	if owner.has_method("take_damage"):
		owner.take_damage(area.damage)
