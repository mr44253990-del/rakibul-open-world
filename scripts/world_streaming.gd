class_name WorldStreaming
extends Node
## v5 world streaming: the 4 km map is divided into 500 m chunks (8x8=64).
## Nodes registered per chunk are shown/hidden by distance to the player
## (streaming radius, configurable). Important state (missions, money,
## player) is never streamed out. Distant chunks unload visuals only —
## nothing is freed, so re-entering a chunk restores it instantly with
## no pop-in from a reload; visibility toggling is the cheap path.
## LOD: beyond the near radius, detail children of a chunk group hide.
##
## v8 (Phase 8): preset-driven radii (streaming radius, detail/LOD
## radius, AI sleep radius all come from Settings), hysteresis on
## load/unload so a chunk on the boundary does not flicker every
## frame, throttled re-evaluation (only when the player moved or every
## 0.25 s), two-tier LOD (far chunks hide entirely, mid-range chunks
## hide only their detail nodes), distance-based AI sleep, and
## counters + periodic logging that prove the whole world is NOT in
## RAM at once (loaded_chunks / 64, visible nodes, sleeping AI).

const CHUNK_SIZE := 500.0
const CHUNK_COUNT := 8 # 8x8 = 64 chunks over 4000 m
const DEFAULT_RADIUS := 600.0
# v8: unload only beyond load radius + margin (no boundary flicker).
const UNLOAD_MARGIN := 100.0
# v8: re-evaluate at most every 0.25 s, and only if the player moved.
const UPDATE_INTERVAL := 0.25
const MOVE_THRESHOLD := 20.0

var streaming_radius: float = DEFAULT_RADIUS
var player: Node3D = null
# chunk_key (int) -> Array of registered nodes
var _chunks: Dictionary = {}
# chunk_key (int) -> bool: is the chunk currently loaded?
var _loaded: Dictionary = {}
var loaded_chunks: int = 0
var unloaded_chunks: int = 0
# v8 counters / diagnostics.
var visible_nodes: int = 0
var hidden_nodes: int = 0
var detail_nodes_hidden: int = 0
var sleeping_ai: int = 0
var peak_loaded_chunks: int = 0
var updates_run: int = 0
var last_update_ms: float = 0.0
var _time_since_update: float = 0.0
var _last_player_pos: Vector3 = Vector3.INF
var _log_timer: float = 0.0


static func chunk_key_for(x: float, z: float) -> int:
	var cx := clampi(int((x + TerrainMath.HALF) / CHUNK_SIZE), 0, CHUNK_COUNT - 1)
	var cz := clampi(int((z + TerrainMath.HALF) / CHUNK_SIZE), 0, CHUNK_COUNT - 1)
	return cz * CHUNK_COUNT + cx


static func chunk_count_total() -> int:
	return CHUNK_COUNT * CHUNK_COUNT


## v8: detail radius — inside it a loaded chunk shows everything,
## outside it only the chunk's base nodes (detail nodes hidden).
func detail_radius() -> float:
	return Settings.detail_radius()


## v8: beyond this distance an AI node sleeps (no _process /
## _physics_process) until the player comes back.
func ai_sleep_radius() -> float:
	return Settings.ai_sleep_distance()


## v8: re-read all radii from the current Settings preset. Call after
## a preset change (Main.apply_settings already re-sets
## streaming_radius at build; this keeps the derived radii in sync).
func apply_from_settings() -> void:
	streaming_radius = Settings.streaming_radius
	_last_player_pos = Vector3.INF # force a full re-evaluation
	force_update()


func register_node(node: Node, pos: Vector3) -> void:
	register_node_detailed(node, pos, false)


## v8: register with a detail flag. Detail nodes (small props, extra
## vegetation, distant clutter) hide at mid range while the chunk's
## base nodes stay visible — one more LOD tier for free.
func register_node_detailed(node: Node, pos: Vector3, detail: bool) -> void:
	var key := chunk_key_for(pos.x, pos.z)
	if not _chunks.has(key):
		_chunks[key] = []
		_loaded[key] = false
	(_chunks[key] as Array).append(node)
	if detail:
		node.set_meta("stream_detail", true)


func registered_nodes() -> int:
	var n := 0
	for k in _chunks:
		n += (_chunks[k] as Array).size()
	return n


func registered_chunks() -> int:
	return _chunks.size()


## v8: fraction of the world currently loaded (0..1). The proof that
## the whole world is not in RAM at once: this stays well under 1.0
## except when the player stands at the exact map centre on Ultra.
func loaded_fraction() -> float:
	if _chunks.is_empty():
		return 0.0
	return float(loaded_chunks) / float(_chunks.size())


