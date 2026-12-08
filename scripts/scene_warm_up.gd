class_name SceneWarmUp
extends Node
## Optional per-scene pre-roll. Add a node extending this as a direct child of a scene
## root and SceneManager runs it after the scene enters the tree, before the curtain lifts.


## Override with the scene's pre-roll, awaiting process_frame between batches so the
## curtain keeps animating. The base await also keeps this a coroutine for the type checker.
func run() -> void:
	await get_tree().process_frame
