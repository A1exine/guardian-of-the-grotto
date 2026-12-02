extends ProgressBar

@onready var timer: Timer = $Timer
@onready var damage_bar: ProgressBar = $DamageBar
@onready var temp_hp_bar: ProgressBar = $TempHPBar

var damage_tween: Tween
var fill_tween: Tween
var health: float = 0.0 : set = _set_health
var temp_spent_hp: float = 0.0 : set = _set_temp_spent_hp

func init_health(_max_hp: float, _current_hp: float) -> void:
	if not damage_bar:
		damage_bar = get_node_or_null("DamageBar")
	if not temp_hp_bar:
		temp_hp_bar = get_node_or_null("TempHPBar")
		
	max_value = _max_hp
	if damage_bar:
		damage_bar.max_value = _max_hp
	if temp_hp_bar:
		temp_hp_bar.max_value = _max_hp
	
	temp_spent_hp = 0.0
	health = _current_hp
	value = health
	if damage_bar:
		damage_bar.value = health
	if temp_hp_bar:
		temp_hp_bar.value = health

func _set_health(new_health: float) -> void:
	var prev_total := health + temp_spent_hp
	var prev_health := health
	health = clamp(new_health, 0.0, max_value)
	var new_total := health + temp_spent_hp

	if fill_tween and fill_tween.is_valid():
		fill_tween.kill()
	if health > prev_health:
		fill_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		fill_tween.tween_property(self, "value", health, 0.15)
	else:
		value = health

	if temp_hp_bar:
		temp_hp_bar.value = new_total

	if new_total < prev_total:
		timer.start()
	elif damage_bar and new_total >= damage_bar.value:
		if damage_tween and damage_tween.is_valid():
			damage_tween.kill()
		damage_bar.value = new_total

func _set_temp_spent_hp(amount: float) -> void:
	var prev_total := health + temp_spent_hp
	temp_spent_hp = max(0.0, amount)
	var new_total := health + temp_spent_hp

	if temp_hp_bar:
		temp_hp_bar.value = new_total

	if new_total < prev_total:
		timer.start()
	elif damage_bar and new_total > damage_bar.value:
		if damage_tween and damage_tween.is_valid():
			damage_tween.kill()
		damage_bar.value = new_total

func _on_timer_timeout() -> void:
	if not damage_bar:
		return
	if damage_tween and damage_tween.is_valid():
		damage_tween.kill()
	damage_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	damage_tween.tween_property(damage_bar, "value", health + temp_spent_hp, 0.35)
