class_name ObjectPool
extends Node
## v6: tiny generic object pool — reused nodes instead of creating /
## freeing nodes every event (smoke puffs, decals, cones). A pooled node
## is hidden and parked under this node when free.
##
## v8 (Phase 8): pooling extended + repaired.
## - BUG FIX: release() set_process(false) but obtain() never turned
##   processing back on, so a reused node stayed frozen. obtain() now
##   restores _process/_physics_process and unfreezes RigidBody3D.
## - Factories can be registered once per kind (register_factory) so
##   callers do not pass a Callable on every obtain; prewarm() fills a
##   kind up front (grass tufts, leaves, trash, smoke) instead of
##   allocating mid-frame.
## - Per-kind cap (max_per_kind): the free list never grows without
##   bound; surplus releases are freed instead of hoarded.
## - Active tracking: active_count()/total_active() + release_all()
##   prove reuse is happening instead of create/free churn.
## - obtain() skips freed nodes left in a free list.

const DEFAULT_MAX_PER_KIND := 64

var max_per_kind: int = DEFAULT_MAX_PER_KIND
var _pools: Dictionary = {} # kind -> Array[Node3D] free (hidden, parked)
var _active: Dictionary = {} # kind -> Array[Node3D] checked out
var _factories: Dictionary = {} # kind -> Callable


func register_factory(kind: String, factory: Callable) -> void:
	_factories[kind] = factory


func has_factory(kind: String) -> bool:
	return _factories.has(kind)


## Fill a kind up front so the first burst costs no allocation.
func prewarm(kind: String, factory: Callable = Callable(), count: int = 8) -> int:
	var f := factory if factory.is_valid() else Callable(_factories.get(kind, Callable()))
	if not f.is_valid():
		push_warning("ObjectPool.prewarm: no factory for kind " + kind)
		return 0
	var made := 0
	while pooled_count(kind) < count and made < count:
		var n := _make(kind, f)
		_release_to_pool(n, kind)
		made += 1
	return made


func obtain(kind: String, factory: Callable = Callable()) -> Node3D:
	var f := factory if factory.is_valid() else Callable(_factories.get(kind, Callable()))
	var free_list: Array = _pools.get(kind, [])
	# Skip nodes that were freed elsewhere while parked.
	while not free_list.is_empty():
		var n: Node3D = free_list.pop_back()
		if is_instance_valid(n):
			_activate(n, kind)
			return n
	if not f.is_valid():
		push_warning("ObjectPool.obtain: no factory for kind " + kind)
		return null
	var made: Node3D = _make(kind, f)
	_activate(made, kind)
	return made


## Obtain + place in one call (grass/leaf/trash bursts).
func obtain_at(kind: String, parent: Node, pos: Vector3, factory: Callable = Callable()) -> Node3D:
	var n := obtain(kind, factory)
	if n == null:
		return null
	if n.get_parent() != parent:
		if n.get_parent():
			n.get_parent().remove_child(n)
		parent.add_child(n)
	n.position = pos
	return n


func _make(kind: String, factory: Callable) -> Node3D:
	var made: Node3D = factory.call()
	made.set_meta("pool_kind", kind)
	add_child(made)
	return made


func _activate(n: Node3D, kind: String) -> void:
	n.visible = true
	# v8 fix: release() turns these off; obtain() must turn them back
	# on or the reused node is frozen forever.
	n.set_process(true)
	n.set_physics_process(true)
	if n is RigidBody3D:
		(n as RigidBody3D).freeze = false
	if not n.has_meta("pool_kind"):
		n.set_meta("pool_kind", kind)
	var active_list: Array = _active.get(kind, [])
	if not active_list.has(n):
		active_list.append(n)
	_active[kind] = active_list


func release(node: Node3D) -> void:
	if not is_instance_valid(node):
		return
	var kind := String(node.get_meta("pool_kind")) if node.has_meta("pool_kind") else "misc"
	_release_to_pool(node, kind)


