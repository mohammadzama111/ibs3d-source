class_name BikeCamera
extends Node3D




const MODES: = ["Chase Close", "Chase Far", "Rider", "Helmet", "Handlebar", "Cinematic", "Side", "Garage"]

var cam: Camera3D
var bike: PlayerBike
var mode: = 0
var smooth: = 7.0
var shake_amount: = 0.6
var collision_mask: = 1

var _current_pos: = Vector3.ZERO
var _current_look: = Vector3.ZERO
var _orbit: = 0.0
var _shake_t: = 0.0
var _impact: = 0.0
var _fov_base: = 70.0
var _visor: CanvasLayer = null
var _visor_rect: TextureRect = null


func setup(bike_node: PlayerBike, start_mode: = 0) -> void :
	bike = bike_node
	mode = clampi(start_mode, 0, MODES.size() - 1)
	cam = Camera3D.new()
	cam.name = "BikeCam"
	cam.fov = _fov_base
	cam.near = 0.08
	cam.far = 2400.0  # distant hills sit 865-1125 m from the world centre
	add_child(cam)
	_make_visor()
	_current_pos = global_position
	_apply_immediate()


func _ready() -> void :
	set_process(true)


func cycle_mode() -> int:
	mode = (mode + 1) % MODES.size()
	_apply_rider_visibility()
	return mode


func mode_name() -> String:
	return MODES[clampi(mode, 0, MODES.size() - 1)]


func set_mode(m: int) -> void :
	mode = clampi(m, 0, MODES.size() - 1)
	_apply_rider_visibility()


func _process(delta: float) -> void :
	if bike == null or cam == null:
		return
	var target: = _desired(delta)
	var look: = _look_target()
	var blend: = clampf(smooth * delta, 0.0, 1.0)
	if mode >= 2 and mode <= 4:
		blend = 1.0
	_current_pos = _current_pos.lerp(target, blend)
	_current_look = _current_look.lerp(look, clampf(blend * 1.4, 0.0, 1.0))

	if mode != 4:
		_current_pos = _avoid_walls(_current_look, _current_pos)
	global_position = _current_pos

	var spd: = bike.speed_kmh()
	_shake_t += delta * (6.0 + spd * 0.12)
	_impact = maxf(0.0, _impact - delta * 1.6)
	var amp: = shake_amount * (0.006 + minf(spd, 160.0) * 0.00022)
	amp += _impact * 0.3 * shake_amount
	var jitter: = Vector3(sin(_shake_t * 1.7), cos(_shake_t * 2.3), sin(_shake_t * 3.1)) * amp
	cam.global_position = global_position + jitter
	if _current_look.distance_to(cam.global_position) > 0.2:
		cam.look_at(_current_look, Vector3.UP)
	var fov_target: = _fov_base + clampf(spd / 160.0, 0.0, 1.0) * 16.0
	if mode == 3:
		fov_target -= 5.0
	cam.fov = lerpf(cam.fov, fov_target, clampf(delta * 2.0, 0.0, 1.0))
	if _visor:
		_visor.visible = (mode == 3)
	# the model does not exist yet when setup() runs, so the first-person hands and the rider
	# visibility were never applied until the player cycled a camera. Re-apply once it is there.
	if bike and bike.model and bike.model.fp_hands != null:
		var want_fp: = mode >= 2 and mode <= 4
		if bike.model.fp_hands.visible != want_fp:
			_apply_rider_visibility()


func _make_visor() -> void :
	# Helmet view used to show nothing of the bike at all, which reads as a floating camera.
	# A soft visor vignette plus a lower gaze keeps the cockpit in frame and makes the mode distinct.
	_visor = CanvasLayer.new()
	_visor.name = "HelmetVisor"
	_visor.layer = 0  # under the HUD (layer 1), over the 3D view
	add_child(_visor)
	var img: = Image.create(256, 144, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(144):
		for x in range(256):
			var u: = (float(x) / 255.0) * 2.0 - 1.0
			var v: = (float(y) / 143.0) * 2.0 - 1.0
			var d: = sqrt(u * u + v * v * 0.78)
			var a: = clampf((d - 0.52) / 0.60, 0.0, 1.0)
			a = a * a * 0.82
			if a > 0.003:
				img.set_pixel(x, y, Color(0.02, 0.03, 0.05, a))
	img.generate_mipmaps()
	_visor_rect = TextureRect.new()
	_visor_rect.texture = ImageTexture.create_from_image(img)
	_visor_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_visor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visor_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_visor_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_visor.add_child(_visor_rect)
	_visor.visible = false


func add_impact(strength: float) -> void :
	# a crash has to be felt in the camera, not only in the condition bar
	_impact = maxf(_impact, clampf(strength / 8.0, 0.0, 1.0))


func _apply_immediate() -> void :
	if bike == null or cam == null:
		return
	_current_pos = _desired(1.0)
	_current_look = _look_target()
	global_position = _current_pos
	cam.global_position = _current_pos
	cam.look_at(_current_look, Vector3.UP)
	_apply_rider_visibility()


func _desired(delta: float) -> Vector3:
	var b: = bike.global_transform.basis
	var origin: = bike.global_position
	var up: = Vector3.UP
	match mode:
		0:
			return origin + b * Vector3(0, 1.05, 3.15) + up * 0.35
		1:
			return origin + b * Vector3(0, 1.75, 5.6) + up * 0.5
		2:
			# rider's eye line: low enough that the bars, the tank top and the hands stay in frame
			return origin + b * Vector3(0, 1.30, 0.34)
		3:
			# inside the helmet, same eye line, told apart by the visor and the tighter fov
			return origin + b * Vector3(0, 1.36, 0.28)
		4:
			# lowest and furthest back of the three: bars fill the lower half, near geometry does not
			return origin + b * Vector3(0, 1.26, 0.68)
		5:
			_orbit += delta * 0.35
			var r: = 9.0
			return origin + Vector3(cos(_orbit) * r, 3.2 + sin(_orbit * 0.7) * 1.2, sin(_orbit) * r)
		6:
			return origin + b * Vector3(5.2, 1.9, 0.4)
		_:
			return origin + b * Vector3(2.6, 1.4, 3.4)


func _look_target() -> Vector3:
	var b: = bike.global_transform.basis
	var origin: = bike.global_position
	match mode:
		2:
			return origin + b * Vector3(0, 1.02, -8.0)
		3:
			return origin + b * Vector3(0, 1.08, -8.0)
		4:
			return origin + b * Vector3(0, 1.00, -8.0)
		5:
			return origin + Vector3(0, 1.0, 0)
		7:
			return origin + Vector3(0, 0.85, 0)
		_:
			return origin + b * Vector3(0, 1.05, -2.2)


func _avoid_walls(from: Vector3, to: Vector3) -> Vector3:
	var space: = get_world_3d().direct_space_state
	var q: = PhysicsRayQueryParameters3D.create(from, to, collision_mask)
	q.exclude = [bike.get_rid()] if bike else []
	var hit: = space.intersect_ray(q)
	if hit.is_empty():
		return to
	var p: Vector3 = hit["position"]
	return from + (p - from) * 0.82


func _apply_rider_visibility() -> void :
	if bike and bike.model:


		var fp: = mode >= 2 and mode <= 4
		bike.model.set_rider_visible( not fp)
		bike.model.set_fp_view(fp, mode == 4)
