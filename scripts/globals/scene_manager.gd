extends Node
## Owns the persistent loading curtain and performs threaded scene swaps.
## [member SceneTree.current_scene] is the source of truth, so running any scene directly
## (F6, or --scene res://...) works without this autoload forcing a scene into the tree.

signal scene_change_started(path: String)
signal scene_change_finished(path: String)
signal scene_change_failed(path: String)

# Paths, not preloads: a preload would resolve the threaded request from cache instantly.
const GAME_SCENE_PATH: String = "res://scenes/game.tscn"
const MAIN_MENU_SCENE_PATH: String = "res://scenes/main_menu.tscn"
const LOADING_SCREEN_PREFAB: PackedScene = preload("uid://cu33xynaskk4n")

const USE_SUB_THREADS: bool = false
## Fallback if the loader never leaves THREAD_LOAD_IN_PROGRESS, as may happen on
## single-threaded web builds.
const LOAD_WATCHDOG_SECONDS: float = 20.0
## Fallback if a scene's warm-up never returns. Without this the curtain would stay up and
## the in-flight guard would stay set, dropping every later request.
const WARM_UP_WATCHDOG_SECONDS: float = 30.0

var loading_screen: LoadingScreen

var current_scene: Node:
	get:
		return get_tree().current_scene

var _is_changing_scene: bool = false
var _is_warming_up: bool = false
## Distinguishes warm-ups so one that timed out cannot end a later one when it finally
## returns.
var _warm_up_token: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	loading_screen = LOADING_SCREEN_PREFAB.instantiate()
	loading_screen.process_mode = Node.PROCESS_MODE_ALWAYS
	# Deferred: root is still setting up children while autoloads run.
	get_tree().root.add_child.call_deferred(loading_screen)


func load_main_menu() -> void:
	await change_scene(MAIN_MENU_SCENE_PATH)


func load_game() -> void:
	await change_scene(GAME_SCENE_PATH)


func is_changing_scene() -> bool:
	return _is_changing_scene


## The only entry point. Holds the in-flight guard so callers cannot forget it: a scene on
## its way out stays connected to autoload signals until it is freed, and may well ask for
## another swap before it goes.
func change_scene(path: String) -> void:
	if _is_changing_scene:
		push_warning("SceneManager: ignoring '%s', a scene change is already in flight." % path)
		return
	_is_changing_scene = true
	await _change_scene(path)


func _change_scene(path: String) -> void:
	scene_change_started.emit(path)

	if not loading_screen.is_node_ready():
		await loading_screen.ready

	var packed_scene: PackedScene = await _load_packed_scene(path)
	if packed_scene == null:
		await _abort_change(path)
		return

	await loading_screen.await_transition()

	_discard_current_scene()
	var incoming: Node = _install_scene(packed_scene)
	await _run_warm_up(incoming)

	loading_screen.animate_hide()
	await loading_screen.await_transition()
	loading_screen.hide_screen()

	_is_changing_scene = false
	scene_change_finished.emit(path)


## Loads off the main thread, raising the curtain concurrently so the wipe is useful work.
## Returns null on failure, leaving the scene tree untouched.
func _load_packed_scene(path: String) -> PackedScene:
	loading_screen.show_screen()
	loading_screen.animate_show()

	# Where threads are unavailable the request runs on the main thread, so the wipe has to
	# finish first or the hitch lands on an uncovered screen. Elsewhere, overlap the two.
	if not _can_load_off_thread():
		await loading_screen.await_transition()

	var request_error: Error = ResourceLoader.load_threaded_request(
		path, "PackedScene", USE_SUB_THREADS
	)
	if request_error != OK:
		push_error(
			(
				"SceneManager: load_threaded_request('%s') failed: %s"
				% [path, error_string(request_error)]
			)
		)
		return null

	var deadline_msec: int = Time.get_ticks_msec() + int(LOAD_WATCHDOG_SECONDS * 1000.0)
	var status: int = ResourceLoader.THREAD_LOAD_IN_PROGRESS

	while true:
		status = ResourceLoader.load_threaded_get_status(path)
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			break
		if Time.get_ticks_msec() > deadline_msec:
			push_warning(
				(
					"SceneManager: '%s' still loading after %.0fs; blocking to finish it."
					% [path, LOAD_WATCHDOG_SECONDS]
				)
			)
			break
		await get_tree().process_frame

	if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		push_error("SceneManager: no load task for '%s'." % path)
		return null
	# Collect the task even on failure: this is what releases the loader's slot for the
	# path. Blocks only if the watchdog fired.
	var resource: Resource = ResourceLoader.load_threaded_get(path)
	if status == ResourceLoader.THREAD_LOAD_FAILED:
		push_error("SceneManager: '%s' failed to load; is the path correct?" % path)
		return null

	var packed_scene: PackedScene = resource as PackedScene
	if packed_scene == null:
		push_error("SceneManager: '%s' did not load as a PackedScene." % path)
		return null
	return packed_scene


func _can_load_off_thread() -> bool:
	return not OS.has_feature("web")


## Detaching halts processing, input, physics and rendering synchronously; queue_free then
## drops the node and its signal connections at end of frame. Awaiting tree_exited here
## would hang: remove_child already emitted it.
func _discard_current_scene() -> void:
	var outgoing: Node = get_tree().current_scene
	if outgoing == null:
		return
	get_tree().root.remove_child(outgoing)
	get_tree().current_scene = null
	outgoing.queue_free()


func _install_scene(packed_scene: PackedScene) -> Node:
	# The outgoing scene may have paused the tree; the incoming one must not inherit that.
	get_tree().paused = false
	var incoming: Node = packed_scene.instantiate()
	# add_child first: set_current_scene rejects a node that is not already a child of root.
	get_tree().root.add_child(incoming)
	get_tree().current_scene = incoming
	return incoming


## Phase two. Run detached and polled rather than awaited directly, so a warm-up that never
## returns cannot strand the player behind the curtain.
func _run_warm_up(scene: Node) -> void:
	var warm_up: SceneWarmUp = _find_warm_up(scene)
	if warm_up == null:
		return

	_warm_up_token += 1
	var token: int = _warm_up_token
	_is_warming_up = true
	# Through a Callable so the coroutine detaches instead of blocking this one.
	_track_warm_up.call(warm_up, token)

	var deadline_msec: int = Time.get_ticks_msec() + int(WARM_UP_WATCHDOG_SECONDS * 1000.0)
	while _is_warming_up:
		if Time.get_ticks_msec() > deadline_msec:
			push_error(
				(
					"SceneManager: warm-up for '%s' exceeded %.0fs; revealing it anyway."
					% [scene.name, WARM_UP_WATCHDOG_SECONDS]
				)
			)
			break
		await get_tree().process_frame
	_is_warming_up = false


func _track_warm_up(warm_up: SceneWarmUp, token: int) -> void:
	await warm_up.run()
	if token == _warm_up_token:
		_is_warming_up = false


## Direct children only: a scene is expected to declare its own warm-up at the top level.
func _find_warm_up(scene: Node) -> SceneWarmUp:
	if scene == null:
		return null
	for child: Node in scene.get_children():
		var warm_up: SceneWarmUp = child as SceneWarmUp
		if warm_up != null:
			return warm_up
	return null


## Lowers the curtain and leaves the outgoing scene alive and playable.
func _abort_change(path: String) -> void:
	if loading_screen.is_shown():
		await loading_screen.await_transition()
		loading_screen.animate_hide()
		await loading_screen.await_transition()
		loading_screen.hide_screen()
	_is_changing_scene = false
	scene_change_failed.emit(path)
