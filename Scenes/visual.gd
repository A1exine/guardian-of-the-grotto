extends Node2D

@onready var body_sprite: Sprite2D = $Body
@onready var holy_heart: Sprite2D = $HolyHeart
@onready var face_anim: AnimatedSprite2D = $AnimatedEyes

var hurt_timer: float = 0.0
var happy_timer: float = 0.0
var plunge_timer: float = 0.0

func _process(delta: float) -> void:
	if hurt_timer > 0.0:
		hurt_timer -= delta
	if happy_timer > 0.0:
		happy_timer -= delta
	if plunge_timer > 0.0:
		plunge_timer -= delta

func trigger_hurt(duration: float = 0.4) -> void:
	hurt_timer = duration

func trigger_happy(duration: float = 0.6) -> void:
	happy_timer = duration

func trigger_plunge(duration: float = 0.05) -> void:
	plunge_timer = duration

func update_state(
	look_dir: int,
	is_aiming: bool,
	is_dashing: bool,
	is_plunging: bool,
	is_wall_sliding: bool,
	is_airborne: bool
) -> void:
	var flip := look_dir > 0
	face_anim.flip_h = flip
	
	var target_anim := "open"
	
	if hurt_timer > 0.0 or plunge_timer > 0.0 or is_plunging:
		target_anim = "closed"
	elif happy_timer > 0.0:
		target_anim = "happy"
	elif is_aiming:
		target_anim = "meh"
	elif is_dashing:
		target_anim = "meh"
	#elif is_airborne:
		#target_anim = "closed"
		#if blink_timer > 0.0:
			#target_anim = "open"
		
		
	if face_anim.animation != target_anim:
		face_anim.play(target_anim)
