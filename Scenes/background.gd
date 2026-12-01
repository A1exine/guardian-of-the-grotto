extends Node2D

@export var parallax_strength: float = 0.01
@export var smoothing: float = 8.0
@export var arena_center: Vector2 = Vector2(960, 540)

var _layer_depths := {
	"1BackDrop": 1.0,
	"2WaterReflection": 0.85,
	"3Reflection": 0.80,
	"4WeepingLady": 0.65,
	"7CaveBackdrop": -0.35,
	"6TopLight": -0.25,
	"14Spike": -0.50,
	"15Sparkle": -0.70
}

var _base_positions: Dictionary = {}
var _player: Node2D

func _ready() -> void:
	for layer_name in _layer_depths.keys():
		var node := get_node_or_null(layer_name)
		if node is Node2D:
			_base_positions[layer_name] = node.position

func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if not is_instance_valid(_player):
			_player = get_tree().root.find_child("Droppy", true, false)
		return
		
	var offset_from_center := (_player.global_position - arena_center) * parallax_strength

	for layer_name in _base_positions.keys():
		var node := get_node_or_null(layer_name) as Node2D
		if node:
			var depth: float = _layer_depths[layer_name]
			var target_pos: Vector2 = _base_positions[layer_name] - (offset_from_center * depth)
			node.position = node.position.lerp(target_pos, smoothing * delta)
