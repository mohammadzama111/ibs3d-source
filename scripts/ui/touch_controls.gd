class_name TouchControls
extends Control






signal action(id: String)
signal steer_changed(value: float)
signal throttle_changed(value: float)
signal brake_changed(value: float)

var bike: PlayerBike
var button_scale: = 1.0
var opacity: = 0.75
var left_handed: = false
var steer_mode: = 0
var tilt_value: = 0.0

var steer: = 0.0
var throttle: = 0.0
var brake: = 0.0
var nitro: = false

var _buttons: Array = []
var _touches: Dictionary = {}
var _joy_index: = -1
var _joy_origin: = Vector2.ZERO
var _joy_pos: = Vector2.ZERO
var _joy_active: = false
var _pressed: Dictionary = {}
var _font: Font
var _safe: = Rect2()
## Height at the top of the screen that belongs to another HUD element (the money label).
## The utility column starts below it so the two can never sit on top of each other.
var top_reserved: = 0.0


func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UITheme.font_bold()
	_layout()
	resized.connect(_layout)


func setup(bike_node: PlayerBike) -> void :
	bike = bike_node


func apply_settings() -> void :
	button_scale = float(GameState.get_setting("button_scale"))
	opacity = float(GameState.get_setting("button_opacity"))
	left_handed = bool(GameState.get_setting("left_handed"))
	steer_mode = int(GameState.get_setting("steer_mode"))
	_layout()
	queue_redraw()


func _layout() -> void :
	if size.x < 2.0 or size.y < 2.0:
		return
	_safe = UITheme.safe_rect(size)
	# Every button is placed from the safe rect and from the size of the button next to it, never
	# from a hand-picked pixel offset. The old layout used fixed offsets, so at 720 px tall the
	# right column ran into GAS and N2O sat on top of RST. Now the column is derived from the
	# cluster below it, and if the whole pad still does not fit, everything shrinks together.
	var s: = button_scale
	var defs: = _defs_for(_safe, s)
	var guard: = 0
	while not _fits(defs, _safe) and guard < 14:
		guard += 1
		s *= 0.94
		defs = _defs_for(_safe, s)
	_buttons = defs
	if OS.get_environment("IBS_HUDLAYOUT") == "1":
		_dump_layout(s)
	queue_redraw()


func _defs_for(sr: Rect2, s: float) -> Array:
	var gap: = 9.0 * s
	# 40 px clear of the screen edge: a phone's rounded corner is about that radius, and a button
	# closer than that gets clipped by the corner even though the desktop render looks fine.
	var edge: = 40.0 * s
	var r_gas: = 66.0 * s
	var r_brake: = 54.0 * s
	var r_nitro: = 40.0 * s
	var r_horn: = 34.0 * s
	var r_util: = 27.0 * s
	var r_steer: = 46.0 * s
	var defs: Array = []

	# right hand column: eight utility buttons, stacked from the safe rect top downwards
	var ids: = ["camera", "lights", "gear_up", "gear_down", "map", "engine", "reset", "pause"]
	var labels: = {"camera": "CAM", "lights": "LIGHT", "gear_up": "G+", "gear_down": "G-", 
		"map": "MAP", "engine": "ENG", "reset": "RST", "pause": "II"}
	var n: = ids.size()
	# the driving cluster below takes this much height, so the column may only use the rest
	var cluster_top: = sr.end.y - 2.0 * r_gas - gap - 2.0 * r_nitro - gap
	var room: = cluster_top - gap - sr.position.y - edge - top_reserved
	if n > 1:
		var fit: = (room - float(n - 1) * gap) / (2.0 * float(n))
		r_util = clampf(minf(r_util, fit), 11.0 * s, r_util)
	var step: = 2.0 * r_util + gap
	var ux: = sr.end.x - r_util - edge
	var uy: = sr.position.y + r_util + edge + top_reserved
	for i in range(n):
		defs.append({"id": ids[i], "label": String(labels[ids[i]]), "r": r_util, 
			"pos": Vector2(ux, uy + float(i) * step), "color": Color("#8a95a6")})

	# driving cluster in the bottom right corner: GAS sits in the corner, BRAKE to its left,
	# N2O directly above GAS, HORN to the left of N2O
	var gas: = Vector2(sr.end.x - r_gas - edge, sr.end.y - r_gas - edge)
	var nitro_c: = Vector2(gas.x, gas.y - r_gas - gap - r_nitro)
	defs.append({"id": "throttle", "label": "GAS", "r": r_gas, "pos": gas, "color": Color("#37d67a")})
	defs.append({"id": "brake", "label": "BRAKE", "r": r_brake, 
		"pos": Vector2(gas.x - r_gas - gap - r_brake, gas.y), "color": Color("#ff4d4d")})
	defs.append({"id": "nitro", "label": "N2O", "r": r_nitro, "pos": nitro_c, "color": Color("#00d1b2")})
	defs.append({"id": "horn", "label": "HORN", "r": r_horn, 
		"pos": Vector2(nitro_c.x - r_nitro - gap - r_horn, nitro_c.y), "color": Color("#ffd166")})

	# steering arrows in the bottom left corner
	var lx: = sr.position.x + r_steer + edge
	var ly: = sr.end.y - r_steer - edge
	defs.append({"id": "left", "label": "<", "r": r_steer, "pos": Vector2(lx, ly), "color": Color("#4aa3ff")})
	defs.append({"id": "right", "label": ">", "r": r_steer, 
		"pos": Vector2(lx + 2.0 * r_steer + gap, ly), "color": Color("#4aa3ff")})

	if left_handed:
		var cx: = sr.position.x + sr.size.x * 0.5
		for d in defs:
			var p2: Vector2 = d["pos"]
			d["pos"] = Vector2(2.0 * cx - p2.x, p2.y)
	return defs


