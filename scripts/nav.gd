class_name Nav
extends RefCounted
# Oddiy yo'lak grafi: mijozlar javonlarga urilmasdan yuradi

const XS := [-3.4, -1.7, 0.0, 1.7, 3.35]
const ZS := [1.8, 0.79, -0.76, -1.95]

var pos := {}
var adj := {}

func _init() -> void:
	for xi in range(XS.size()):
		for zi in range(ZS.size()):
			_add("%d_%d" % [xi, zi], Vector3(XS[xi], 0, ZS[zi]))
	_add("F", Vector3(1.0, 0, 1.8))
	for xi in range(XS.size()):
		for zi in range(ZS.size() - 1):
			_link("%d_%d" % [xi, zi], "%d_%d" % [xi, zi + 1])
	for xi in range(XS.size() - 1):
		_link("%d_3" % xi, "%d_3" % (xi + 1))
	_link("1_0", "2_0")
	_link("2_0", "F")
	_link("F", "3_0")
	_link("3_0", "4_0")

func _add(id: String, p: Vector3) -> void:
	pos[id] = p
	adj[id] = []

func _link(a: String, b: String) -> void:
	adj[a].append(b)
	adj[b].append(a)

func node_for(x: float, z: float) -> String:
	var best := ""
	var bd := 1e9
	for id in pos.keys():
		var d: float = (pos[id] as Vector3).distance_to(Vector3(x, 0, z))
		if d < bd:
			bd = d
			best = id
	return best

func route(a: String, b: String) -> Array:
	# Dijkstra
	var dist := {}
	var prev := {}
	var open: Array = [a]
	for k in pos.keys():
		dist[k] = 1e9
	dist[a] = 0.0
	var done := {}
	while open.size() > 0:
		var cur: String = open[0]
		for o in open:
			if dist[o] < dist[cur]:
				cur = o
		open.erase(cur)
		if done.has(cur):
			continue
		done[cur] = true
		if cur == b:
			break
		for n in adj[cur]:
			var nd: float = dist[cur] + (pos[cur] as Vector3).distance_to(pos[n])
			if nd < dist[n]:
				dist[n] = nd
				prev[n] = cur
				open.append(n)
	var out: Array = []
	var c := b
	while c != a:
		out.push_front(pos[c])
		if not prev.has(c):
			break
		c = prev[c]
	return out