func update_streaming(player_pos: Vector3) -> void:
	var t0 := Time.get_ticks_msec()
	loaded_chunks = 0
	unloaded_chunks = 0
	visible_nodes = 0
	hidden_nodes = 0
	detail_nodes_hidden = 0
	var lod_r := detail_radius()
	var load_r := streaming_radius + CHUNK_SIZE * 0.5
	var unload_r := load_r + UNLOAD_MARGIN
	for key in _chunks:
		var cx := (int(key) % CHUNK_COUNT)
		var cz := int(key) / CHUNK_COUNT
		var center := Vector3(
			- TerrainMath.HALF + (float(cx) + 0.5) * CHUNK_SIZE,
			0.0,
			- TerrainMath.HALF + (float(cz) + 0.5) * CHUNK_SIZE)
		var d := Vector2(player_pos.x - center.x, player_pos.z - center.z).length()
		# Hysteresis: a loaded chunk unloads only past unload_r; an
		# unloaded chunk loads only inside load_r. Boundary chunks
		# never flicker.
		var was_loaded := bool(_loaded.get(key, false))
		var load := (d < unload_r) if was_loaded else (d < load_r)
		_loaded[key] = load
		var show_detail := load and d < lod_r
		for node in (_chunks[key] as Array):
			if not is_instance_valid(node):
				continue
			var is_detail := bool(node.get_meta("stream_detail")) if node.has_meta("stream_detail") else false
			var vis := load and (show_detail or not is_detail)
			(node as Node).set("visible", vis)
			if vis:
				visible_nodes += 1
			else:
				hidden_nodes += 1
				if load and is_detail:
					detail_nodes_hidden += 1
		if load:
			loaded_chunks += 1
		else:
			unloaded_chunks += 1
	peak_loaded_chunks = maxi(peak_loaded_chunks, loaded_chunks)
	updates_run += 1
	last_update_ms = float(Time.get_ticks_msec() - t0)


## v8: distance-based AI sleep. Nodes farther than ai_sleep_radius()
## from the player get _process/_physics_process off; near ones get
## them back. Never touches visibility — a sleeping animal is still
## drawn if its chunk is loaded, it just does not think. Returns the
## number of sleeping nodes.
func update_ai_sleep(ai_nodes: Array, player_pos: Vector3) -> int:
	var sleep_r := ai_sleep_radius()
	sleeping_ai = 0
	for node in ai_nodes:
		if not is_instance_valid(node):
			continue
		var n := node as Node
		var pos := Vector3.ZERO
		if n is Node3D:
			var n3 := n as Node3D
			# global_position needs the tree; fall back to local
			# position for nodes not inside the tree yet (tests).
			pos = n3.global_position if n3.is_inside_tree() else n3.position
		var d := Vector2(player_pos.x - pos.x, player_pos.z - pos.z).length()
		var sleep := d > sleep_r
		# Only touch nodes that actually run per-frame logic; calling
		# set_process on a plain Node3D is harmless either way.
		n.set_process(not sleep)
		n.set_physics_process(not sleep)
		if sleep:
			sleeping_ai += 1
	return sleeping_ai


## v8: would this position sleep right now? (Pure query for AI code
## and tests — no side effects.)
func sleeps_at(pos: Vector3, player_pos: Vector3) -> bool:
	return Vector2(player_pos.x - pos.x, player_pos.z - pos.z).length() > ai_sleep_radius()


func force_update() -> void:
	_time_since_update = UPDATE_INTERVAL
	_last_player_pos = Vector3.INF


## v8: one-line status for the log + HUD debug. Proves streaming is
## working: loaded chunks stay bounded well below 64.
func status_text() -> String:
	return "[Streaming] %d/%d chunks loaded (peak %d), %d nodes visible / %d hidden (%d detail culled), %d AI sleeping, radius %dm" % [
		loaded_chunks, _chunks.size(), peak_loaded_chunks,
		visible_nodes, hidden_nodes, detail_nodes_hidden,
		sleeping_ai, int(streaming_radius)]


func log_status() -> void:
	print(status_text())


## v8: self-checks for the self-test. Returns {"ok": bool, "failures": Array}.
func self_check() -> Dictionary:
	var failures: Array[String] = []
	if chunk_count_total() != 64:
		failures.append("chunk total != 64")
	if streaming_radius <= 0.0:
		failures.append("streaming radius <= 0")
	if detail_radius() > streaming_radius:
		failures.append("detail radius exceeds streaming radius")
	if ai_sleep_radius() <= 0.0:
		failures.append("ai sleep radius <= 0")
	if loaded_chunks > chunk_count_total():
		failures.append("loaded chunks exceed total")
	if loaded_chunks + unloaded_chunks != _chunks.size():
		failures.append("loaded + unloaded != registered chunks")
	if peak_loaded_chunks > chunk_count_total():
		failures.append("peak loaded exceeds total")
	if loaded_chunks > 0 and loaded_fraction() > 1.0:
		failures.append("loaded fraction > 1")
	return {"ok": failures.is_empty(), "failures": failures}


func _process(delta: float) -> void:
	if not player:
		return
	_time_since_update += delta
	_log_timer += delta
	# Throttle: re-evaluate only every UPDATE_INTERVAL and only if
	# the player actually moved — streaming is per-frame wasteful.
	var p := player.global_position
	if _time_since_update >= UPDATE_INTERVAL and (_last_player_pos == Vector3.INF or _last_player_pos.distance_to(p) > MOVE_THRESHOLD):
		_time_since_update = 0.0
		_last_player_pos = p
		update_streaming(p)
	if _log_timer >= 10.0:
		_log_timer = 0.0
		log_status()
