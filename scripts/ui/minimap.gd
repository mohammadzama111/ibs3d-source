class_name MiniMap
extends Control




var bike: PlayerBike
var circuits: Array = []
var pois: Array = []
var target: = Vector3.INF
var scale_px: = 0.55
var radius: = 84.0
var rotation_mode: = 0
var _pulse: = 0.0
var _font: Font


func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UITheme.font_semi()


func _process(delta: float) -> void :
	_pulse += delta
	queue_redraw()


func _draw() -> void :
	# the HUD column stretches every child to the same width, so centre the disc on the left edge
	# of its box instead of the middle of it, otherwise it drifts away from the panels below
	var r: = minf(radius, minf(size.x, size.y) * 0.5)
	var centre: = Vector2(r + 4.0, size.y * 0.5)
	draw_circle(centre, r, Color(0.04, 0.06, 0.09, 0.82))
	draw_arc(centre, r, 0, TAU, 48, Color(1.0, 0.54, 0.12, 0.55), 2.0, true)
	if bike == null:
		return
	var p: = bike.global_position
	var yaw: = bike.rotation.y
	var rot: = - yaw if rotation_mode == 1 else 0.0
	var to_local: = func(world: Vector3) -> Vector2:
		var d: = Vector2(world.x - p.x, world.z - p.z) * scale_px
		d = d.rotated(rot)
		return centre + d

	for c in circuits:
		var pts: PackedVector3Array = c["points"]
		if pts.size() < 2:
			continue
		var poly: = PackedVector2Array()
		for v in pts:
			var q: Vector2 = to_local.call(v)
			if q.distance_to(centre) < r * 1.05:
				poly.append(q)
		if poly.size() >= 2:
			draw_polyline(poly, Color(0.62, 0.68, 0.76, 0.55), 2.0, true)

	for poi in pois:
		var pos: Vector3 = poi.get("pos", Vector3.ZERO)
		var q2: Vector2 = to_local.call(pos)
		if q2.distance_to(centre) < r:
			draw_circle(q2, 3.0, poi.get("color", Color.WHITE))

	if target != Vector3.INF:
		var t: Vector2 = to_local.call(target)
		var dir: = (t - centre)
		if dir.length() > r - 6.0:
			dir = dir.normalized() * (r - 6.0)
			t = centre + dir
		var blink: = 0.55 + 0.45 * sin(_pulse * 4.0)
		draw_circle(t, 5.0, Color(1.0, 0.62, 0.12, blink))
		draw_arc(t, 9.0, 0, TAU, 20, Color(1.0, 0.62, 0.12, blink * 0.7), 2.0, true)

	var fwd: = Vector2(0, -1).rotated(rot)
	var right: = Vector2(1, 0).rotated(rot)
	var a: = centre + fwd * 9.0
	var b: = centre - fwd * 6.0 + right * 6.0
	var c2: = centre - fwd * 6.0 - right * 6.0
	draw_colored_polygon(PackedVector2Array([a, b, c2]), Color("#ff8a1e"))

	draw_circle(centre + Vector2(0, - r + 8).rotated(0), 3.0, Color(0.85, 0.9, 1.0, 0.8))
