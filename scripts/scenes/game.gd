extends Node2D
## Gameplay root. Runs standalone under F6 and swaps back on the menu action.

@export var warm_up: TrailWarmUp
@export var player: Player


func _ready() -> void:
	InputManager.menu_pressed.connect(_on_menu_pressed)
	await _await_reveal()
	player.is_running = true


## SceneManager only runs a warm-up as part of a scene change, so a direct launch has to
## run it here instead.
func _await_reveal() -> void:
	if SceneManager.is_changing_scene():
		await SceneManager.scene_change_finished
	else:
		await warm_up.run()


func _on_menu_pressed() -> void:
	await SceneManager.load_main_menu()
