class_name RoadGraph
extends Node
## v8 Stream C — road graph built from TerrainMath.road_segments().
## Nodes = intersections + subdivided waypoints (~every 75 m) along every
## road segment; directed edges = one lane direction each (both directions
## exist, so traffic is two-way). Cars, police and pedestrians route
## ONLY on this graph — never across grass / jungle / mountains.
## Built standalone (no main.gd hook needed): TrafficAIv2 / SmartAI /
## PoliceAI each create their own RoadGraph in build().
## Deterministic: node/edge counts are fixed for the shipped map.

const SUBDIVIDE_M := 75.0
const MERGE_M := 12.0
const LANE_OFFSET_M := 1.8

var nodes: Array[Vector3] = []
var edges: Array[Dictionary] = [] # {from,to,length,width,speed,road_type,blocked}
var adjacency: Array = [] # per node: Array[int] of edge ids
var intersections: Array[int] = []
var node_count_built: int = 0
var edge_count_built: int = 0
var component_count_built: int = 0
var _built: bool = false
var _component_of: Array[int] = [] # per node: component id
var _component_nodes: Dictionary = {} # comp id -> Array[int] of node ids

func build() -> void:
	if _built:
		return
	_built = true
	var segs := TerrainMath.road_segments()
	# v8 fix: T-junctions and crossings must share ONE node, otherwise
	# the graph splits into disconnected islands (a spur ending ON the
	# ring road, or two highways crossing mid-segment, would never
	# connect). So each segment is split at: its own endpoints, any
	# other segment's endpoint lying on it (< 2 m), and any proper
	# segment-segment crossing. The chain is then subdivided (~75 m).
	for i in range(segs.size()):
		var a: Vector2 = segs[i][0]
		var b: Vector2 = segs[i][1]
		var width: float = float(segs[i][2])
		var length := a.distance_to(b)
		if length < 1.0:
			continue
		var pts: Array[Vector2] = [a, b]
		for j in range(segs.size()):
			if i == j:
				continue
			var c: Vector2 = segs[j][0]
			var d: Vector2 = segs[j][1]
			for ep in [c, d]:
				if _seg_dist(ep, a, b) < 2.0 and not _has_point(pts, ep, 2.0):
					pts.append(ep)
			var cross := _line_intersection(a, b, c, d)
			if cross != Vector2.INF and not _has_point(pts, cross, 2.0):
				pts.append(cross)
		# Sort points along the segment and build the node chain,
		# subdividing long legs so no edge is longer than ~75 m.
		pts.sort_custom(func(p: Vector2, q: Vector2) -> bool: return (p - a).dot(b - a) < (q - a).dot(b - a))
		var chain: Array[int] = []
		for k in range(pts.size() - 1):
			var p0: Vector2 = pts[k]
			var p1: Vector2 = pts[k + 1]
			var leg := p0.distance_to(p1)
			if leg < 1.0:
				continue
			var steps := maxi(1, int(ceil(leg / SUBDIVIDE_M)))
			for s in range(steps):
				var t := float(s) / float(steps)
				chain.append(_node_for(p0.lerp(p1, t)))
		chain.append(_node_for(pts[pts.size() - 1]))
		var rtype := _road_type_for(a, b, width, length)
		var speed := _speed_for(rtype, width, length)
		for k in range(chain.size() - 1):
			_add_edge(chain[k], chain[k + 1], width, speed, rtype)
			_add_edge(chain[k + 1], chain[k], width, speed, rtype)
	# Intersections = nodes with >= 3 distinct neighbours (or a merged
	# endpoint shared by >= 2 original segments — same thing here).
	for i in range(nodes.size()):
		var neighbours := {}
		for eid in adjacency[i]:
			neighbours[edges[eid]["to"]] = true
		if neighbours.size() >= 3:
			intersections.append(i)
	node_count_built = nodes.size()
	edge_count_built = edges.size()
	# Connected components: the shipped map has genuine islands (the
	# city grid does NOT connect to the highway/mela network in
	# TerrainMath.road_segments() — no segment joins them — and South
	# Town hangs off the ring road). Routes only ever stay inside one
	# component; random destinations are sampled from the caller's own
	# component, never across a gap that would mean driving over grass.
	_compute_components()
	component_count_built = _component_nodes.size()
	print("[RoadGraph] %d nodes, %d directed edges, %d intersections, %d components" % [node_count_built, edge_count_built, intersections.size(), component_count_built])

