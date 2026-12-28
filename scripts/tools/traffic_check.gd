extends Node
# Headless traffic audit: simulates a long ride and reports, from the live
# TrafficManager state, whether lanes/direction are right and whether any two
# vehicles overlap.  godot --headless --path . scenes/tcheck.tscn -- <quality> <seconds> <speed>
# prints AUDIT lines only; no rendering, no saves.

func _ready() -> void:
	var a: = OS.get_cmdline_user_args()
	var q: = int(a[0]) if a.size() > 0 else 1
	var secs: = float(a[1]) if a.size() > 1 else 120.0
	var spd: = float(a[2]) if a.size() > 2 else 12.0
	GameState.set_setting("quality", q)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 900:
		guard += 1
		await get_tree().process_frame
	var bike: Node3D = world.get("bike")
	var tm: Node = world.get("traffic")
	await get_tree().process_frame
	print("AUDIT quality=", q, " sim_seconds=", secs, " spawn_pos=", bike.global_position)

	var step: = 0.05
	var steps: = int(secs / step)
	var counts: Array = []
	var min_gap: = 1.0e9
	var min_gap_pair: = ""
	var wrong_dir: = 0
	var wrong_side: = 0
	var sample_rows: Array = []
	var near_total: = 0
	var near_samples: = 0
	var overlaps: = 0
	var wrong_rows: Array = []
	var overlap_rows: Array = []

	for i in range(steps):
		# ride north along the road at a steady speed, like a long straight run
		bike.global_position += Vector3(0, 0, - spd * step)
		tm._process(step)
		if i % 20 != 0:
			continue
		var vs: Array = tm.get("vehicles")
		var pos: = bike.global_position
		var fwd: = - bike.global_transform.basis.z
		var right: = bike.global_transform.basis.x
		var near: = 0
		var rows: Array = []
		for v in vs:
			var tv: Node3D = v
			var rel: = tv.global_position - pos
			if rel.length() > 150.0:
				continue
			near += 1
			near_total += 1
			near_samples += 1
			var lateral: = rel.dot(right)
			var along: = rel.dot(fwd)
			var vf: = - tv.global_transform.basis.z
			var dot: = vf.dot(fwd)
			var same: = dot > 0.5
			var oncoming: = dot < -0.5
			# left-hand traffic: our lane is the left one, so a car sharing our
			# direction must sit on the left of the road centre (lateral <= ~0) and
			# an oncoming car must sit on the right (lateral >= ~2 m)
			if along > 3.0 and along < 90.0 and absf(lateral) < 15.0:
				if same and lateral > 2.0:
					wrong_side += 1
					if wrong_rows.size() < 5:
						wrong_rows.append("same-dir on right: %s along=%.0f lat=%.1f t=%.0fs" % [tv.get("kind"), along, lateral, i * step])
				elif oncoming and lateral < 1.0:
					wrong_side += 1
					if wrong_rows.size() < 5:
						wrong_rows.append("oncoming on left: %s along=%.0f lat=%.1f t=%.0fs" % [tv.get("kind"), along, lateral, i * step])
			if along > 0.0 and along < 60.0 and absf(lateral) < 12.0 and dot > -0.3 and dot < 0.3:
				wrong_dir += 1
			if rows.size() < 6 and along > 0.0 and along < 70.0:
				rows.append("%s %.1fm lat=%.1f dot=%.2f" % [tv.get("kind"), along, lateral, dot])
		# pairwise overlap on the whole set
		for x in range(vs.size()):
			for y in range(x + 1, vs.size()):
				var p: Node3D = vs[x]
				var o: Node3D = vs[y]
				var d: = p.global_position.distance_to(o.global_position)
				# only same-road pairs matter: two cars meeting at a crossing are on different
				# circuits and are not "inside each other" in a lane
				if p.get("circuit") != o.get("circuit"):
					continue
				if d < min_gap:
					min_gap = d
					min_gap_pair = "%s/%s" % [p.get("kind"), o.get("kind")]
				if d < 3.0:
					overlaps += 1
					if overlap_rows.size() < 4:
						overlap_rows.append("%s<->%s %.2fm at %s" % [p.get("kind"), o.get("kind"), d, p.global_position])
		counts.append(near)
		if sample_rows.size() < 3 and rows.size() >= 3:
			sample_rows.append("  t=%.0fs near=%d: %s" % [i * step, near, ", ".join(rows)])

	var sum: = 0
	for c in counts:
		sum += c
	print("AUDIT samples=", counts.size(), " near_avg=%.1f" % (float(sum) / maxf(1.0, counts.size())), " near_min=", counts.min() if counts.size() else -1, " near_max=", counts.max() if counts.size() else -1)
	print("AUDIT total_vehicles=", (tm.get("vehicles") as Array).size())
	print("AUDIT min_pair_gap=%.2fm (%s)" % [min_gap, min_gap_pair])
	print("AUDIT overlaps_under_3m=", overlaps, " rows=", overlap_rows)
	print("AUDIT wrong_side_hits=", wrong_side, " sideways_hits=", wrong_dir)
	for r in wrong_rows:
		print("AUDIT  ", r)
	for r in sample_rows:
		print("AUDIT", r)
	print("AUDIT end_pos=", bike.global_position)
	get_tree().quit()
