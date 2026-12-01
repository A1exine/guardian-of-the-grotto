extends Sprite2D

@onready var TopLight: Sprite2D = $"."

func _ready() -> void:
	var light_tween := create_tween().set_loops()
	light_tween.tween_property(TopLight, "modulate:a", 0.55, 2.5).set_trans(Tween.TRANS_SINE)
	light_tween.tween_property(TopLight, "modulate:a", 0.95, 2.5).set_trans(Tween.TRANS_SINE)