func component_count() -> int:
	return _component_nodes.size()

func component_of_node(node_id: int) -> int:
	if node_id < 0 or node_id >= _component_of.size():
		return -1
	return _component_of[node_id]

func component_of(pos: Vector3) -> int:
	return component_of_node(nearest_node(pos))

func _compute_components() -> void:
	_component_of.resize(nodes.size())
	for i in range(nodes.size()):
		_component_of[i] = -1
	_component_nodes.clear()
	var comp := 0
	for start in range(nodes.size()):
		if _component_of[start] >= 0:
			continue
		var members: Array[int] = []
		var stack: Array[int] = [start]
		_component_of[start] = comp
		while not stack.is_empty():
			var cur: int = stack.pop_back()
			members.append(cur)
			for eid in adjacency[cur]:
				var nb: int = int(edges[eid]["to"])
				if _component_of[nb] < 0:
					_component_of[nb] = comp
					stack.append(nb)
		_component_nodes[comp] = members
		comp += 1

func node_count() -> int:
	return nodes.size()

func edge_count() -> int:
	return edges.size()

func intersection_count() -> int:
	return intersections.size()

func _node_for(p: Vector2) -> int:
	for i in range(nodes.size()):
		if Vector2(nodes[i].x, nodes[i].z).distance_to(p) < MERGE_M:
			return i
	var v := Vector3(p.x, TerrainMath.height_at(p.x, p.y), p.y)
	nodes.append(v)
	adjacency.append([])
	return nodes.size() - 1

func _add_edge(from_id: int, to_id: int, width: float, speed: float, rtype: String) -> void:
	if from_id == to_id:
		return
	var a: Vector3 = nodes[from_id]
	var b: Vector3 = nodes[to_id]
	edges.append({"from": from_id, "to": to_id, "length": a.distance_to(b),
		"width": width, "speed": speed, "road_type": rtype, "blocked": false})
	adjacency[from_id].append(edges.size() - 1)

func _road_type_for(a: Vector2, b: Vector2, width: float, length: float) -> String:
	var mid := (a + b) * 0.5
	if TerrainMath.is_in_desert(mid.x, mid.y) or TerrainMath.is_in_snow(mid.x, mid.y):
		return "dirt"
	if TerrainMath.is_in_village(mid.x, mid.y):
		return "village dirt"
	if length > 1500.0:
		return "highway"
	if width >= 14.0:
		return "city avenue"
	if TerrainMath.is_in_city(mid.x, mid.y):
		return "city street"
	return "residential"

func _speed_for(rtype: String, width: float, length: float) -> float:
	match rtype:
		"highway":
			return 22.0 # ~80 km/h
		"city avenue":
			return 13.9 # 50 km/h
		"city street":
			return 11.0 # 40 km/h
		"dirt", "village dirt":
			return 8.0 # 30 km/h, unpaved
		_:
			return 11.0

## ---- queries -------------------------------------------------------

func nearest_node(pos: Vector3) -> int:
	var best := -1
	var best_d := 1e18
	for i in range(nodes.size()):
		var d := Vector2(nodes[i].x - pos.x, nodes[i].z - pos.z).length_squared()
		if d < best_d:
			best_d = d
			best = i
	return best

func nearest_edge(pos: Vector3) -> int:
	var best := -1
	var best_d := 1e18
	var p := Vector2(pos.x, pos.z)
	for i in range(edges.size()):
		var a: Vector3 = nodes[int(edges[i]["from"])]
		var b: Vector3 = nodes[int(edges[i]["to"])]
		var d := _seg_dist(p, Vector2(a.x, a.z), Vector2(b.x, b.z))
		if d < best_d:
			best_d = d
			best = i
	return best

