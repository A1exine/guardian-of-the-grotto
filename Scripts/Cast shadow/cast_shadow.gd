class_name EnemyCastShadow
extends Node2D

@onready var shadow: PointLight2D = $shadow
@onready var shadow_sprite: Sprite2D = $shadow1
@onready var ray_cast_2d: RayCast2D = $RayCast2D

@export var max_shadow_distance: float = 500.0
@export var fade_speed: float = 16.0
@export var center_x_offset: float = -50.0

@onready var enemy: CharacterBody2D = get_parent()
@onready var anim_sprite: AnimatedSprite2D = enemy.get_node_or_null("AnimatedSprite2D")
@onready var base_sprite_alpha: float = shadow_sprite.modulate.a
@onready var base_light_energy: float = shadow.energy

var death_fade: float = 1.0

func _ready() -> void:
	ray_cast_2d.target_position = Vector2(0.0, max_shadow_distance)
	ray_cast_2d.hit_from_inside = false

func _physics_process(delta: float) -> void:
	if not is_instance_valid(enemy):
		return

	if enemy.get("is_dead"):
		death_fade = move_toward(death_fade, 0.0, delta)

	var facing_sign: float = -1.0 if (anim_sprite and anim_sprite.flip_h) else 1.0
	var current_x_offset: float = center_x_offset * facing_sign

	shadow_sprite.position.x = current_x_offset
	ray_cast_2d.position.x = current_x_offset
	ray_cast_2d.global_rotation = 0.0

	var is_grounded: bool = enemy.is_on_floor() and enemy.velocity.y >= 0.0
	var target_alpha: float = (base_sprite_alpha * death_fade) if is_grounded else 0.0
	shadow_sprite.modulate.a = move_toward(shadow_sprite.modulate.a, target_alpha, fade_speed * delta)

	if ray_cast_2d.is_colliding():
		var hit_y: float = ray_cast_2d.get_collision_point().y
		shadow.global_position = Vector2(ray_cast_2d.global_position.x, hit_y)
		
		var dist: float = clampf(hit_y - ray_cast_2d.global_position.y, 0.0, max_shadow_distance)
		shadow.energy = base_light_energy * (1.0 - (dist / max_shadow_distance)) * death_fade
	else:
		shadow.energy = 0.0
