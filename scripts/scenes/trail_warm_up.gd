class_name TrailWarmUp
extends SceneWarmUp
## Builds the opening stretch of trail before the loading curtain lifts, and holds the skier
## while it does, because the scene is alive and processing during its own warm-up.

@export var trail: TrailGenerator
@export var player: Player
@export var camera: CameraRig

## Screens of trail to have ready at the reveal.
@export var prime_screens: float = 2.0


func run() -> void:
	player.is_running = false
	camera.snap_to_target()
	await trail.prime(player.position.y + camera.get_view_height_px() * prime_screens)