func nearest_road_point(pos: Vector3) -> Dictionary:
	var best := {"point": Vector3.ZERO, "distance": 1e18, "edge": -1, "node": -1}
	var p := Vector2(pos.x, pos.z)
	for i in range(edges.size()):
		var a: Vector3 = nodes[int(edges[i]["from"])]
		var b: Vector3 = nodes[int(edges[i]["to"])]
		var av := Vector2(a.x, a.z)
		var bv := Vector2(b.x, b.z)
		var ab := bv - av
		var t := clampf((p - av).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var closest := av + ab * t
		var d := p.distance_to(closest)
		if d < float(best["distance"]):
			best = {"point": Vector3(closest.x, TerrainMath.height_at(closest.x, closest.y), closest.y),
				"distance": d, "edge": i,
				"node": int(edges[i]["from"]) if t < 0.5 else int(edges[i]["to"])}
	return best

func distance_to_road(pos: Vector3) -> float:
	return float(nearest_road_point(pos)["distance"])

func is_on_road(pos: Vector3, tolerance: float = -1.0) -> bool:
	var info := nearest_road_point(pos)
	var tol := tolerance
	if tol < 0.0:
		var e := int(info["edge"])
		tol = float(edges[e]["width"]) * 0.5 + 3.0 if e >= 0 else 9.0
	return float(info["distance"]) <= tol

func speed_limit_at(pos: Vector3) -> float:
	var e := nearest_edge(pos)
	return float(edges[e]["speed"]) if e >= 0 else 11.0

func road_type_at(pos: Vector3) -> String:
	var e := nearest_edge(pos)
	return String(edges[e]["road_type"]) if e >= 0 else "residential"

func nearest_intersection(pos: Vector3) -> Vector3:
	if intersections.is_empty():
		return pos
	var best := nodes[intersections[0]]
	var best_d := 1e18
	for i in intersections:
		var d := Vector2(nodes[i].x - pos.x, nodes[i].z - pos.z).length_squared()
		if d < best_d:
			best_d = d
			best = nodes[i]
	return best

func distance_to_intersection(pos: Vector3) -> float:
	return Vector2(nearest_intersection(pos).x - pos.x, nearest_intersection(pos).z - pos.z).length()

func is_intersection_near(pos: Vector3, radius: float = 20.0) -> bool:
	return distance_to_intersection(pos) <= radius

func _has_point(pts: Array[Vector2], p: Vector2, tol: float) -> bool:
	for q in pts:
		if q.distance_to(p) < tol:
			return true
	return false

func _line_intersection(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> Vector2:
	# Intersection of segments a-b and c-d, or Vector2.INF if they do
	# not cross (parallel, or the crossing is outside either segment).
	var r := b - a
	var s := d - c
	var denom := r.x * s.y - r.y * s.x
	if absf(denom) < 0.0001:
		return Vector2.INF
	var t := ((c.x - a.x) * s.y - (c.y - a.y) * s.x) / denom
	var u := ((c.x - a.x) * r.y - (c.y - a.y) * r.x) / denom
	if t < 0.0 or t > 1.0 or u < 0.0 or u > 1.0:
		return Vector2.INF
	return a + r * t

func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var denom := ab.length_squared()
	if denom < 0.001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / denom, 0.0, 1.0)
	return p.distance_to(a + ab * t)

## ---- pathfinding (A*) ----------------------------------------------

func find_path(from_pos: Vector3, to_pos: Vector3, avoid_pos: Vector3 = Vector3.INF) -> Array[Vector3]:
	var from_id := nearest_node(from_pos)
	var to_id := nearest_node(to_pos)
	var ids := find_path_nodes(from_id, to_id, avoid_pos)
	var out: Array[Vector3] = []
	if ids.is_empty():
		return out
	# Start exactly at the caller's position projected on the road, then
	# the node chain, then the exact destination projected on the road.
	var start_pt: Vector3 = nearest_road_point(from_pos)["point"]
	var end_pt: Vector3 = nearest_road_point(to_pos)["point"]
	out.append(start_pt)
	for id in ids:
		out.append(nodes[id])
	out.append(end_pt)
	return _simplify(out)

func find_path_nodes(from_id: int, to_id: int, avoid_pos: Vector3 = Vector3.INF) -> Array[int]:
	var out: Array[int] = []
	if from_id < 0 or to_id < 0 or nodes.is_empty():
		return out
	if from_id == to_id:
		return [from_id]
	var avoid_edge := -1
	if avoid_pos != Vector3.INF:
		avoid_edge = nearest_edge(avoid_pos)
	var open: Array[int] = [from_id]
	var g := {from_id: 0.0}
	var came := {}
	var closed := {}
	while not open.is_empty():
		# Lowest f = g + heuristic (Euclidean to target).
		var best_i := 0
		var best_f := 1e18
		for i in range(open.size()):
			var nid: int = open[i]
			var f: float = float(g.get(nid, 1e18)) + Vector2(nodes[nid].x - nodes[to_id].x, nodes[nid].z - nodes[to_id].z).length()
			if f < best_f:
				best_f = f
				best_i = i
		var current: int = open[best_i]
		open.remove_at(best_i)
		if current == to_id:
			var path: Array[int] = [current]
			while came.has(current):
				current = int(came[current])
				path.push_front(current)
			return path
		closed[current] = true
		for eid in adjacency[current]:
			if int(eid) == avoid_edge:
				continue
			var e: Dictionary = edges[eid]
			if bool(e["blocked"]):
				continue
			var nb: int = int(e["to"])
			if closed.has(nb):
				continue
			var ng: float = float(g.get(current, 1e18)) + float(e["length"])
			if ng < float(g.get(nb, 1e18)):
				g[nb] = ng
				came[nb] = current
				if not open.has(nb):
					open.append(nb)
	return out

func _simplify(path: Array[Vector3]) -> Array[Vector3]:
	# Drop consecutive points closer than 4 m (keeps Car steering smooth
	# and waypoint lists short); keep first/last.
	if path.size() <= 2:
		return path
	var out: Array[Vector3] = [path[0]]
	for i in range(1, path.size() - 1):
		if path[i].distance_to(out[out.size() - 1]) >= 4.0:
			out.append(path[i])
	# v8 fix: the last point was appended unconditionally, so when the
	# destination's road projection equals the last node (common at
	# intersections) the path ended with a DUPLICATE point — and the
	# sidewalk offsetter then offset that duplicate onto the CROSS
	# road's centreline (clearance 0). Only append it if it is new.
	if path[path.size() - 1].distance_to(out[out.size() - 1]) >= 4.0:
		out.append(path[path.size() - 1])
	return out

func route(from_pos: Vector3, to_pos: Vector3) -> Array[Vector3]:
	return find_path(from_pos, to_pos)

func random_node(rng: RandomNumberGenerator) -> int:
	if nodes.is_empty():
		return -1
	return rng.randi_range(0, nodes.size() - 1)

func random_destination(from_pos: Vector3, rng: RandomNumberGenerator, min_dist: float = 300.0) -> Vector3:
	if nodes.is_empty():
		return from_pos
	# Only nodes in the caller's own component are reachable — picking
	# a node on another island would return an empty path (correctly:
	# no road joins the islands, so no route may cross the gap).
	var comp := component_of(from_pos)
	var pool: Array = _component_nodes.get(comp, [])
	if pool.is_empty():
		pool = nodes
	for attempt in range(20):
		var n: Vector3 = nodes[int(pool[rng.randi_range(0, pool.size() - 1)])]
		if Vector2(n.x - from_pos.x, n.z - from_pos.z).length() >= min_dist:
			return n
	return nodes[int(pool[rng.randi_range(0, pool.size() - 1)])]

func block_edge_near(pos: Vector3) -> int:
	var e := nearest_edge(pos)
	if e >= 0:
		edges[e]["blocked"] = true
		# Also block the reverse lane so the detour really avoids it.
		for i in range(edges.size()):
			if int(edges[i]["from"]) == int(edges[e]["to"]) and int(edges[i]["to"]) == int(edges[e]["from"]):
				edges[i]["blocked"] = true
	return e

func unblock_all() -> void:
	for e in edges:
		e["blocked"] = false

func stats() -> Dictionary:
	return {"nodes": nodes.size(), "edges": edges.size(), "intersections": intersections.size(), "components": _component_nodes.size()}
