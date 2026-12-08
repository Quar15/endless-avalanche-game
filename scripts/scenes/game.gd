extends Node2D
## Placeholder gameplay root. Runs standalone under F6 and swaps back on the menu action.

@export var warm_up: TerrainWarmUp


func _ready() -> void:
	InputManager.menu_pressed.connect(_on_menu_pressed)


func _on_menu_pressed() -> void:
	await SceneManager.load_main_menu()
