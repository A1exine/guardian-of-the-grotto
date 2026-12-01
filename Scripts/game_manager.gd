extends Node

signal wave_changed(current_wave: int)
signal game_over(won: bool)

var current_wave: int = 1
var enemies_defeated: int = 0
var water_recovered: float = 0.0
var is_run_active: bool = true

func reset_run() -> void:
	current_wave = 1
	enemies_defeated = 0
	water_recovered = 0.0
	is_run_active = true
	get_tree().paused = false

func trigger_defeat() -> void:
	if not is_run_active:
		return
	is_run_active = false
	game_over.emit(false)

func trigger_victory() -> void:
	if not is_run_active:
		return
	is_run_active = false
	game_over.emit(true)
