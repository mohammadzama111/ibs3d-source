extends Node
# read-only: do two building footprints intersect? Two buildings in the same place read as one
# facade with a pale sheet laid over it, which is what the review zoom showed.
# godot --path . --headless scenes/bldoverlap.tscn   (no renderer needed: this is pure maths)

func _ready() -> void :
	GameState.set_setting("quality", 1)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while not bool(world.get("_world_ready")) and guard < 4000:
		guard += 1
		await get_tree().process_frame
	var boxes: Array = world.builder._bld_boxes
	var hits: = 0
	var worst: = 0.0
	var near_miss: = 0
	for i in range(boxes.size()):
		for j in range(i + 1, boxes.size()):
			var a: Array = boxes[i]
			var b: Array = boxes[j]
			var dx: float = absf(a[0].x - b[0].x) - (float(a[1]) + float(b[1])) * 0.5
			var dz: float = absf(a[0].z - b[0].z) - (float(a[1]) + float(b[1])) * 0.5
			if dx < - 0.05 and dz < - 0.05:
				hits += 1
				worst = maxf(worst, minf( - dx, - dz))
				if hits <= 6:
					print("BLDOVERLAP %s@(%.1f,%.1f) x %s@(%.1f,%.1f) ox=%.2f oz=%.2f" % [
						String(a[3]).get_file(), a[0].x, a[0].z, String(b[3]).get_file(), b[0].x, b[0].z, - dx, - dz])
			elif dx < 0.6 and dz < 0.6:
				near_miss += 1
				if near_miss <= 6:
					print("BLDTOUCH %s@(%.1f,%.1f) x %s@(%.1f,%.1f) gap_x=%.2f gap_z=%.2f" % [
						String(a[3]).get_file(), a[0].x, a[0].z, String(b[3]).get_file(), b[0].x, b[0].z, dx, dz])
	print("BLDBOX buildings=%d overlapping_pairs=%d worst_overlap=%.2f near_miss=%d ready=%s" % [
		boxes.size(), hits, worst, near_miss, bool(world.get("_world_ready"))])
	get_tree().quit()
