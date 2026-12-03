extends Node

const CUSTOM_FONT: Font = preload("uid://jk4dhsna0ny8")
enum HitType { NORMAL, BOOMERANG, SLIMED_CRIT }

func display_number(value: float, position: Vector2, hit_type: HitType = HitType.NORMAL) -> void:
	var number := Label.new()
	number.global_position = position
	number.text = str(int(round(value)))
	number.z_index = 5
	number.light_mask = 0

	#var mat := CanvasItemMaterial.new()
	#mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	#number.material = mat

	number.label_settings = LabelSettings.new()
	number.label_settings.font = CUSTOM_FONT
	number.label_settings.font_size = 32 if hit_type == HitType.SLIMED_CRIT else 26

	var main_color: Color
	var halo_color: Color

	match hit_type:
		HitType.SLIMED_CRIT:
			#slimed plunge
			main_color = Color(1.6, 1.35, 0.55, 1.0)
			halo_color = Color(0.773, 0.4, 0.0, 0.631)
		HitType.BOOMERANG:
			#boomerang
			main_color = Color(0.0, 1.36, 1.176, 1.0)
			halo_color = Color(0.059, 0.522, 0.459, 0.596)
		_:
			#standard plunge
			main_color = Color(0.85, 1.25, 1.5, 1.0)
			halo_color = Color(0.075, 0.408, 0.706, 0.686)

	if value == 0:
		main_color = Color(0.8, 0.9, 1.0, 0.4)
		halo_color = Color(0.4, 0.6, 0.8, 0.2)

	number.label_settings.font_color = main_color
	number.label_settings.outline_color = halo_color
	number.label_settings.outline_size = 2
	number.label_settings.shadow_color = halo_color
	number.label_settings.shadow_size = 8
	number.label_settings.shadow_offset = Vector2.ZERO

	call_deferred("add_child", number)

	await number.resized
	number.pivot_offset = number.size / 2.0

	number.modulate.a = 0.0
	number.scale = Vector2(1.2, 1.2)

	var drift_x := randf_range(-14.0, 14.0)
	var tween := get_tree().create_tween().set_parallel(true)

	tween.tween_property(number, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(number, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	tween.tween_property(number, "position:y", number.position.y - 42.0, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(number, "position:x", number.position.x + drift_x, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(number, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN).set_delay(0.5)

	await tween.finished
	number.queue_free()
