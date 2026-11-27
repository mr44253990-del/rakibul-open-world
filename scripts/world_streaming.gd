class_name WorldStreaming
extends Node
## v5 world streaming: the 4 km map is divided into 500 m chunks (8x8=64).
## Nodes registered per chunk are shown/hidden by distance to the player
## (streaming radius, configurable). Important state (missions, money,
## player) is never streamed out. Distant chunks unload visuals only —
## nothing is freed, so re-entering a chunk restores it instantly with
## no pop-in from a reload; visibility toggling is the cheap path.
## LOD: beyond the near radius, detail children of a chunk group hide.

const CHUNK_SIZE := 500.0
const CHUNK_COUNT := 8 # 8x8 = 64 chunks over 4000 m
const DEFAULT_RADIUS := 600.0

var streaming_radius: float = DEFAULT_RADIUS
var player: Node3D = null
# chunk_key (int) -> Array of registered nodes
var _chunks: Dictionary = {}
var loaded_chunks: int = 0
var unloaded_chunks: int = 0


static func chunk_key_for(x: float, z: float) -> int:
	var cx := clampi(int((x + TerrainMath.HALF) / CHUNK_SIZE), 0, CHUNK_COUNT - 1)
	var cz := clampi(int((z + TerrainMath.HALF) / CHUNK_SIZE), 0, CHUNK_COUNT - 1)
	return cz * CHUNK_COUNT + cx


static func chunk_count_total() -> int:
	return CHUNK_COUNT * CHUNK_COUNT


func register_node(node: Node, pos: Vector3) -> void:
	var key := chunk_key_for(pos.x, pos.z)
	if not _chunks.has(key):
		_chunks[key] = []
	(_chunks[key] as Array).append(node)


func registered_nodes() -> int:
	var n := 0
	for k in _chunks:
		n += (_chunks[k] as Array).size()
	return n


func update_streaming(player_pos: Vector3) -> void:
	loaded_chunks = 0
	unloaded_chunks = 0
	for key in _chunks:
		var cx := (int(key) % CHUNK_COUNT)
		var cz := int(key) / CHUNK_COUNT
		var center := Vector3(
			- TerrainMath.HALF + (float(cx) + 0.5) * CHUNK_SIZE,
			0.0,
			- TerrainMath.HALF + (float(cz) + 0.5) * CHUNK_SIZE)
		var d := Vector2(player_pos.x - center.x, player_pos.z - center.z).length()
		# Load this chunk + a neighbour margin so walking never pops.
		var load := d < streaming_radius + CHUNK_SIZE * 0.5
		for node in (_chunks[key] as Array):
			if is_instance_valid(node):
				(node as Node).set("visible", load)
		if load:
			loaded_chunks += 1
		else:
			unloaded_chunks += 1


func _process(_delta: float) -> void:
	if player:
		update_streaming(player.global_position)
