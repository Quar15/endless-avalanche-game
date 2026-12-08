class_name MainMenuGUI
extends Control

@export var play_button: AnimatedButton
@export var options_button: AnimatedButton
@export var credits_button: AnimatedButton
@export var quit_button: AnimatedButton


func _ready() -> void:
	play_button.pressed.connect(_on_play_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	options_button.disabled = true
	credits_button.disabled = true
	play_button.grab_focus()


func _on_play_pressed() -> void:
	await SceneManager.load_game()


func _on_quit_pressed() -> void:
	get_tree().quit()
