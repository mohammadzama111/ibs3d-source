extends Node

# Measures the bike's real acceleration, braking and nitro behaviour from the
# shipped physics, on flat asphalt, with the same input path the HUD uses.
const HZ: = 60.0

var world: Node
var bike: Node

func _ready() -> void :
	world = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	for i in range(70):
		await get_tree().physics_frame
	bike = world.bike
	bike.teleport(Vector3(0, 0.7, 470), 0.0)
	world.hud.touch.throttle = 0.0
	world.hud.touch.brake = 0.0
	for i in range(20):
		await get_tree().physics_frame

	await _accel_run("throttle only", false)
	await _brake_run()
	await _accel_run("throttle + nitro", true)

	print("final fuel=%.2f condition=%.1f odometer=%.1f" % [bike.fuel, bike.condition, bike.odometer])
	get_tree().quit()


func _reset(z: float) -> void :
	bike.teleport(Vector3(0, 0.7, z), 0.0)
	world.hud.touch.throttle = 0.0
	world.hud.touch.brake = 0.0
	world.hud.touch.nitro = false
	bike.speed_mps = 0.0
	bike.nitro_charge = 1.0
	bike.gear = 1
	for i in range(20):
		await get_tree().physics_frame


func _accel_run(tag: String, use_nitro: bool) -> void :
	await _reset(470.0)
	world.hud.touch.throttle = 1.0
	world.hud.touch.nitro = use_nitro
	var ticks: = 0
	var t30: = -1.0
	var t60: = -1.0
	var t100: = -1.0
	var vmax: = 0.0
	var shift_log: = ""
	var last_gear: int = int(bike.gear)
	while ticks < int(HZ * 30.0):
		await get_tree().physics_frame
		ticks += 1
		var t: = float(ticks) / HZ
		var kmh: = absf(bike.speed_mps) * 3.6
		vmax = maxf(vmax, kmh)
		if t30 < 0.0 and kmh >= 30.0:
			t30 = t
		if t60 < 0.0 and kmh >= 60.0:
			t60 = t
		if t100 < 0.0 and kmh >= 100.0:
			t100 = t
		if bike.gear != last_gear:
			shift_log += "%s%d@%.1fs/%.0f " % ["+" if bike.gear > last_gear else "-", bike.gear, t, kmh]
			last_gear = bike.gear
	print("[%s] 0-30=%.2fs 0-60=%.2fs 0-100=%.2fs vmax30s=%.1fkm/h shifts: %s" % [tag, t30, t60, t100, vmax, shift_log])


func _brake_run() -> void :
	await _reset(470.0)
	world.hud.touch.throttle = 1.0
	var ticks: = 0
	while absf(bike.speed_mps) * 3.6 < 80.0 and ticks < int(HZ * 20.0):
		await get_tree().physics_frame
		ticks += 1
	var v0: = absf(bike.speed_mps) * 3.6
	var p0: Vector3 = bike.global_position
	world.hud.touch.throttle = 0.0
	world.hud.touch.brake = 1.0
	ticks = 0
	while absf(bike.speed_mps) > 0.6 and ticks < int(HZ * 15.0):
		await get_tree().physics_frame
		ticks += 1
	var d: float = p0.distance_to(bike.global_position)
	print("[brake] from %.1f km/h -> stop in %.2fs, %.1f m" % [v0, float(ticks) / HZ, d])
	world.hud.touch.brake = 0.0