func _fits(defs: Array, sr: Rect2) -> bool:
	for i in range(defs.size()):
		var a1: Dictionary = defs[i]
		var c: Vector2 = a1["pos"]
		var r: float = float(a1["r"])
		if c.x - r < sr.position.x - 0.5 or c.y - r < sr.position.y - 0.5:
			return false
		if c.x + r > sr.end.x + 0.5 or c.y + r > sr.end.y + 0.5:
			return false
		for j in range(i + 1, defs.size()):
			var b1: Dictionary = defs[j]
			var d: float = c.distance_to(b1["pos"] as Vector2)
			if d < r + float(b1["r"]) - 0.5:
				return false
	return true


func _dump_layout(s: float) -> void:
	print("HUDLAYOUT size=", size, " safe=", _safe, " scale=", snappedf(s, 0.001), " fits=", _fits(_buttons, _safe))
	for b in _buttons:
		var c: Vector2 = b["pos"]
		var r: float = float(b["r"])
		print("  ", String(b["id"]), " c=(", snappedf(c.x, 0.1), ",", snappedf(c.y, 0.1), ") r=", snappedf(r, 0.1), 
			" box=[", snappedf(c.x - r, 0.1), ",", snappedf(c.y - r, 0.1), " .. ", snappedf(c.x + r, 0.1), ",", snappedf(c.y + r, 0.1), "]")


func button_center(b: Dictionary) -> Vector2:
	return b["pos"]


func _draw() -> void :
	for b in _buttons:
		var id: = String(b["id"])
		var c: Vector2 = b["pos"]
		var r: float = b["r"]
		var col: Color = b["color"]
		var pressed: = _pressed.has(id)
		var alpha: = opacity * (1.0 if pressed else 0.72)
		draw_circle(c, r, Color(col.r, col.g, col.b, alpha * 0.5))
		draw_arc(c, r, 0, TAU, 40, Color(col.r, col.g, col.b, minf(1.0, alpha + 0.2)), 2.5 * button_scale, true)
		if _font:
			var label: = String(b["label"])
			var is_util: = float(b["r"]) < 30.0 * button_scale
			var fs: = int((15.0 if is_util else 20.0) * button_scale)
			var tw: = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			draw_string(_font, c - Vector2(tw.x * 0.5, - tw.y * 0.32), label, 
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, minf(1.0, alpha + 0.3)))

	if steer_mode == 1:
		var base: = _joy_center()
		draw_circle(base, 78.0 * button_scale, Color(0.2, 0.3, 0.45, 0.35))
		draw_arc(base, 78.0 * button_scale, 0, TAU, 40, Color(0.6, 0.75, 0.95, 0.5), 2.0, true)
		var knob: = base + Vector2(steer * 60.0 * button_scale, 0)
		draw_circle(knob, 30.0 * button_scale, Color(0.65, 0.8, 1.0, 0.65))


