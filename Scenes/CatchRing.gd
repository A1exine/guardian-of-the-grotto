class_name CatchRing
extends Sprite2D

@export var texture_radius: float = 320.0
@export var start_radius: float = 240.0   # Ring size when boomerang enters catch range
@export var end_radius: float = 36.0      # Ring size right before auto-miss
@export var good_burst_radius: float = 160.0
@export var perfect_burst_radius: float = 280.0

var _tween: Tween

func _ready() -> void:
	visible = false

func reset_ring() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	visible = false

func update_closing(active: bool, progress: float = 0.0, ring_color: Color = Color.WHITE) -> void:
	if _tween and _tween.is_valid():
		return

	visible = active
	if not active:
		return

	var current_radius := lerpf(start_radius, end_radius, clampf(progress, 0.0, 1.0))
	scale = Vector2.ONE * (current_radius / texture_radius)
	modulate = ring_color
	modulate.a = lerpf(0.35, 0.95, progress)

func play_burst(catch_grade: int, _ring_color: Color = Color.WHITE) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()

	visible = true
	_tween = create_tween().set_parallel(true)

	if catch_grade > 0:
		var max_radius := perfect_burst_radius if catch_grade == 2 else good_burst_radius
		scale = Vector2.ONE * (end_radius / texture_radius)
		modulate = Color(1.2, 1.2, 1.2, 1.0)

		_tween.tween_property(self, "scale", Vector2.ONE * (max_radius / texture_radius), 0.28)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "modulate:a", 0.0, 0.28)
	else:
		scale = Vector2.ONE * (90.0 / texture_radius)
		modulate = Color(1.4, 0.15, 0.15, 1.0)

		_tween.tween_property(self, "scale", Vector2.ONE * (130.0 / texture_radius), 0.25)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "modulate:a", 0.0, 0.25)

	_tween.chain().tween_callback(func(): visible = false)
