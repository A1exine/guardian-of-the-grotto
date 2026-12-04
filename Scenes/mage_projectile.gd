class_name MageProjectile
extends Area2D

@export var speed: float = 520.0
@export var damage: float = 12.0
@export var lifetime: float = 4.0

var direction: Vector2 = Vector2.RIGHT

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(lifetime).timeout.connect(queue_free)

func launch(dir: Vector2, proj_damage: float) -> void:
	direction = dir.normalized()
	damage = proj_damage
	rotation = direction.angle()

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta

func _on_area_entered(area: Area2D) -> void:
	if area.owner and area.owner.is_in_group("player") and area.owner.has_method("take_damage"):
		area.owner.take_damage(damage, global_position.x)
		queue_free()

func _on_body_entered(_body: Node2D) -> void:
	# Despawn if the bolt hits a wall or floor
	queue_free()
