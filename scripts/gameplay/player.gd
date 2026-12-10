class_name Player
extends Node2D

@export var sprite: Sprite2D

@export_group("Descent")
## World pixels per second, as is max_speed. Acceleration is per second squared.
@export var start_speed: float = 70.0
@export var max_speed: float = 200.0
@export var acceleration: float = 1.5

@export_group("Debug steering")
@export var debug_steering: bool = true
@export var strafe_speed: float = 150.0
@export var strafe_limit_px: float = 48.0

var speed: float = 0.0
## Distance, not position.y, which TrailGenerator periodically rebases.
var distance_travelled: float = 0.0
## game.gd sets this once the scene is revealed. The scene is alive and processing
## before that, so anything that moves has to wait.
var is_running: bool = false


func _ready() -> void:
	speed = start_speed


func _process(delta: float) -> void:
	if not is_running:
		return

	speed = minf(speed + acceleration * delta, max_speed)
	var descent: float = speed * delta
	position.y += descent
	distance_travelled += descent

	if debug_steering:
		var strafe: float = InputManager.move_direction * strafe_speed * delta
		position.x = clampf(position.x + strafe, -strafe_limit_px, strafe_limit_px)
