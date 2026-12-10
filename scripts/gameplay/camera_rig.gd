class_name CameraRig
extends Camera2D
## Pinned horizontally to [member centre_x]. Springs vertically to follow [member target].

## Caps the integration step so a long frame cannot destabilise the spring.
const MAX_SPRING_STEP_SECONDS: float = 1.0 / 30.0

@export var centre_x: float = 0.0
@export var target: Node2D

@export_group("Follow")
## Where the target settles down the screen, 0 being the top.
@export_range(0.0, 1.0) var screen_ratio: float = 0.3
## Natural frequency in hertz. Higher is tighter and shortens the lag while descending.
@export_range(0.1, 10.0) var follow_frequency: float = 2.0
## 1.0 settles without overshooting.
@export_range(0.0, 2.0) var damping_ratio: float = 1.0

var _velocity: float = 0.0


func _ready() -> void:
	get_viewport().size_changed.connect(_on_viewport_resized)
	snap_to_target()


func _process(delta: float) -> void:
	if target == null:
		return

	var omega: float = TAU * follow_frequency
	var step: float = minf(delta, MAX_SPRING_STEP_SECONDS)
	var displacement: float = global_position.y - get_follow_target_y()
	# Velocity first, then position. That ordering is what keeps the spring stable.
	_velocity += (-omega * omega * displacement - 2.0 * damping_ratio * omega * _velocity) * step
	global_position = Vector2(centre_x, global_position.y + _velocity * step)


func get_follow_target_y() -> float:
	if target == null:
		return global_position.y
	return target.global_position.y + get_view_height_px() * (0.5 - screen_ratio)


## Jumps to the target with no spring.
func snap_to_target() -> void:
	_velocity = 0.0
	global_position = Vector2(centre_x, get_follow_target_y())


## Visible trail in world pixels. Taller screens see more, since the viewport expands
## past the base height.
func get_view_height_px() -> float:
	return get_viewport_rect().size.y / zoom.y


func get_view_top() -> float:
	return global_position.y - get_view_height_px() * 0.5


func get_view_bottom() -> float:
	return global_position.y + get_view_height_px() * 0.5


func _on_viewport_resized() -> void:
	snap_to_target()
