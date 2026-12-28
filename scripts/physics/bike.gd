class_name PlayerBike
extends CharacterBody3D








signal crashed(impact_speed: float)
signal shifted(up: bool)
signal engine_state_changed(running: bool)
signal fuel_empty

const GRAVITY: = 9.8
const AIR_DENSITY: = 1.2
const DRAG_AREA: = 0.48
const ROLL_RESIST: = 0.018
const NITRO_ACCEL: = 5.2
const NITRO_DRAIN: = 0.28


const SURFACES: = {
	"asphalt": 1.0, "concrete": 0.94, "mud": 0.55, "sand": 0.48, 
	"grass": 0.68, "gravel": 0.72, "dirt": 0.62, 
}

var stats: Dictionary = {}
var bike_id: = "gully_100"


var in_throttle: = 0.0
var in_brake: = 0.0
var in_steer: = 0.0
var in_handbrake: = false
var in_nitro: = false


var speed_mps: = 0.0
var rpm: = 1100.0
var gear: = 1
var fuel: = 11.0
var fuel_capacity: = 11.0
var condition: = 100.0
var nitro_charge: = 1.0
var lean: = 0.0
var wheelie: = 0.0
var engine_on: = true
var lights_on: = false
var lights_manual: = false
var airborne: = false
var surface: = "asphalt"
var wet: = false
var odometer: = 0.0
var last_impact: = 0.0

var auto_gearbox: = true
var lean_rate: = 4.5

var model: BikeModel
var _shift_cooldown: = 0.0
var _surface_check: = 0.0
var _wheel_accum: = 0.0
var _engine_player: AudioStreamPlayer3D
var _wind_player: AudioStreamPlayer3D
var _horn_player: AudioStreamPlayer3D
var _skid_player: AudioStreamPlayer3D

var _max_speed_mps: = 30.0
var _mass: = 150.0
var _power_w: = 12000.0
var _brake_decel: = 9.0
var _handling: = 0.6
var _susp: = 0.5
var _gear_count: = 5
var _ground_normal: = Vector3.UP


func setup(bike: Dictionary, upgrades: Dictionary, paint: Color, wheel_style: String, sticker: = "none") -> void :
	stats = BikeDB.tuned_stats(bike, upgrades)
	bike_id = String(bike["id"])
	_max_speed_mps = float(stats["top_speed"]) / 3.6
	_mass = float(stats["weight"]) + 78.0
	_power_w = float(stats["power"]) * 735.5
	_brake_decel = 5.5 + float(stats["brake"]) * 0.085
	_handling = 0.35 + float(stats["handling"]) / 100.0 * 0.75
	_susp = float(stats["susp"]) / 100.0
	_gear_count = int(stats["gears"])
	fuel_capacity = float(stats["fuel"])
	fuel = fuel_capacity
	condition = 100.0
	gear = 1
	rpm = 1100.0

	if model:
		model.queue_free()
	model = BikeModel.create(bike, paint, wheel_style, sticker)
	add_child(model)
	_build_audio()


