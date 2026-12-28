class_name MissionManager
extends Node3D





signal mission_started(mission: Dictionary)
signal objective_changed(text: String, index: int, total: int)
signal mission_completed(mission: Dictionary, reward: int)
signal mission_failed(mission: Dictionary, reason: String)

var bike: PlayerBike
var missions: Array = []
var active: Dictionary = {}
var state: = "idle"
var waypoints: Array = []
var wp_index: = 0
var time_left: = 0.0
var timer_on: = false
var distance_done: = 0.0
var distance_target: = 0.0
var cone_hits: = 0
var beacons: Array = []
var cone_nodes: Array = []
var _last_pos: = Vector3.ZERO
var _pulse: = 0.0


func setup(bike_node: PlayerBike, mission_list: Array) -> void :
	bike = bike_node
	missions = mission_list
	_last_pos = bike.global_position if bike else Vector3.ZERO


func start(mission_id: String) -> bool:
	var m: = find(mission_id)
	if m.is_empty():
		return false
	if bike:
		_last_pos = bike.global_position
	active = m
	state = "active"
	waypoints = []
	var start_pos: Vector3 = m.get("start", Vector3.ZERO)
	if m.get("type", "") == "delivery":
		waypoints.append(m.get("pickup", start_pos))
	for w in m.get("waypoints", []):
		var wp: Vector3 = w

		if wp.z < WorldLayout.MOUNTAIN_START_Z:
			wp.y = WorldLayout.mountain_height(wp.x, wp.z)
		waypoints.append(wp)
	wp_index = 0
	timer_on = float(m.get("time", 0.0)) > 0.0
	time_left = float(m.get("time", 0.0))
	distance_done = 0.0
	distance_target = float(m.get("distance", 0.0))
	cone_hits = 0
	_clear_beacons()
	_build_beacons()
	if String(m.get("type", "")) == "precision":
		_build_cones()
	mission_started.emit(active)
	_emit_objective()
	return true


func find(mission_id: String) -> Dictionary:
	for m in missions:
		if String(m.get("id", "")) == mission_id:
			return m
	return {}


func abort(reason: = "aborted") -> void :
	if state != "active":
		return
	state = "failed"
	_clear_beacons()
	mission_failed.emit(active, reason)


func _process(delta: float) -> void :
	_pulse += delta
	for b in beacons:
		if b and b is Node3D:
			b.rotate_y(delta * 0.8)
	if state != "active" or bike == null:
		return
	if timer_on:
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			abort("Out of time")
			return

	if String(active.get("type", "")) == "distance":
		var moved: = bike.global_position.distance_to(_last_pos)
		if moved < 30.0:
			distance_done += moved
		_last_pos = bike.global_position
		if distance_done >= distance_target:
			_complete()
			return
	if wp_index >= waypoints.size():
		return
	var target: Vector3 = waypoints[wp_index]
	var dist: = bike.global_position.distance_to(target)
	var type: = String(active.get("type", ""))
	match type:
		"parking":
			if dist < 7.0 and bike.speed_kmh() < 7.0:
				_complete()
		"precision":
			if dist < 9.0:
				_complete()
		_:
			if dist < 15.0:
				wp_index += 1
				if wp_index >= waypoints.size():
					_complete()
				else:
					_emit_objective()
	_last_pos = bike.global_position
	for c in cone_nodes:
		if c and bike.global_position.distance_to(c.global_position) < 1.4:
			cone_hits += 1
			c.visible = false
			if cone_hits > 2:
				abort("Knocked over too many cones")


func _complete() -> void :
	state = "done"
	_clear_beacons()
	mission_completed.emit(active, int(active.get("reward", 0)))


func current_target() -> Vector3:
	if state == "active" and wp_index < waypoints.size():
		return waypoints[wp_index]
	return Vector3.INF


func objective_text() -> String:
	if state != "active":
		return ""
	var type: = String(active.get("type", ""))
	if type == "distance":
		return "%s: %.0f / %.0f m" % [String(active.get("name", "")), distance_done, distance_target]
	if wp_index < waypoints.size():
		var verb: = "Go to"
		if type == "delivery" and wp_index == 0:
			verb = "Pick up at"
		elif type == "delivery":
			verb = "Deliver to"
		elif type == "explore":
			verb = "Visit"
		return "%s %s (%d/%d)" % [verb, String(active.get("name", "")), wp_index + 1, waypoints.size()]
	return String(active.get("name", ""))


func _emit_objective() -> void :
	objective_changed.emit(objective_text(), wp_index, waypoints.size())


func _clear_beacons() -> void :
	for b in beacons:
		if is_instance_valid(b):
			b.queue_free()
	beacons.clear()
	for c in cone_nodes:
		if is_instance_valid(c):
			c.queue_free()
	cone_nodes.clear()


func _build_beacons() -> void :
	for w in waypoints:
		var beacon: = Node3D.new()
		var mb: = MeshBuilder.new()
		mb.begin()
		mb.tube(Vector3(0, 0.2, 0), Vector3(0, 34.0, 0), 2.2, 0.6, 12, false)
		var mat: = StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.62, 0.12, 0.28)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi: = MeshInstance3D.new()
		mi.mesh = mb.commit(mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beacon.add_child(mi)

		var ring: = MeshBuilder.new()
		ring.begin()
		ring.torus(Vector3(0, 0.15, 0), Vector3.UP, 6.0, 0.25, 24, 6)
		var rmi: = MeshInstance3D.new()
		rmi.mesh = ring.commit(mat)
		beacon.add_child(rmi)
		beacon.position = w
		add_child(beacon)
		beacons.append(beacon)


func _build_cones() -> void :
	var start: Vector3 = active.get("start", Vector3.ZERO)
	var end: Vector3 = waypoints[0] if waypoints.size() > 0 else start + Vector3(30, 0, 0)
	var dir: = (end - start)
	dir.y = 0.0
	if dir.length() < 1.0:
		return
	dir = dir.normalized()
	var side: = Vector3( - dir.z, 0, dir.x)
	for i in range(8):
		var t: = 0.15 + float(i) * 0.1
		var centre: = start.lerp(end, t)
		for s in [-1.0, 1.0]:
			var cone: = _cone(centre + side * 2.6 * s)
			cone_nodes.append(cone)


func _cone(pos: Vector3) -> MeshInstance3D:
	var mb: = MeshBuilder.new()
	mb.begin()
	mb.tube(Vector3(0, 0, 0), Vector3(0, 0.7, 0), 0.26, 0.04, 10, true)
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = Color("#ff6a00")
	var mi: = MeshInstance3D.new()
	mi.mesh = mb.commit(mat)
	mi.position = pos
	add_child(mi)
	return mi