func _joy_center() -> Vector2:
	var x: = 120.0 * button_scale
	if left_handed:
		x = size.x - x
	return Vector2(x, size.y - 150.0 * button_scale)


func _hit(pos: Vector2) -> String:
	for b in _buttons:
		var c: Vector2 = b["pos"]
		var r: float = float(b["r"]) * 1.12
		if pos.distance_to(c) <= r:
			return String(b["id"])
	return ""


func _input(event: InputEvent) -> void :
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var t: = event as InputEventScreenTouch
		if t.pressed:
			_begin(t.index, t.position)
		else:
			_end(t.index)
	elif event is InputEventScreenDrag:
		var d: = event as InputEventScreenDrag
		_drag(d.index, d.position)
	elif event is InputEventMouseButton:
		var mb: = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_begin(-1, mb.position)
			else:
				_end(-1)
	elif event is InputEventMouseMotion and _touches.has(-1):
		var mm: = event as InputEventMouseMotion
		_drag(-1, mm.position)


func _begin(index: int, pos: Vector2) -> void :
	if steer_mode == 1 and _joy_index == -1 and pos.x < size.x * 0.45:
		_joy_index = index
		_joy_origin = _joy_center()
		_joy_active = true
		_drag(index, pos)
		return
	var id: = _hit(pos)
	if id == "":
		return
	_touches[index] = id
	_pressed[id] = true
	match id:
		"throttle":
			throttle = 1.0
		"brake":
			brake = 1.0
		"nitro":
			nitro = true
		"left":
			pass
		"right":
			pass
		_:
			action.emit(id)
	queue_redraw()


func _drag(index: int, pos: Vector2) -> void :
	if index == _joy_index:
		var dx: = clampf((pos.x - _joy_origin.x) / (60.0 * button_scale), -1.0, 1.0)
		steer = dx
		steer_changed.emit(steer)
		queue_redraw()
		return
	if not _touches.has(index):
		return
	var id: String = _touches[index]

	if _hit(pos) != id:
		_end(index)


func _end(index: int) -> void :
	if index == _joy_index:
		_joy_index = -1
		_joy_active = false
		steer = 0.0
		steer_changed.emit(steer)
		queue_redraw()
		return
	if not _touches.has(index):
		return
	var id: String = _touches[index]
	_touches.erase(index)
	_pressed.erase(id)
	match id:
		"throttle":
			throttle = 0.0
		"brake":
			brake = 0.0
		"nitro":
			nitro = false
	queue_redraw()


func _process(delta: float) -> void :

	var target_steer: = 0.0
	if _pressed.has("left"):
		target_steer -= 1.0
	if _pressed.has("right"):
		target_steer += 1.0
	if steer_mode == 2:
		target_steer = tilt_value
	if steer_mode != 1:
		steer = move_toward(steer, target_steer, delta * 4.5)
		steer_changed.emit(steer)

	if Input.is_action_pressed("throttle"):
		throttle = 1.0
	if Input.is_action_pressed("brake"):
		brake = 1.0
	if Input.is_action_pressed("steer_left"):
		steer = move_toward(steer, -1.0, delta * 5.0)
		steer_changed.emit(steer)
	if Input.is_action_pressed("steer_right"):
		steer = move_toward(steer, 1.0, delta * 5.0)
		steer_changed.emit(steer)
	throttle_changed.emit(throttle)
	brake_changed.emit(brake)


func set_tilt(value: float) -> void :
	tilt_value = clampf(value, -1.0, 1.0)


func press(id: String) -> void :

	_pressed[id] = true
	action.emit(id)
	queue_redraw()


func release(id: String) -> void :
	_pressed.erase(id)
	queue_redraw()