func _looped(src: AudioStream) -> AudioStream:
	# The sounds ship as OGG Vorbis now, not WAV. The old code cast the stream to AudioStreamWAV to
	# set a loop, which returns null for a Vorbis stream and aborted the whole _build_audio() call -
	# the engine, the wind AND the horn all came out silent. Handle both stream types by name.
	if src is AudioStreamWAV:
		var w: = (src as AudioStreamWAV).duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = int(w.get_length() * 22050.0)
		return w
	if src is AudioStreamOggVorbis:
		var o: = (src as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		o.loop = true
		return o
	return src


func _build_audio() -> void :
	_engine_player = AudioStreamPlayer3D.new()
	_engine_player.bus = "SFX"
	_engine_player.unit_size = 12.0
	_engine_player.max_distance = 90.0
	var s: = Audio.stream("engine_idle")
	if s:
		_engine_player.stream = _looped(s)
	add_child(_engine_player)

	_wind_player = AudioStreamPlayer3D.new()
	_wind_player.bus = "SFX"
	_wind_player.unit_size = 14.0
	_wind_player.max_distance = 40.0
	_wind_player.volume_db = -18.0
	var ws: = Audio.stream("wind")
	if ws:
		_wind_player.stream = _looped(ws)
	add_child(_wind_player)

	_horn_player = AudioStreamPlayer3D.new()
	_horn_player.bus = "SFX"
	_horn_player.stream = Audio.stream("horn")
	_horn_player.unit_size = 16.0
	_horn_player.volume_db = -4.0
	add_child(_horn_player)

	_skid_player = AudioStreamPlayer3D.new()
	_skid_player.bus = "SFX"
	_skid_player.stream = Audio.stream("brake")
	_skid_player.volume_db = -12.0
	add_child(_skid_player)

	if _engine_player.stream:
		_engine_player.play()
	if _wind_player.stream:
		_wind_player.play()


func _ready() -> void :
	floor_max_angle = deg_to_rad(48.0)
	floor_snap_length = 0.6
	up_direction = Vector3.UP



func _physics_process(delta: float) -> void :
	_update_ground(delta)
	_update_engine(delta)
	_update_steering(delta)
	_update_visuals(delta)
	_move(delta)
	_update_audio()


func _update_ground(delta: float) -> void :
	_surface_check -= delta
	if _surface_check <= 0.0:
		_surface_check = 0.15
		_surface_check_ray()
	_ground_normal = get_floor_normal() if is_on_floor() else Vector3.UP


func _surface_check_ray() -> void :
	var space: = get_world_3d().direct_space_state
	var from: = global_position + Vector3.UP * 0.6
	var to: = global_position + Vector3.DOWN * 1.2
	var q: = PhysicsRayQueryParameters3D.create(from, to, collision_mask)
	var hit: = space.intersect_ray(q)
	if hit.is_empty():
		airborne = not is_on_floor()
		return
	var col: Object = hit.get("collider")
	surface = "asphalt"
	if col and col.has_meta("surface"):
		surface = String(col.get_meta("surface"))
	airborne = false


func grip_factor() -> float:
	var g: float = float(SURFACES.get(surface, 0.9))
	if wet and (surface == "asphalt" or surface == "concrete"):
		g *= 0.72

	g *= lerpf(0.72, 1.0, clampf(condition / 100.0, 0.0, 1.0))
	return clampf(g, 0.25, 1.05)


func _update_engine(delta: float) -> void :
	var alive: = engine_on and fuel > 0.0 and condition > 0.0
	if not alive:
		in_throttle = 0.0

	var max_speed: = _max_speed_mps
	var v: = absf(speed_mps)

	var drive: = 0.0
	if alive and in_throttle > 0.01:
		# Engine force is power / speed, limited at crawl by a torque "bite" so the bike
		# cannot launch like a rocket. The old (0.35 + 0.65 * headroom) factor also cut
		# power as speed rose, which capped the bike ~20 km/h below its own top speed;
		# now drag alone decides where it tops out and the clamp at max_speed holds it.
		var power_force: = _power_w / maxf(v, 2.0)
		var bite: = clampf(v / 8.0, 0.55, 1.0)
		drive = power_force * in_throttle * bite
		drive = minf(drive, _mass * 7.0)
	var brake_force: = 0.0
	if in_brake > 0.01:
		var g: = grip_factor()
		brake_force = _brake_decel * in_brake * lerpf(0.55, 1.0, g)
	if in_handbrake:
		brake_force += _brake_decel * 0.8

	var accel: = drive / _mass
	accel -= brake_force

	accel -= (0.5 * AIR_DENSITY * DRAG_AREA * v * v) / _mass
	accel -= ROLL_RESIST * GRAVITY

	if is_on_floor():
		var fwd: = - global_transform.basis.z
		var slope: = clampf(fwd.dot(_ground_normal), -1.0, 1.0)
		accel -= GRAVITY * slope * 0.9

	if in_nitro and nitro_charge > 0.02 and alive and in_throttle > 0.1:
		accel += NITRO_ACCEL * (0.5 + 0.5 * clampf(1.0 - v / max_speed, 0.0, 1.0))
		nitro_charge = maxf(0.0, nitro_charge - NITRO_DRAIN * delta)
	else:
		nitro_charge = minf(1.0, nitro_charge + 0.06 * delta)

	speed_mps += accel * delta
	if speed_mps < 0.0 and in_brake <= 0.01:
		speed_mps = minf(0.0, speed_mps + 2.0 * delta)
	speed_mps = clampf(speed_mps, -3.0, max_speed * 1.05)
	if absf(speed_mps) < 0.05 and in_throttle <= 0.01:
		speed_mps = 0.0

	_update_gearbox(delta, alive)
	_update_fuel(delta, alive)


func _update_gearbox(delta: float, alive: bool) -> void :
	_shift_cooldown = maxf(0.0, _shift_cooldown - delta)
	var v: = absf(speed_mps)
	var top: = _max_speed_mps

	var slice: = top / float(_gear_count)
	var base: = (gear - 1) * slice
	var rpm_norm: = clampf((v - base) / maxf(slice, 0.1), 0.0, 1.0)
	if v < 1.0:
		rpm_norm = clampf(in_throttle * 0.35, 0.0, 0.35)
	rpm = lerpf(1100.0, 9200.0, rpm_norm) if alive else maxf(0.0, rpm - 3000.0 * delta)
	if not alive:
		return
	if auto_gearbox and _shift_cooldown <= 0.0:
		if rpm > 8300.0 and gear < _gear_count:
			shift_up()
		elif rpm < 2600.0 and gear > 1 and v < base - slice * 0.35:
			shift_down()


func shift_up() -> void :
	if gear < _gear_count:
		gear += 1
		_shift_cooldown = 0.25
		Audio.play("shift", -8.0, 1.0 + 0.05 * gear)
		shifted.emit(true)


func shift_down() -> void :
	if gear > 1:
		gear -= 1
		_shift_cooldown = 0.25
		Audio.play("shift", -10.0, 0.9)
		shifted.emit(false)


func _update_fuel(delta: float, alive: bool) -> void :
	if not alive:
		return
	var load: = 0.12 + in_throttle * (0.35 + rpm / 9200.0 * 0.55)
	fuel = maxf(0.0, fuel - load * delta * (0.02 + float(stats.get("power", 10.0)) * 0.0016))
	if fuel <= 0.0:
		fuel = 0.0
		engine_on = false
		fuel_empty.emit()
		engine_state_changed.emit(false)


func _update_steering(delta: float) -> void :
	var v: = absf(speed_mps)
	var grip: = grip_factor()

	var speed_factor: = lerpf(1.0, 0.28, clampf(v / maxf(_max_speed_mps, 1.0), 0.0, 1.0))
	var yaw_rate: = in_steer * 2.1 * speed_factor * (0.45 + _handling) * grip
	if v < 0.4:
		yaw_rate *= 0.15
	rotate_y( - yaw_rate * delta)


	var target_lean: = 0.0
	if v > 1.0:
		target_lean = clampf(atan((yaw_rate * v) / GRAVITY), -0.85, 0.85) * signf( - in_steer)
		if in_steer == 0.0:
			target_lean = 0.0
	lean = lerpf(lean, target_lean, clampf(lean_rate * delta, 0.0, 1.0))


	var wheelie_target: = 0.0
	if in_throttle > 0.75 and v < 14.0 and engine_on and fuel > 0.0:
		wheelie_target = clampf(0.28 - v * 0.012, 0.0, 0.28)
	wheelie = lerpf(wheelie, wheelie_target, clampf(3.0 * delta, 0.0, 1.0))


func _update_visuals(delta: float) -> void :
	if model == null:
		return
	model.set_lean(lean)
	model.set_pitch(wheelie)
	var steer_visual: = in_steer * 0.42 * lerpf(1.0, 0.35, clampf(absf(speed_mps) / 25.0, 0.0, 1.0))
	model.set_steer(steer_visual)
	_wheel_accum += speed_mps * delta
	model.spin_wheels(speed_mps * delta)
	if absf(_wheel_accum) > 0.05:
		odometer += absf(_wheel_accum)
		_wheel_accum = 0.0


func _move(delta: float) -> void :
	var fwd: = - global_transform.basis.z
	var horiz: = Vector3(fwd.x, 0.0, fwd.z).normalized()
	var target: = horiz * speed_mps
	if is_on_floor():
		velocity.y = -2.0
	else:
		velocity.y -= GRAVITY * delta
	velocity.x = target.x
	velocity.z = target.z



	var intended: = Vector3(velocity.x, 0.0, velocity.z)
	move_and_slide()
	var actual: = Vector3(velocity.x, 0.0, velocity.z)
	_handle_collisions(intended, actual)
	if is_on_floor() and airborne:
		airborne = false


func _handle_collisions(intended: Vector3, actual: Vector3) -> void :
	var hits: = get_slide_collision_count()
	if hits == 0:
		return
	var dir: = intended.normalized()
	var worst: = 0.0
	for i in range(hits):
		var c: = get_slide_collision(i)
		if c:
			var into: = - c.get_normal().dot(dir)
			if into > 0.0:
				worst = maxf(worst, into * intended.length())
	var loss: = intended.length() - actual.length()
	worst = maxf(worst, loss)
	if worst > 4.0:
		var impact: = maxf(worst, loss)
		speed_mps *= 0.25
		damage(impact * 2.2)
		last_impact = impact
		if impact > 5.0:
			Audio.play("crash", -4.0, 1.0)
			crashed.emit(impact)


func damage(amount: float) -> void :
	if amount <= 0.0:
		return
	condition = clampf(condition - amount, 0.0, 100.0)
	if condition <= 0.0 and engine_on:
		engine_on = false
		engine_state_changed.emit(false)


func repair() -> void :
	condition = 100.0
	if fuel <= 0.0:
		fuel = fuel_capacity
	engine_on = true
	engine_state_changed.emit(true)


func refuel(amount: = -1.0) -> void :
	fuel = fuel_capacity if amount < 0.0 else minf(fuel_capacity, fuel + amount)


func toggle_engine() -> void :
	if fuel <= 0.0 or condition <= 0.0:
		engine_on = false
		engine_state_changed.emit(false)
		return
	engine_on = not engine_on
	engine_state_changed.emit(engine_on)


func horn() -> void :
	if _horn_player and _horn_player.stream:
		_horn_player.play()


func _update_audio() -> void :
	if _engine_player == null:
		return
	if engine_on and fuel > 0.0:
		var t: = clampf((rpm - 900.0) / 8300.0, 0.0, 1.0)
		_engine_player.pitch_scale = 0.62 + t * 1.25
		_engine_player.volume_db = lerpf(-16.0, -5.0, clampf(in_throttle * 0.7 + t * 0.5, 0.0, 1.0))
	else:
		_engine_player.volume_db = -60.0
	if _wind_player:
		var sp: = clampf(absf(speed_mps) / 45.0, 0.0, 1.0)
		_wind_player.volume_db = lerpf(-34.0, -8.0, sp)
		_wind_player.pitch_scale = 0.7 + sp * 0.8
	if _skid_player:
		if in_brake > 0.6 and absf(speed_mps) > 6.0 and grip_factor() < 0.9:
			if not _skid_player.playing:
				_skid_player.play()
			_skid_player.volume_db = -14.0
		else:
			_skid_player.volume_db = -40.0



func set_lights(on: bool, manual: = false) -> void :
	# one owner for the headlight: the clock suggests, the rider decides
	if manual:
		lights_manual = true
	lights_on = on
	if model:
		model.set_lights(on)


func auto_lights(night: bool) -> void :
	if not lights_manual:
		set_lights(night)


func speed_kmh() -> float:
	return absf(speed_mps) * 3.6


func rpm_norm() -> float:
	return clampf((rpm - 900.0) / 8300.0, 0.0, 1.0)


func fuel_norm() -> float:
	return clampf(fuel / maxf(fuel_capacity, 0.1), 0.0, 1.0)


func condition_norm() -> float:
	return clampf(condition / 100.0, 0.0, 1.0)


func is_moving() -> bool:
	return absf(speed_mps) > 0.2


func teleport(pos: Vector3, yaw: = 0.0) -> void :
	global_position = pos + Vector3.UP * 0.4
	rotation = Vector3(0, yaw, 0)
	velocity = Vector3.ZERO
	speed_mps = 0.0
	lean = 0.0
	wheelie = 0.0
	if model:
		model.set_lean(0.0)
		model.set_pitch(0.0)


func reset_upright() -> void :
	teleport(global_position, rotation.y)
