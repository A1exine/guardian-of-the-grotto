extends Area2D

class_name HolyWaterPool

signal pool_depleted

@export var max_water: float = 100.0
@export var current_water: float = 100.0
@export var water_bar: ProgressBar

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

func _ready() -> void:
	add_to_group("holy_water_pool")
	current_water = max_water
	_update_bar()

func steal_water(amount: float) -> void:
	current_water = max(0.0, current_water - amount)
	_update_bar()
	if current_water <= 0.0:
		pool_depleted.emit()

func restore_water(amount: float) -> void:
	if current_water <= 0.0:
		return
	current_water = min(max_water, current_water + amount)
	_update_bar()

func _update_bar() -> void:
	if water_bar:
		water_bar.max_value = max_water
		water_bar.value = current_water
