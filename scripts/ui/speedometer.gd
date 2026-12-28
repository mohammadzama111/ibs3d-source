class_name Speedometer
extends Control



var bike: PlayerBike
var max_kmh: = 180.0
var _needle: = 0.0
var _font_big: Font
var _font_small: Font


func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font_big = UITheme.font_bold()
	_font_small = UITheme.font_semi()


func _process(delta: float) -> void :
	if bike:
		_needle = lerpf(_needle, bike.speed_kmh(), clampf(delta * 8.0, 0.0, 1.0))
	queue_redraw()


func _draw() -> void :
	var centre: = size * 0.5
	var r: = minf(size.x, size.y) * 0.46
	var start: = deg_to_rad(140.0)
	var end: = deg_to_rad(400.0)
	var span: = end - start

	draw_circle(centre, r, Color(0.03, 0.05, 0.08, 0.72))
	draw_arc(centre, r, start, end, 64, Color(0.35, 0.42, 0.52, 0.8), 5.0, true)
	var frac: = clampf(_needle / max_kmh, 0.0, 1.0)
	draw_arc(centre, r, start, start + span * frac, 64, Color("#ff8a1e"), 7.0, true)

	if bike:
		var rr: = r - 14.0
		draw_arc(centre, rr, start, end, 64, Color(0.25, 0.3, 0.38, 0.7), 4.0, true)
		var rpm_col: = Color("#37d67a")
		if bike.rpm_norm() > 0.82:
			rpm_col = Color("#ff4d4d")
		elif bike.rpm_norm() > 0.65:
			rpm_col = Color("#ffd166")
		draw_arc(centre, rr, start, start + span * bike.rpm_norm(), 64, rpm_col, 4.0, true)

	for i in range(10):
		var a: = start + span * (float(i) / 9.0)
		var p0: = centre + Vector2(cos(a), sin(a)) * (r - 12.0)
		var p1: = centre + Vector2(cos(a), sin(a)) * (r - 2.0)
		draw_line(p0, p1, Color(0.7, 0.76, 0.84, 0.8), 2.0, true)

	var na: = start + span * frac
	var tip: = centre + Vector2(cos(na), sin(na)) * (r - 18.0)
	draw_line(centre, tip, Color("#ffffff"), 3.0, true)
	draw_circle(centre, 5.0, Color("#ff8a1e"))

	if _font_big:
		var txt: = "%d" % int(round(_needle))
		var fs: = int(r * 0.42)
		var w: = _font_big.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(_font_big, centre + Vector2( - w.x * 0.5, r * 0.34), txt, 
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		var unit: = "km/h"
		var ufs: = int(r * 0.18)
		var uw: = _font_small.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, ufs)
		draw_string(_font_small, centre + Vector2( - uw.x * 0.5, r * 0.52), unit, 
			HORIZONTAL_ALIGNMENT_LEFT, -1, ufs, UITheme.TEXT_DIM)
	if bike and _font_big:
		var g: = "N" if bike.gear == 0 else str(bike.gear)
		var gfs: = int(r * 0.3)
		draw_string(_font_big, centre + Vector2( - gfs * 0.3, - r * 0.12), g, 
			HORIZONTAL_ALIGNMENT_LEFT, -1, gfs, UITheme.ACCENT)