func _release_to_pool(node: Node3D, kind: String) -> void:
	node.visible = false
	node.set_process(false)
	node.set_physics_process(false)
	if node is RigidBody3D:
		(node as RigidBody3D).freeze = true
		(node as RigidBody3D).linear_velocity = Vector3.ZERO
		(node as RigidBody3D).angular_velocity = Vector3.ZERO
	var parent := node.get_parent()
	if parent != null and parent != self:
		parent.remove_child(node)
		add_child(node)
	elif parent == null:
		add_child(node)
	var active_list: Array = _active.get(kind, [])
	active_list.erase(node)
	_active[kind] = active_list
	var free_list: Array = _pools.get(kind, [])
	if free_list.size() >= max_per_kind:
		node.queue_free() # cap: hoarding is worse than freeing one
		return
	free_list.append(node)
	_pools[kind] = free_list


## Return every checked-out node to its pool (level reset / test end).
func release_all() -> int:
	var n := 0
	for kind in _active:
		for node in (_active[kind] as Array).duplicate():
			if is_instance_valid(node):
				_release_to_pool(node, String(kind))
				n += 1
	return n


## Free parked nodes above `keep` for a kind (memory trim).
func trim(kind: String, keep: int = 0) -> int:
	var free_list: Array = _pools.get(kind, [])
	var freed := 0
	while free_list.size() > keep:
		var n: Node3D = free_list.pop_back()
		if is_instance_valid(n):
			n.queue_free()
			freed += 1
	_pools[kind] = free_list
	return freed


func clear() -> void:
	for kind in _pools:
		trim(String(kind), 0)
	_pools.clear()


func pooled_count(kind: String) -> int:
	return (_pools.get(kind, []) as Array).size()


func active_count(kind: String) -> int:
	return (_active.get(kind, []) as Array).size()


func total_pooled() -> int:
	var n := 0
	for k in _pools:
		n += (_pools[k] as Array).size()
	return n


func total_active() -> int:
	var n := 0
	for k in _active:
		n += (_active[k] as Array).size()
	return n


func kinds() -> Array:
	return _pools.keys()


## v8: reuse report — pooled + active per kind (log / self-test).
func stats() -> Dictionary:
	var per_kind := {}
	for k in _pools:
		per_kind[String(k)] = {"pooled": pooled_count(String(k)), "active": active_count(String(k))}
	for k in _active:
		if not per_kind.has(String(k)):
			per_kind[String(k)] = {"pooled": 0, "active": active_count(String(k))}
	return {"kinds": per_kind, "total_pooled": total_pooled(), "total_active": total_active()}


## v8: round-trip check — obtain twice (second must reuse the first
## after release), process flags restored, counts consistent.
func self_check() -> Dictionary:
	var failures: Array[String] = []
	var kind := "__v8_check__"
	register_factory(kind, func() -> Node3D: return Node3D.new())
	prewarm(kind, Callable(), 1)
	if pooled_count(kind) != 1:
		failures.append("prewarm did not park 1 node")
	var a := obtain(kind)
	if a == null:
		failures.append("obtain returned null")
	else:
		if not a.visible:
			failures.append("obtained node not visible")
		if not a.is_processing():
			failures.append("obtained node _process not restored (v8 fix)")
		if active_count(kind) != 1:
			failures.append("active count != 1 after obtain")
		var b := obtain(kind)
		if b == null or b == a:
			failures.append("second obtain did not create a new node while first is active")
		release(a)
		if pooled_count(kind) != 1:
			failures.append("release did not return node to pool")
		if active_count(kind) != 1:
			failures.append("active count wrong after one release")
		if b:
			release(b)
	trim(kind, 0)
	if pooled_count(kind) != 0:
		failures.append("trim did not clear pool")
	return {"ok": failures.is_empty(), "failures": failures}
