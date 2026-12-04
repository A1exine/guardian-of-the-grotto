class_name CastShadow
extends Node2D

@onready var shadow: PointLight2D = $shadow
@onready var shadow_sprite: Sprite2D = $shadow1
@onready var ray_cast_2d: RayCast2D = $RayCast2D

@export var max_shadow_distance: float = 500.0
@export var foot_offset_y: float = 0.0
@export var fade_speed: float = 16.0
@export var ground_floor_y: float = 880.0

var player: CharacterBody2D = null
var base_sprite_alpha: float = 1.0
var base_light_energy: float = 1.0

func _ready() -> void:
	player = get_parent() as CharacterBody2D
	if shadow_sprite:
		base_sprite_alpha = shadow_sprite.modulate.a
	if shadow:
		base_light_energy = shadow.energy
	ray_cast_2d.target_position = Vector2(0.0, max_shadow_distance)
	ray_cast_2d.exclude_parent = true
	ray_cast_2d.hit_from_inside = false

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return

	var is_grounded: bool = player.is_on_floor() and player.velocity.y >= 0.0
	if shadow_sprite:
		var target_alpha: float = base_sprite_alpha if is_grounded else 0.0
		shadow_sprite.modulate.a = move_toward(shadow_sprite.modulate.a, target_alpha, fade_speed * delta)

	ray_cast_2d.global_rotation = 0.0
	ray_cast_2d.target_position = Vector2(0.0, max_shadow_distance)
	ray_cast_2d.force_raycast_update()

	if is_grounded or not ray_cast_2d.is_colliding():
		shadow.visible = false
		shadow.energy = 0.0
		return

	var hit_y: float = ray_cast_2d.get_collision_point().y + foot_offset_y

	if hit_y < ground_floor_y - 2.0 or player.global_position.y < ground_floor_y - 2.0:
		shadow.visible = false
		shadow.energy = 0.0
		return

	shadow.visible = true
	shadow.global_position.x = ray_cast_2d.global_position.x
	shadow.global_position.y = hit_y

	var dist: float = clampf(hit_y - ray_cast_2d.global_position.y, 0.0, max_shadow_distance)
	var height_ratio: float = clampf(1.0 - (dist / max_shadow_distance), 0.0, 1.0)
	shadow.energy = base_light_energy * height_ratio
