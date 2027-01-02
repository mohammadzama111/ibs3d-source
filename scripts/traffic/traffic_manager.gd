class_name TrafficManager
extends Node3D







signal vehicle_stopped_at_red(count: int)

var circuits: Array = []
var signal_nodes: Array = []
# one paint per kind already on the road, so two cars side by side do not wear the same colour
var _used_paints: Dictionary = {}
var vehicles: Array = []
var peds: Array = []
var player: Node3D
var density: = 16
var ped_target: = 20

var ns_green: = true
var phase_time: = 0.0
const PHASE_LENGTH: = 9.0
const RECYCLE_DIST: = 260.0
const SPAWN_MIN: = 70.0

var _player_circuit: Dictionary = {}
var _ped_scene: PackedScene
var _stopped: = 0


func setup(circuit_list: Array, signals: Array, player_node: Node3D, density_count: int, ped_count: int) -> void :
	circuits = circuit_list
	signal_nodes = signals
	player = player_node
	density = density_count
	ped_target = ped_count
	_player_circuit = _nearest_circuit(player.global_position if player != null else Vector3(0, 0, 40))
	_load_ped_scene()
	_spawn_vehicles()
	_spawn_peds()


func _load_ped_scene() -> void :
	var paths: = [
		"res://assets/kenney/mini-characters/character-male-a.glb", 
		"res://assets/kenney/mini-characters/character-male-c.glb", 
		"res://assets/kenney/mini-characters/character-female-a.glb", 
		"res://assets/kenney/mini-characters/character-female-c.glb", 
	]
	for p in paths:
		if ResourceLoader.exists(p):
			_ped_scene = load(p)
			return


