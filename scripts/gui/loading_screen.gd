class_name LoadingScreen
extends CanvasLayer
## Full-screen avalanche curtain. Resident for the whole run, but only renders and only
## blocks input while a scene change is in flight.

const TRANSITION_SHOW_ANIMATION_NAME: StringName = &"transition_show"
const TRANSITION_HIDE_ANIMATION_NAME: StringName = &"transition_hide"

@export var animation_player: AnimationPlayer
@export var sub_viewport: SubViewport


func _ready() -> void:
	# One render so the ViewportTexture is valid before the first reveal.
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	visible = false


func show_screen() -> void:
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	visible = true


## Also stops the ColorRect eating every mouse event. Call once animate_hide has finished.
func hide_screen() -> void:
	visible = false
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func is_shown() -> bool:
	return visible


# Not coroutines: callers overlap the wipe with real loading.
func animate_show() -> void:
	animation_player.play(TRANSITION_SHOW_ANIMATION_NAME)


func animate_hide() -> void:
	animation_player.play(TRANSITION_HIDE_ANIMATION_NAME)


## Resolves when the current wipe finishes, or immediately if none is playing. Polls
## because animation_finished resumes on any animation, not the one we started.
func await_transition() -> void:
	while animation_player.is_playing():
		await get_tree().process_frame
