extends ProgressBar

@onready var timer: Timer = $Timer
@onready var damage_bar: ProgressBar = $DamageBar

var damage_tween: Tween
var health = 0 : set = _set_health

func _set_health(new_health):
	var prev_health = health
	health = min(max_value, new_health)
	value = health
	
	if health <= 0:
		queue_free()
		return
	
	if health < prev_health:
		timer.start()
	else:
		if damage_tween and damage_tween.is_valid():
			damage_tween.kill()
		damage_bar.value = health

func init_health(_health):
	max_value = _health
	health = _health
	value = health
	damage_bar.max_value = health
	damage_bar.value = health

func _on_timer_timeout() -> void:
	if damage_tween and damage_tween.is_valid():
		damage_tween.kill()
	damage_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	damage_tween.tween_property(damage_bar, "value", health, 0.35)
