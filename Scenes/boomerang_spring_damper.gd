extends Sprite2D

@export var spring: float = 320.0
@export var damp: float = 5.5
@export var move_sensitivity: float = 0.025
@export var max_stretch: float = 0.25
@export var wobble_tilt: float = 0.35

@export_group("Positional Offset & Return")
@export var pos_spring: float = 220.0
@export var pos_damp: float = 7.0
@export var pos_impulse_scale: float = 0.25
@export var max_pos_offset: float = 10.0

var displacement: float = 0.0
var velocity: float = 0.0
var pos_displacement: Vector2 = Vector2.ZERO
var pos_velocity: Vector2 = Vector2.ZERO

var _base_scale: Vector2
var _base_rotation: float
var _base_position: Vector2
var _player: CharacterBody2D
var _prev_player_vel: Vector2 = Vector2.ZERO

func _ready() -> void:
	_base_scale = scale
	_base_rotation = rotation
	_base_position = position

func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
		if not is_instance_valid(_player):
			_player = get_tree().root.find_child("Droppy", true, false) as CharacterBody2D

	if is_instance_valid(_player):
		var cur_vel: Vector2 = _player.velocity
		var vel_delta: Vector2 = cur_vel - _prev_player_vel

		var accel_impulse: float = vel_delta.length() * move_sensitivity
		var speed_impulse: float = cur_vel.length() * (move_sensitivity * 0.6) * delta
		velocity += accel_impulse + speed_impulse

		pos_velocity -= vel_delta * pos_impulse_scale
		pos_velocity += cur_vel * (pos_impulse_scale * 0.4) * delta

		_prev_player_vel = cur_vel

	var force: float = -spring * displacement - damp * velocity
	velocity += force * delta
	displacement = clampf(displacement + velocity * delta, -max_stretch, max_stretch)

	scale = Vector2(
		_base_scale.x * (1.0 - displacement * 0.75),
		_base_scale.y * (1.0 + displacement)
	)
	rotation = _base_rotation + (displacement * wobble_tilt)

	var pos_force: Vector2 = -pos_spring * pos_displacement - pos_damp * pos_velocity
	pos_velocity += pos_force * delta
	pos_displacement += pos_velocity * delta
	if pos_displacement.length() > max_pos_offset:
		pos_displacement = pos_displacement.normalized() * max_pos_offset

	position = _base_position + pos_displacement

func jiggle(strength: float = 0.6, knock_dir: Vector2 = Vector2.UP) -> void:
	velocity += strength * 22.0
	pos_velocity += knock_dir.normalized() * (strength * 140.0)
