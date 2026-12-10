class_name TrailGenerator
extends Node2D
## Keeps the trail filled below the camera and recycles what scrolls off above it.
## Expected to sit at the origin, since segment y is used as both a local and a world
## position.

## Emitted after every world y has been shifted by [param offset]. Anything holding on to a
## world position across frames has to subtract it too.
signal origin_rebased(offset: float)

@export var segment_scenes: Array[PackedScene] = []
@export var camera: CameraRig
@export var player: Node2D

@export_group("Coverage")
@export var spawn_margin_px: float = 256.0
@export var despawn_margin_px: float = 64.0
## Negative, so a run starts with trail above the skier rather than a void.
@export var start_y: float = -512.0

@export_group("Precision")
## World y past which the scene is shifted back toward the origin. Zero disables it.
## Positions are float32 and a run's y only ever grows, so without this the descent
## eventually starts to judder. Keep it a power of two, which is what makes the shift exact.
@export var rebase_threshold_px: float = 262144.0

## Ordered top to bottom, so the first entry is always the next one to be recycled.
var _active: Array[TrailSegment] = []
var _pool: Array[TrailSegment] = []
var _next_spawn_y: float = 0.0


func _ready() -> void:
	_next_spawn_y = start_y
	if camera == null:
		push_error("%s: the camera export is not wired; the trail cannot be built." % name)
	if player == null:
		push_error("%s: the player export is not wired; the origin cannot be rebased." % name)


## Pooled segments are out of the tree, so nothing else would ever free them.
func _exit_tree() -> void:
	for segment: TrailSegment in _pool:
		segment.free()
	_pool.clear()


func _process(_delta: float) -> void:
	if camera == null:
		return
	_spawn_until(camera.get_view_bottom() + spawn_margin_px)
	_recycle_above(camera.get_view_top() - despawn_margin_px)
	_rebase_if_needed()


## Builds the trail out to [param bottom_y] before a run starts, yielding so the loading
## curtain keeps animating.
func prime(bottom_y: float) -> void:
	while _next_spawn_y < bottom_y:
		# The menu action is live behind the curtain, so this scene can be swapped out
		# mid-loop. Spawning while detached builds segments whose _ready never runs.
		if not is_inside_tree():
			return
		_spawn_one()
		await get_tree().process_frame


## Live segments. This levels off a few seconds into a run. A climbing count means
## recycling has stopped.
func get_active_count() -> int:
	return _active.size()


## Subtracts [param offset] from every world y in one go, which is what keeps the shift
## invisible.
func rebase_origin(offset: float) -> void:
	# Shift everything or nothing. A partial shift would pull the scene apart.
	if player == null or camera == null:
		return
	player.global_position.y -= offset
	camera.global_position.y -= offset
	for segment: TrailSegment in _active:
		segment.position.y -= offset
	_next_spawn_y -= offset
	origin_rebased.emit(offset)


func _rebase_if_needed() -> void:
	if rebase_threshold_px <= 0.0 or camera.global_position.y < rebase_threshold_px:
		return
	rebase_origin(rebase_threshold_px)


func _spawn_until(bottom_y: float) -> void:
	while _next_spawn_y < bottom_y:
		_spawn_one()


func _spawn_one() -> void:
	if segment_scenes.is_empty():
		push_error("%s: segment_scenes is empty, there is nothing to build the trail from." % name)
		_stop_spawning()
		return

	var scene: PackedScene = segment_scenes[Global.rng.randi_range(0, segment_scenes.size() - 1)]
	var segment: TrailSegment = _take_pooled(scene)
	if segment == null:
		segment = _instantiate_segment(scene)
		if segment == null:
			_stop_spawning()
			return

	# add_child first: height_px is derived in _ready().
	add_child(segment)
	segment.position = Vector2(0.0, _next_spawn_y)
	_active.push_back(segment)

	if segment.height_px <= 0.0:
		push_error(
			(
				"%s: '%s' has no height, so the trail cannot advance past it."
				% [name, scene.resource_path]
			)
		)
		_stop_spawning()
		return
	_next_spawn_y += segment.height_px


func _instantiate_segment(scene: PackedScene) -> TrailSegment:
	if scene == null:
		push_error("%s: segment_scenes contains a null entry." % name)
		return null

	var instance: Node = scene.instantiate()
	# instantiate() returns whatever the scene's root is, so the wrong prefab casts to null.
	var segment: TrailSegment = instance as TrailSegment
	if segment == null:
		push_error("%s: '%s' does not have a TrailSegment root." % [name, scene.resource_path])
		instance.free()
		return null

	segment.source_scene = scene
	return segment


## Both spawn loops run until the trail reaches a given y. A fault that leaves
## _next_spawn_y unchanged would hang the game, and the editor with it under F6.
func _stop_spawning() -> void:
	_next_spawn_y = INF


func _recycle_above(top_y: float) -> void:
	while not _active.is_empty():
		var segment: TrailSegment = _active[0]
		if segment.position.y + segment.height_px > top_y:
			break
		_active.pop_front()
		# Detached rather than freed. _ready will not run again when it is added back.
		remove_child(segment)
		_pool.push_back(segment)


func _take_pooled(scene: PackedScene) -> TrailSegment:
	for index: int in _pool.size():
		if _pool[index].source_scene == scene:
			return _pool.pop_at(index)
	return null