func _nearest_circuit(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d: = 1.0e9
	for c in circuits:
		var d: = _circuit_dist(c, pos)
		if d < best_d:
			best_d = d
			best = c
	return best


func _forward() -> Vector3:
	if player == null:
		return Vector3(0, 0, -1)
	var f: = - player.global_transform.basis.z
	f.y = 0.0
	return f.normalized()


func _circuit_dist(c: Dictionary, pos: Vector3) -> float:
	var best: = 1.0e9
	for p in (c["points"] as PackedVector3Array):
		best = minf(best, Vector2(p.x - pos.x, p.z - pos.z).length())
	return best


func _sample_circuit(c: Dictionary, d: float) -> Vector3:
	var pts: PackedVector3Array = c["points"]
	if pts.size() == 0:
		return Vector3.ZERO
	var acc: = 0.0
	for i in range(1, pts.size()):
		var seg: = pts[i - 1].distance_to(pts[i])
		if acc + seg >= d:
			return pts[i - 1].lerp(pts[i], (d - acc) / maxf(seg, 0.001))
		acc += seg
	return pts[pts.size() - 1]


func _spot_free(path: PackedVector3Array, d: float, ignore: Node = null) -> bool:
	# Two vehicles were spawning on top of each other (a truck and a bus 2 cm apart) because the
	# overflow cars took a random distance with no spacing check. Every placement now has to clear
	# the other vehicles already on that same road.
	var p: = _sample_circuit({"points": path}, d)
	for v in vehicles:
		if v == ignore:
			continue
		var tv: TrafficVehicle = v
		if tv.circuit != path:
			continue
		if _sample_circuit({"points": path}, tv.dist).distance_to(p) < 12.0:
			return false
	return true


func _spawn_vehicles() -> void :
	# IBS_TRAFFICSEED (2 Jan): where traffic sits is drawn from the global RNG, so two runs of the
	# same build put the cars in different places and a before/after frame proves nothing. With a
	# seed the spawn is reproducible and the only difference left in the frame is the change.
	if OS.get_environment("IBS_TRAFFICSEED") != "":
		seed(int(OS.get_environment("IBS_TRAFFICSEED")))
	if circuits.is_empty():
		return
	# IBS_FREEZE=1 gives a reproducible A/B frame: the same traffic in the same places, standing still
	if OS.get_environment("IBS_FREEZE") == "1":
		seed(987654)
	# The road the player is actually on gets the traffic, and it gets it close. Before this the
	# spawn points were spread over all 28 circuits, so the street in front of the bike was mostly
	# empty and the cars sat on side roads the player never reached. Now the nearest circuit is
	# filled first from 14 m out, and only then do the other roads take the leftovers.
	var spawn_pos: Vector3 = player.global_position if player != null else Vector3(0, 0, 40)
	var fwd: = _forward()
	var order: Array = []
	if not _player_circuit.is_empty():
		order.append(_player_circuit)
	for c in circuits:
		if c != _player_circuit:
			order.append(c)
	var cands: Array = []
	for c in order:
		var cpts: PackedVector3Array = c["points"]
		var loop_len: = 0.0
		for k in range(1, cpts.size()):
			loop_len += cpts[k - 1].distance_to(cpts[k])
		var on_own: bool = c == _player_circuit
		var lo: = 14.0 if on_own else 30.0
		var hi: = 130.0 if on_own else 190.0
		var d: = 0.0
		while d < loop_len:
			var p: = _sample_circuit(c, d)
			var off: = Vector3(p.x - spawn_pos.x, 0.0, p.z - spawn_pos.z)
			var dist: = off.length()
			if dist > lo and dist < hi and off.normalized().dot(fwd) > 0.55:
				cands.append({"c": c, "d": d, "p": p, "dist": dist})
			d += 6.0
		if on_own and cands.size() >= 12:
			break
	cands.sort_custom(func(a, b): return float(a["dist"]) < float(b["dist"]))
	# Take from both sides of the road. The gameplay camera sits behind the rider, so a queue of
	# cars in the lane straight ahead is hidden behind his back; the ones that read on screen are
	# the ones beside him. Alternating left and right keeps traffic visible in both lanes.
	var left_lane: Array = []
	var right_lane: Array = []
	for cand in cands:
		var cp: Vector3 = cand["p"]
		cand["side"] = 0 if cp.x < spawn_pos.x else 1
		if cp.x < spawn_pos.x:
			left_lane.append(cand)
		else:
			right_lane.append(cand)
	var mixed: Array = []
	var mi: = 0
	while mi < left_lane.size() or mi < right_lane.size():
		if mi < right_lane.size():
			mixed.append(right_lane[mi])
		if mi < left_lane.size():
			mixed.append(left_lane[mi])
		mi += 1
	var picks: Array = []
	for cand in mixed:
		var ok: = true
		# spacing only counts inside a lane: a car in the opposite lane is 7 m sideways away and
		# that is exactly the pairing the camera needs to see traffic beside the rider
		for q in picks:
			if int(q["side"]) != int(cand["side"]):
				continue
			if (cand["p"] as Vector3).distance_to(q["p"] as Vector3) < 11.0:
				ok = false
				break
		if ok:
			picks.append(cand)
		if picks.size() >= 12:
			break
	print("TRAFFIC_SPAWN picks=", picks.size(), " own_road=", String(_player_circuit.get("name", "?")), " near=", (float(picks[0]["dist"]) if picks.size() > 0 else -1.0))
	var kinds: = ["car", "car", "car", "auto", "bike", "truck", "bus"]
	for i in range(density):
		var circuit: Dictionary
		var start: float
		if i < picks.size():
			circuit = picks[i]["c"]
			start = float(picks[i]["d"])
		else:
			circuit = circuits[i % circuits.size()]
			start = randf() * 100.0
			for attempt in range(24):
				var try_c: Dictionary = circuits[randi() % circuits.size()]
				var try_s: = randf() * 100.0
				if _spot_free(try_c["points"], try_s):
					circuit = try_c
					start = try_s
					break
		var v: = TrafficVehicle.new()
		var kind: String = kinds[i % kinds.size()]
		var cruise: = 9.0
		match kind:
			"truck":
				cruise = 7.0
			"bus":
				cruise = 7.5
			"auto":
				cruise = 6.5
			"bike":
				cruise = 11.0
			_:
				cruise = 10.0
		var path: PackedVector3Array = circuit["points"]
		var pal: Array = TrafficVehicle.palette_for(kind)
		var free_cols: Array = []
		for pc in pal:
			if not _used_paints.get(kind, []).has(pc):
				free_cols.append(pc)
		# once every colour of that kind is on the road, repeats are unavoidable: take any
		var pick: Color = pal[randi() % pal.size()]
		if not free_cols.is_empty():
			pick = free_cols[randi() % free_cols.size()]
		if not _used_paints.has(kind):
			_used_paints[kind] = []
		_used_paints[kind].append(pick)
		v.setup(kind, path, start, cruise, pick)
		# IBS_TRAFFICDBG=1 (2 Jan): what a MultiMesh pass would actually have to batch. Every part is
		# its own MeshInstance3D, so the per-kind part count is the floor for "one MultiMesh per
		# (kind, part)" and the reason that alone cannot reach the parent's under-10 target.
		if OS.get_environment("IBS_TRAFFICDBG") == "1":
			var pn: PackedStringArray = PackedStringArray()
			for ch in v.get_children():
				if ch is MeshInstance3D:
					pn.append(String(ch.name))
			print("TRAFFICDBG kind=", kind, " parts=", pn.size(), " ", ", ".join(pn))
		add_child(v)
		v.name = "Traffic_%d" % i
		vehicles.append(v)
	_build_multimesh()


func _spawn_peds() -> void :
	if circuits.is_empty():
		return
	for i in range(ped_target):
		var circuit: Dictionary = circuits[i % circuits.size()]
		var path: PackedVector3Array = circuit["points"]
		if path.size() < 4:
			continue
		var ped: = Node3D.new()
		var mi: MeshInstance3D = null
		if _ped_scene:
			var inst: = _ped_scene.instantiate()
			for c in inst.get_children():
				if c is MeshInstance3D:
					mi = c
					break
			if mi:
				mi.get_parent().remove_child(mi)
				ped.add_child(mi)
				var box: = mi.get_aabb()
				var h: = maxf(box.size.y, 0.01)
				var s: = 1.75 / h
				mi.scale = Vector3.ONE * s
				mi.position = Vector3(0, - box.position.y * s, 0)
			inst.free()
		if mi == null:

			var mb: = MeshBuilder.new()
			mb.begin()
			mb.box(Vector3(0, 0.9, 0), Vector3(0.4, 0.9, 0.24))
			mb.sphere(Vector3(0, 1.5, 0), 0.16, 8, 6)
			var m: = StandardMaterial3D.new()
			m.albedo_color = _ped_paint(i)
			var mm: = MeshInstance3D.new()
			mm.mesh = mb.commit(m)
			ped.add_child(mm)
		ped.set_meta("dist", randf() * 100.0)
		# walk on the pavement, not in the traffic lane: half the road plus the kerb
		ped.set_meta("off", float(circuit.get("width", 14.0)) * 0.5 + 1.55)
		ped.set_meta("side", 1.0 if i % 2 == 0 else - 1.0)
		ped.set_meta("path", path)
		ped.set_meta("speed", randf_range(0.9, 1.6))
		ped.set_meta("bob", randf() * TAU)
		add_child(ped)
		peds.append(ped)


func _process(delta: float) -> void :
	if OS.get_environment("IBS_FREEZE") == "1":
		return
	phase_time += delta
	if phase_time >= PHASE_LENGTH:
		phase_time = 0.0
		ns_green = not ns_green
		_apply_signal_visuals()
	_update_vehicles(delta)
	_update_multimesh()
	_update_peds(delta)


const PED_PAINTS: = [Color("#4a5a6a"), Color("#8c4a3a"), Color("#3a6b8c"), Color("#6b5a3a"), 
	Color("#4a6b4a"), Color("#7a3a5a"), Color("#2f3a4a"), Color("#9c8c5a")]


func _ped_paint(i: int) -> Color:
	# pedestrians used to share one colour, which read as a row of identical mannequins
	return PED_PAINTS[i % PED_PAINTS.size()]


func _apply_signal_visuals() -> void :
	for s in signal_nodes:
		# the lamp nodes must stay real MeshInstance3D children: anything unnamed under the world
		# root gets batched into a MultiMesh and freed, which is why these came back as freed
		# instances and the lights never changed. Keep the guard anyway.
		var red: MeshInstance3D = null
		var green: MeshInstance3D = null
		if is_instance_valid(s.get("red")):
			red = s.get("red")
		if is_instance_valid(s.get("green")):
			green = s.get("green")
		var is_ns: = int(s.get("axis", 0)) == 0
		var green_on: = ns_green if is_ns else not ns_green
		if red:
			red.visible = not green_on
		if green:
			green.visible = green_on


func _update_vehicles(delta: float) -> void :
	_stopped = 0
	var player_pos: = Vector3.ZERO
	if player:
		player_pos = player.global_position
	for v in vehicles:
		var tv: TrafficVehicle = v
		var target: = tv.cruise

		for other in vehicles:
			if other == tv:
				continue
			var ov: TrafficVehicle = other
			if ov.circuit != tv.circuit:
				continue
			var gap: = fposmod(ov.distance_along() - tv.distance_along(), maxf(ov.total_len, 1.0))
			# 9 m was not enough room to brake from 10 m/s, so queues at a red light used to pile
			# up into each other. Look further ahead and stop short.
			if gap < 16.0:
				if gap < 8.0:
					target = 0.0
				else:
					target = minf(target, maxf(0.0, ov.speed - 0.6))

		if _red_ahead(tv):
			target = 0.0
			_stopped += 1

		if player:
			var to_player: = player_pos - tv.global_position
			var fwd: = - tv.global_transform.basis.z
			var d: = to_player.length()
			if d < 8.0 and to_player.normalized().dot(fwd) > 0.5:
				target = 0.0
		tv.update_vehicle(delta, target)

		if player and tv.global_position.distance_to(player_pos) > RECYCLE_DIST:
			_recycle(tv, player_pos)
	vehicle_stopped_at_red.emit(_stopped)


func _red_ahead(tv: TrafficVehicle) -> bool:
	if signal_nodes.is_empty():
		return false
	var fwd: = - tv.global_transform.basis.z
	var pos: = tv.global_position
	for s in signal_nodes:
		var spos: Vector3 = s.get("pos", Vector3.ZERO)
		var to: = spos - pos
		to.y = 0.0
		var d: = to.length()
		if d > 22.0 or d < 0.5:
			continue
		if to.normalized().dot(fwd) < 0.55:
			continue
		var is_ns_road: = absf(fwd.z) > absf(fwd.x)
		var green: = ns_green if is_ns_road else not ns_green
		if not green:
			return true
	return false


func _recycle(tv: TrafficVehicle, player_pos: Vector3) -> void :
	if circuits.is_empty():
		return
	# A recycled car goes back on the player's own road, ahead of him. Recycling onto a random
	# circuit left long stretches of the road he was riding with no traffic at all.
	var fwd: = _forward()
	var c: Dictionary = _player_circuit
	if c.is_empty() or randf() < 0.2:
		c = circuits[randi() % circuits.size()]
	var path: PackedVector3Array = c["points"]
	if path.size() < 4:
		return
	var best_idx: = -1
	var best_err: = 1.0e9
	var cands: Array = []
	for i in range(path.size()):
		var off: = Vector3(path[i].x - player_pos.x, 0.0, path[i].z - player_pos.z)
		var d: = off.length()
		if d < 45.0 or d > 150.0:
			continue
		if off.normalized().dot(fwd) < 0.5:
			continue
		cands.append({"i": i, "err": absf(d - 110.0)})
	cands.sort_custom(func(a, b): return float(a["err"]) < float(b["err"]))
	# exact arc length of every point: idx / size * total_len is only an approximation and the
	# spacing check was being run against a point metres away from where the car actually landed
	var cum: = PackedFloat32Array()
	cum.append(0.0)
	for k in range(1, path.size()):
		cum.append(cum[k - 1] + path[k - 1].distance_to(path[k]))
	for cand in cands:
		var idx: = int(cand["i"])
		if _spot_free(path, cum[idx], tv):
			best_idx = idx
			break
	if best_idx < 0:
		# no point of this circuit sits ahead of the player: leave the car where it is instead of
		# dropping it somewhere random, which used to land it beyond the recycle distance again and
		# rebuild its meshes every single frame until the game crawled
		return
	tv.setup(tv.kind, path, float(best_idx) / float(path.size()) * tv.total_len, tv.cruise)
	# setup() rebuilt the cumulative table, so snap dist to the true arc length of that point.
	# With the old approximation every later spacing check compared against the wrong position.
	if tv.cumulative.size() > best_idx:
		tv.dist = tv.cumulative[best_idx]
	tv.global_position = path[best_idx]


func _update_peds(delta: float) -> void :
	for ped in peds:
		var path: PackedVector3Array = ped.get_meta("path")
		if path.size() < 2:
			continue
		var d: float = ped.get_meta("dist") + float(ped.get_meta("speed")) * delta
		var idx: = int(d) % path.size()
		var nxt: = (idx + 1) % path.size()
		var p: Vector3 = path[idx]
		var q: Vector3 = path[nxt]
		var dir: = (q - p)
		if dir.length() > 0.01:
			ped.rotation.y = atan2(dir.x, dir.z)

		var left: = Vector3( - dir.z, 0, dir.x).normalized()
		ped.global_position = p + left * float(ped.get_meta("off")) * float(ped.get_meta("side")) + Vector3(0, 0.16, 0)
		ped.set_meta("dist", d)
		var bob: float = ped.get_meta("bob") + delta * 7.0
		ped.set_meta("bob", bob)
		ped.position.y = 0.16 + absf(sin(bob)) * 0.05


# ---- MultiMesh batching for traffic (parent, 2 Jan) -------------------------------------------
# Measured at the CAP camera: 16 vehicles cost 83 of the 91 traffic draw calls, because every part
# of every vehicle is its own MeshInstance3D (car: Bumpers, Body, Glass, Wheels, ArchLips, Rims,
# Lights, Taillights). Vehicles of one kind carry identical geometry and differ only in paint, so
# each (kind, part) becomes one MultiMeshInstance3D with one instance per vehicle of that kind:
# 8 + 5 + 5 + 5 + 5 = 28 draws instead of 83.
# Nothing visible changes. The meshes and materials are the same objects; the only part that gets
# a different material is Body, whose paint moves from albedo_color to the per-instance colour (the
# duplicate material is white and reads vertex colour, and the mesh carries no vertex colours, so
# white x paint = the same paint as before). IBS_NOMM=1 keeps the old per-vehicle meshes for an A/B.
var _mm_entries: Array = []


func _build_multimesh() -> void :
	if OS.get_environment("IBS_NOMM") == "1":
		return
	var by_kind: Dictionary = {}
	for v in vehicles:
		var tv: TrafficVehicle = v
		if not by_kind.has(tv.kind):
			by_kind[tv.kind] = []
		(by_kind[tv.kind] as Array).append(tv)
	for kind in by_kind.keys():
		var list: Array = by_kind[kind]
		if list.size() < 2:
			continue
		var tpl: TrafficVehicle = list[0]
		var nodes: Array = []
		var has_body: bool = false
		for ch in tpl.get_children():
			if not (ch is MeshInstance3D):
				continue
			var mi: MeshInstance3D = ch
			if mi.mesh == null or mi.mesh.get_surface_count() == 0:
				continue
			var mmi: = MultiMeshInstance3D.new()
			var mm: = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			var is_body: bool = String(mi.name) == "Body"
			if is_body:
				var mat: Material = mi.mesh.surface_get_material(0)
				if mat is StandardMaterial3D:
					var white: StandardMaterial3D = (mat as StandardMaterial3D).duplicate()
					white.albedo_color = Color(1, 1, 1, 1)
					white.vertex_color_use_as_albedo = true
					var mdup: Mesh = mi.mesh.duplicate()
					mdup.surface_set_material(0, white)
					mm.mesh = mdup
					mm.use_colors = true
					has_body = true
				else:
					mm.mesh = mi.mesh
			else:
				mm.mesh = mi.mesh
			mm.instance_count = list.size()
			mmi.multimesh = mm
			mmi.name = "TrafficMM_%s_%s" % [kind, String(mi.name)]
			add_child(mmi)
			nodes.append(mmi)
		if nodes.is_empty():
			continue
		for v in list:
			var tv2: TrafficVehicle = v
			for ch in tv2.get_children():
				if ch is MeshInstance3D:
					(ch as MeshInstance3D).visible = false
		_mm_entries.append({"veh": list, "nodes": nodes, "body": has_body})
	if OS.get_environment("IBS_TRAFFICDBG") == "1":
		var tot: int = 0
		for e in _mm_entries:
			tot += (e["nodes"] as Array).size()
		print("TRAFFICMM kinds=", _mm_entries.size(), " multimeshes=", tot, " vehicles=", vehicles.size())


func _update_multimesh() -> void :
	for e in _mm_entries:
		var list: Array = e["veh"]
		var nodes: Array = e["nodes"]
		for i in range(list.size()):
			var tv: TrafficVehicle = list[i]
			var xf: Transform3D = tv.transform
			for n in nodes:
				var mmi: MultiMeshInstance3D = n
				var mm: MultiMesh = mmi.multimesh
				mm.set_instance_transform(i, xf)
				if mm.use_colors:
					mm.set_instance_color(i, tv.paint)
