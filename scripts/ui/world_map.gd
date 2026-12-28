class_name WorldMap
extends Control




signal closed

var bike: PlayerBike
var circuits: Array = []
var zoom: = 0.3
var centre: = Vector2(0, -200)
var _dragging: = false
var _last_mouse: = Vector2.ZERO
var _font: Font


func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UITheme.build_theme()
	_font = UITheme.font_semi()
	_build_controls()


func _build_controls() -> void :
	var close: = Button.new()
	close.text = "CLOSE MAP"
	close.position = Vector2(24, 24)
	close.custom_minimum_size = Vector2(180, 52)
	close.pressed.connect( func(): closed.emit())
	add_child(close)
	var zin: = Button.new()
	zin.text = "+"
	zin.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	zin.position = Vector2(-150, -110)
	zin.custom_minimum_size = Vector2(56, 56)
	zin.pressed.connect( func(): zoom = clampf(zoom * 1.3, 0.08, 1.6);queue_redraw())
	add_child(zin)
	var zout: = Button.new()
	zout.text = "-"
	zout.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	zout.position = Vector2(-80, -110)
	zout.custom_minimum_size = Vector2(56, 56)
	zout.pressed.connect( func(): zoom = clampf(zoom / 1.3, 0.08, 1.6);queue_redraw())
	add_child(zout)


func _to_screen(world: Vector3) -> Vector2:
	var p: = Vector2(world.x, world.z) - centre
	return size * 0.5 + p * zoom


func _draw() -> void :
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.06, 0.96))

	var g: = 200.0 * zoom
	if g > 6.0:
		var x: = fposmod(size.x * 0.5 - centre.x * zoom, g)
		while x < size.x:
			draw_line(Vector2(x, 0), Vector2(x, size.y), Color(1, 1, 1, 0.04), 1.0)
			x += g
		var y: = fposmod(size.y * 0.5 - centre.y * zoom, g)
		while y < size.y:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.04), 1.0)
			y += g

	for z in WorldLayout.zones():
		var r: Rect2 = z["rect"]
		var p0: = _to_screen(Vector3(r.position.x, 0, r.position.y))
		var p1: = _to_screen(Vector3(r.position.x + r.size.x, 0, r.position.y + r.size.y))
		var col: Color = z["color"]
		draw_rect(Rect2(p0, p1 - p0), Color(col.r, col.g, col.b, 0.08))
		draw_rect(Rect2(p0, p1 - p0), Color(col.r, col.g, col.b, 0.35), false, 1.5)
		if _font:
			draw_string(_font, p0 + Vector2(6, 20), String(z["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)

	for road in WorldLayout.roads():
		var pts: PackedVector3Array = road["points"]
		var poly: = PackedVector2Array()
		for v in pts:
			poly.append(_to_screen(v))
		if poly.size() >= 2:
			var w: = maxf(1.0, float(road["width"]) * zoom * 0.7)
			draw_polyline(poly, Color(0.65, 0.72, 0.82, 0.75), w, true)

	for poi in WorldLayout.pois():
		var p: = _to_screen(poi["pos"])
		draw_circle(p, 5.0, poi["color"])
		if _font:
			draw_string(_font, p + Vector2(8, 5), String(poi["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.TEXT_DIM)

	if bike:
		var pp: = _to_screen(bike.global_position)
		var fwd: = Vector2(0, -1).rotated( - bike.rotation.y)
		draw_circle(pp, 7.0, UITheme.ACCENT)
		draw_line(pp, pp + fwd * 18.0, UITheme.ACCENT, 3.0)


func _gui_input(event: InputEvent) -> void :
	if event is InputEventScreenDrag:
		var d: = event as InputEventScreenDrag
		centre -= d.relative / zoom
		queue_redraw()
	elif event is InputEventMouseButton:
		var mb: = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_last_mouse = mb.position
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = clampf(zoom * 1.15, 0.08, 1.6)
			queue_redraw()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom / 1.15, 0.08, 1.6)
			queue_redraw()
	elif event is InputEventMouseMotion and _dragging:
		var mm: = event as InputEventMouseMotion
		centre -= mm.relative / zoom
		_last_mouse = mm.position
		queue_redraw()
