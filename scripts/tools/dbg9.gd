extends Node

# Drives the bike straight into a city building and reports how far the camera
# actually jitters before and after the hit, so the crash shake is measured, not assumed.
var world: Node
var bike: Node
var cam: Node

func _ready() -> void :
	world = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	for i in range(70):
		await get_tree().physics_frame
	bike = world.bike
	cam = world.cam

	var base_amp: = await _sample(500)
	print("shake before impact: max offset %.4f m" % base_amp)

	# find a real wall with a ray, then run into it from 7 m out
	var from: = Vector3(0, 1.0, 330)
	var hit: Dictionary = {}
	var best: = 999.0
	for k in range(16):
		var dir: = Vector3(cos(TAU * float(k) / 16.0), 0, sin(TAU * float(k) / 16.0))
		var q: = PhysicsRayQueryParameters3D.create(from, from + dir * 120.0, 1)
		q.exclude = [bike.get_rid()]
		var h: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty():
			var dist: float = from.distance_to(h["position"])
			if dist < best:
				best = dist
				hit = h
	if hit.is_empty():
		print("no wall found by ray - test inconclusive")
		get_tree().quit()
		return
	var wall: Vector3 = hit["position"]
	var away: = (from - wall).normalized()
	var start: = wall + away * 20.0
	var yaw: = atan2(away.x, away.z)
	bike.teleport(Vector3(start.x, 0.7, start.z), yaw)
	for i in range(15):
		await get_tree().physics_frame
	world.hud.touch.throttle = 1.0
	var t: = 0
	var crashed: = false
	while t < 240 and not crashed:
		await get_tree().physics_frame
		t += 1
		if bike.condition < 99.9:
			crashed = true
	world.hud.touch.throttle = 0.0
	print("wall at %s, impact after %d frames, crashed=%s condition=%.1f, speed=%.1f km/h" % [str(wall), t, str(crashed), bike.condition, bike.speed_kmh()])
	var hit_amp: = await _sample(200)
	print("shake right after impact: max offset %.4f m (impact=%.3f)" % [hit_amp, cam._impact])
	var late_amp: = await _sample(2000)
	print("shake over the next 2 s (decay tail): max offset %.4f m (impact now %.3f, speed=%.1f)" % [late_amp, cam._impact, bike.speed_kmh()])
	get_tree().quit()


func _sample(frames: int) -> float :
	# frames here are wall-clock samples: headless process frames are far faster than 60 Hz,
	# so counting frames would measure almost no elapsed time and the decay would look stuck.
	var worst: = 0.0
	var t0: = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < frames:
		await get_tree().process_frame
		if cam == null or cam.cam == null:
			continue
		var d: float = cam.cam.global_position.distance_to(cam.global_position)
		worst = maxf(worst, d)
	return worst
