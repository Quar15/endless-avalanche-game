class_name TerrainWarmUp
extends SceneWarmUp
## Placeholder pre-roll: pre-generates the height samples the downhill generator consumes,
## so the first seconds of a run do not stutter on terrain creation.

const CHUNK_COUNT: int = 64
## Raise to lengthen the warm-up phase and make the curtain hold easier to eyeball.
const SAMPLES_PER_CHUNK: int = 8192
const SAMPLE_SPACING: float = 8.0
const SLOPE_AMPLITUDE: float = 320.0
const FRAME_BUDGET_USEC: int = 4000

var heights: PackedFloat32Array = PackedFloat32Array()

var _noise: FastNoiseLite = FastNoiseLite.new()


func run() -> void:
	_noise.seed = Global.rng.randi()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.004
	_noise.fractal_octaves = 4

	heights = PackedFloat32Array()
	heights.resize(CHUNK_COUNT * SAMPLES_PER_CHUNK)

	var slice_deadline_usec: int = Time.get_ticks_usec() + FRAME_BUDGET_USEC
	for chunk: int in CHUNK_COUNT:
		_build_chunk(chunk)
		if Time.get_ticks_usec() >= slice_deadline_usec:
			await get_tree().process_frame
			slice_deadline_usec = Time.get_ticks_usec() + FRAME_BUDGET_USEC


func _build_chunk(chunk: int) -> void:
	var base_index: int = chunk * SAMPLES_PER_CHUNK
	for i: int in SAMPLES_PER_CHUNK:
		var x: float = float(base_index + i) * SAMPLE_SPACING
		heights[base_index + i] = _noise.get_noise_1d(x) * SLOPE_AMPLITUDE
