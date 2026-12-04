class_name BoomerangTracker
extends Node2D

@onready var pointer: Sprite2D = $Pointer
@onready var ray_cast_2d: RayCast2D = $RayCast2D

@export var max_track_height: float = 3000.0
@export var floor_offset_y: float = 0.0
@export var min_scale_at_ceiling: float = 0.55
@onready var boomerang: Node2D = get_parent()

func _ready() -> void:
	pointer.top_level = true
	ray_cast_2d.target_position = Vector2(0.0, max_track_height)
	ray_cast_2d.hit_from_inside = true

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(boomerang):
		pointer.visible = false
		return

	ray_cast_2d.global_position = boomerang.global_position
	ray_cast_2d.global_rotation = 0.0

	if ray_cast_2d.is_colliding():
		pointer.visible = true
		var hit_y: float = ray_cast_2d.get_collision_point().y + floor_offset_y
		pointer.global_position = Vector2(boomerang.global_position.x, hit_y)
	else:
		pointer.visible = false
