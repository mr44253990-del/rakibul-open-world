class_name ObjectPool
extends Node
## v6: tiny generic object pool — reused nodes instead of creating /
## freeing nodes every event (smoke puffs, decals, cones). A pooled node
## is hidden and parked under this node when free.

var _pools: Dictionary = {}

func obtain(kind: String, factory: Callable) -> Node3D:
	var free_list: Array = _pools.get(kind, [])
	if not free_list.is_empty():
		var n: Node3D = free_list.pop_back()
		n.visible = true
		return n
	var made: Node3D = factory.call()
	made.set_meta("pool_kind", kind)
	add_child(made)
	return made

func release(node: Node3D) -> void:
	if not is_instance_valid(node):
		return
	var kind := String(node.get_meta("pool_kind")) if node.has_meta("pool_kind") else "misc"
	node.visible = false
	node.set_process(false)
	if node.get_parent() != self:
		node.get_parent().remove_child(node)
		add_child(node)
	var free_list: Array = _pools.get(kind, [])
	free_list.append(node)
	_pools[kind] = free_list

func pooled_count(kind: String) -> int:
	return (_pools.get(kind, []) as Array).size()

func total_pooled() -> int:
	var n := 0
	for k in _pools:
		n += (_pools[k] as Array).size()
	return n
