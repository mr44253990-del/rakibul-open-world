class_name GlbUtil
extends RefCounted
## Helpers for real GLB models: measure their size (AABB), scale them to a
## target height/length (sources use wildly different units), and merge a
## whole GLB scene into one ArrayMesh for MultiMesh use.


## Correct AABB measurement using a collected list (AABB is a value type).
static func measure_aabb_collect(root: Node) -> AABB:
	var pts: Array[Vector3] = []
	_collect_points(root, Transform3D.IDENTITY, pts)
	if pts.is_empty():
		return AABB(Vector3.ZERO, Vector3.ONE)
	var mn := pts[0]
	var mx := pts[0]
	for p in pts:
		mn = Vector3(minf(mn.x, p.x), minf(mn.y, p.y), minf(mn.z, p.z))
		mx = Vector3(maxf(mx.x, p.x), maxf(mx.y, p.y), maxf(mx.z, p.z))
	return AABB(mn, mx - mn)


static func _collect_points(node: Node, parent_xf: Transform3D, pts: Array[Vector3]) -> void:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			var mb := mi.mesh.get_aabb()
			for cx in [mb.position.x, mb.end.x]:
				for cy in [mb.position.y, mb.end.y]:
					for cz in [mb.position.z, mb.end.z]:
						pts.append(xf * Vector3(cx, cy, cz))
	for child in node.get_children():
		_collect_points(child, xf, pts)


## Scale `root` (a Node3D) uniformly so its AABB height becomes target_h,
## and lift it so its AABB bottom sits at y=0. Returns the applied scale.
static func normalize_to_height(root: Node3D, target_h: float) -> float:
	var box := measure_aabb_collect(root)
	if box.size.y <= 0.001:
		return 1.0
	var s := target_h / box.size.y
	root.scale *= s
	# Re-measure after scaling and shift so the bottom is at local y=0.
	var box2 := measure_aabb_collect(root)
	root.position.y -= box2.position.y
	return s


## Scale `root` so its longest horizontal extent becomes target_len.
static func normalize_to_length(root: Node3D, target_len: float) -> float:
	var box := measure_aabb_collect(root)
	var longest := maxf(box.size.x, box.size.z)
	if longest <= 0.001:
		return 1.0
	var s := target_len / longest
	root.scale *= s
	var box2 := measure_aabb_collect(root)
	root.position.y -= box2.position.y
	return s


## Merge every mesh surface under `root` into one ArrayMesh, baking each
## MeshInstance3D's local transform into the vertices. Materials are kept
## per surface. Returns null if nothing was found.
static func merge_scene_meshes(root: Node) -> ArrayMesh:
	var merged := ArrayMesh.new()
	_merge_recursive(root, Transform3D.IDENTITY, merged)
	return merged if merged.get_surface_count() > 0 else null


static func _merge_recursive(node: Node, parent_xf: Transform3D, merged: ArrayMesh) -> void:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mesh := mi.mesh
		if mesh:
			for si in range(mesh.get_surface_count()):
				var arrays := mesh.surface_get_arrays(si)
				if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
					continue
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var out_verts := PackedVector3Array()
				out_verts.resize(verts.size())
				var basis := xf.basis
				for i in range(verts.size()):
					out_verts[i] = xf * verts[i]
				arrays[Mesh.ARRAY_VERTEX] = out_verts
				if normals != null and normals.size() == verts.size():
					var out_n := PackedVector3Array()
					out_n.resize(normals.size())
					for i in range(normals.size()):
						out_n[i] = (basis * normals[i]).normalized()
					arrays[Mesh.ARRAY_NORMAL] = out_n
				merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				var mat := mesh.surface_get_material(si)
				if mat == null:
					mat = mi.get_active_material(si)
				if mat:
					merged.surface_set_material(merged.get_surface_count() - 1, mat)
	for child in node.get_children():
		_merge_recursive(child, xf, merged)


## Load a GLB PackedScene and instantiate it; null + warning if missing.
static func load_glb(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("GLB missing: " + path)
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		push_warning("GLB failed to load as PackedScene: " + path)
		return null
	var inst := ps.instantiate()
	if inst is Node3D:
		return inst as Node3D
	push_warning("GLB root is not Node3D: " + path)
	inst.queue_free()
	return null


## Find the first AnimationPlayer under `root` (GLB rigs have one).
static func find_anim_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var found := find_anim_player(child)
		if found:
			return found
	return null


## Pick the best animation name from a player: prefer a name containing
## any of `keywords` (case-insensitive), else "".
static func pick_animation(player: AnimationPlayer, keywords: Array[String]) -> String:
	if player == null:
		return ""
	var names := player.get_animation_list()
	for kw in keywords:
		for n in names:
			if kw.to_lower() in n.to_lower():
				return n
	return ""
