extends Area2D

class_name HolyWaterPool

signal water_changed(current_percent: float)
signal pool_depleted

@export var max_water: float = 100.0
@export var current_water: float = 100.0
@export var water_bar: ProgressBar # Drag your top-center Holy Water ProgressBar here in the Inspector

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

func _ready() -> void:
	add_to_group("holy_water_pool")
	current_water = clamp(current_water, 0.0, max_water)
	_update_visuals()
	pool_depleted.connect(GameManager.trigger_defeat)

func steal_water(amount: float) -> void:
	if current_water <= 0.0 or amount <= 0.0:
		return
		
	current_water = max(0.0, current_water - amount)
	_update_visuals()
	water_changed.emit(current_water)
	
	# Flash red/warning tint when water is scooped
	if sprite:
		var tween := create_tween()
		sprite.modulate = Color(1.5, 0.6, 0.6)
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.25)
	
	if current_water <= 0.0:
		pool_depleted.emit()

func restore_water(amount: float) -> void:
	if current_water <= 0.0 or amount <= 0.0:
		return
		
	current_water = min(max_water, current_water + amount)
	_update_visuals()
	water_changed.emit(current_water)
	
	# Flash bright cyan/glow tint when stolen water returns
	if sprite:
		var tween := create_tween()
		sprite.modulate = Color(0.6, 1.4, 1.6)
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.25)

func _update_visuals() -> void:
	if water_bar:
		water_bar.max_value = max_water
		water_bar.value = current_water
	
	# Optional: If your Sprite2D uses a 3-frame spritesheet (Frame 0 = 100%, Frame 1 = 50%, Frame 2 = Low)
	if sprite and sprite.hframes >= 3:
		var ratio := current_water / max_water
		if ratio > 0.5:
			sprite.frame = 0
		elif ratio > 0.2:
			sprite.frame = 1
		else:
			sprite.frame = 2
