class_name TrailSegment
extends Node2D
## One piece of trail. Every segment starts and ends on the same canonical profile: a 5-tile
## piste between the two half-tile walls at SEAM_LEFT_WALL_COLUMN and SEAM_RIGHT_WALL_COLUMN.
## Interior rows may pinch in, but have to return to it, which is what lets any segment join
## any other.

const SEAM_LEFT_WALL_COLUMN: int = -3
const SEAM_RIGHT_WALL_COLUMN: int = 3
const SEAM_LEFT_WALL_ATLAS: Vector2i = Vector2i(4, 0)
const SEAM_RIGHT_WALL_ATLAS: Vector2i = Vector2i(1, 0)
const TERRAIN_ATLAS_SOURCE_ID: int = 0

@export var ground: TileMapLayer

## Derived from the painted cells, so repainting a segment cannot put it out of step.
var height_px: float = 0.0
## Which prefab this came from, so the pool hands back the same kind of segment.
var source_scene: PackedScene


func _ready() -> void:
	if ground == null:
		push_error("%s: the ground export is not wired, so the segment has no size." % name)
		return

	var used_rect: Rect2i = ground.get_used_rect()
	height_px = float(used_rect.end.y * ground.tile_set.tile_size.y)
	if OS.is_debug_build():
		_validate_seams(used_rect)


func _validate_seams(used_rect: Rect2i) -> void:
	if used_rect.position.y != 0:
		push_error(
			(
				"%s: painted cells must start at tile row 0, found row %d."
				% [name, used_rect.position.y]
			)
		)
		return

	var last_row: int = used_rect.end.y - 1
	for row: int in [0, last_row]:
		_expect_cell(Vector2i(SEAM_LEFT_WALL_COLUMN, row), SEAM_LEFT_WALL_ATLAS)
		_expect_cell(Vector2i(SEAM_RIGHT_WALL_COLUMN, row), SEAM_RIGHT_WALL_ATLAS)


func _expect_cell(cell: Vector2i, expected_atlas: Vector2i) -> void:
	var source_id: int = ground.get_cell_source_id(cell)
	var atlas_coords: Vector2i = ground.get_cell_atlas_coords(cell)
	if source_id != TERRAIN_ATLAS_SOURCE_ID or atlas_coords != expected_atlas:
		push_error(
			(
				"%s: seam broken at cell %s. Expected source %d %s, found source %d %s."
				% [
					name,
					cell,
					TERRAIN_ATLAS_SOURCE_ID,
					expected_atlas,
					source_id,
					atlas_coords
				]
			)
		)
