extends Area2D

class_name HolyWaterPool

signal pool_depleted

@export var max_water: float = 100.0
@export var current_water: float = 100.0
@export var water_bar: ProgressBar

@onready var holywater_ui: Control = $holywater
var _flash_tween: Tween

func _flash_ui(flash_color: Color, seconds: float) -> void:
	if not is_instance_valid(holywater_ui):
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	
	holywater_ui.modulate = flash_color
	_flash_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_flash_tween.tween_property(holywater_ui, "modulate", Color.WHITE, seconds)
	
func _ready() -> void:
	add_to_group("holy_water_pool")
	current_water = max_water
	_update_bar()

func steal_water(amount: float) -> void:
	current_water = max(0.0, current_water - amount)
	_update_bar()
	if current_water <= 0.0:
		pool_depleted.emit()
	_flash_ui(Color(1.6, 0.25, 0.25, 1.0), 0.6)

func restore_water(amount: float) -> void:
	if current_water <= 0.0:
		return
	current_water = min(max_water, current_water + amount)
	_update_bar()
	_flash_ui(Color(0.3, 1.6, 1.8, 1.0), 2.0)

func _update_bar() -> void:
	if water_bar:
		water_bar.max_value = max_water
		water_bar.value = current_water
