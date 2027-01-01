class_name DayNightCycle
extends Node




signal hour_changed(hours: float)

var hours: = 10.0
# DAY LENGTH (parent, 1 Jan): one real minute per game hour meant a whole day in 24 minutes - arcade,
# not real. 180 s per hour makes a day 72 real minutes, and a ride that starts at 10:00 reaches the
# long-shadow afternoon on its own. Nothing else reads this value: it only scales the clock.
var hour_seconds: = 180.0
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var env: Environment
var sky_material: ProceduralSkyMaterial
var street_light_energy: = 1.0

var _last_hour: = -1.0


func setup(sun_light: DirectionalLight3D, env_node: Environment, sky_mat: ProceduralSkyMaterial) -> void :
	sun = sun_light
	env = env_node
	sky_material = sky_mat
	_apply()


func _process(delta: float) -> void :
	hours = fposmod(hours + delta / maxf(hour_seconds, 1.0), 24.0)
	_apply()
	if int(hours) != int(_last_hour):
		_last_hour = hours
		hour_changed.emit(hours)


func time_string() -> String:
	var h: = int(hours)
	var m: = int((hours - float(h)) * 60.0)
	return "%02d:%02d" % [h, m]


func is_night() -> bool:
	return hours < 6.0 or hours > 18.6


func daylight() -> float:
	# the day used to collapse at 18:00 sharp - a render at 17:20 was already night-dark on the
	# street. The sun now runs about 05:40 to 19:00, which is close to the real thing in north India.
	var elev: = sin((hours - 5.6) / 13.2 * PI)
	return clampf(elev * 1.55, 0.0, 1.0)


func _apply() -> void :
	if sun == null:
		return
	var elev_deg: = sin((hours - 5.6) / 13.2 * PI) * 78.0
	var azimuth: = (hours / 24.0) * 360.0 - 90.0
	sun.rotation_degrees = Vector3( - elev_deg, azimuth, 0.0)
	var day: = daylight()
	var dawn_dusk: = clampf(1.0 - absf(day - 0.25) * 3.2, 0.0, 1.0)
	sun.light_energy = maxf(0.0, day) * 1.25
	sun.light_color = Color("#ffe6c4").lerp(Color("#fff5e8"), day).lerp(Color("#ffb27a"), dawn_dusk * 0.8)
	sun.visible = day > 0.01

	if moon == null:
		moon = DirectionalLight3D.new()
		moon.name = "Moon"
		moon.shadow_enabled = false
		moon.light_color = Color("#9fb8ff")
		# a second light with SKY_MODE_LIGHT_AND_SKY makes the procedural sky draw a second
		# disc; in daylight that disc shows up as a dark blob above the horizon
		moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		add_child(moon)
	moon.rotation_degrees = Vector3( - (90.0 - elev_deg), azimuth + 180.0, 0.0)
	moon.light_energy = clampf((0.35 - day) * 1.0, 0.0, 0.42)

	if env:
		# 0.11 at night made the whole city a black hole between the street lamps; the sky keeps a
		# little light in it, and so must the ground
		env.ambient_light_energy = lerpf(0.19, 0.34, day)
		env.ambient_light_color = Color("#3a4a66").lerp(Color("#c9d8e8"), day)
		if env.fog_enabled:
			env.fog_light_color = Color("#0b1220").lerp(Color("#8fa4b8"), day)
	if sky_material:
		var night_top: = Color("#050a16")
		var day_top: = Color("#1e4f8f")
		var night_hor: = Color("#0d1626")
		# Measured: the "pale blue-white band" in the bike-eye frame was exactly this colour
		# (#b7c9d8 -> pixel 186,201,216). A sky whose horizon is paler than its zenith by that much,
		# with the default curve, reads as a flat plane above the barrier, not as sky. Deeper and
		# slightly more saturated, and the gradient is compressed by sky_curve in world_builder.
		var day_hor: = Color("#9fb8cd")
		sky_material.sky_top_color = night_top.lerp(day_top, day)
		sky_material.sky_horizon_color = night_hor.lerp(day_hor, day)
		sky_material.ground_horizon_color = Color("#0a0f18").lerp(Color("#8a8377"), day)
		sky_material.ground_bottom_color = Color("#05070a").lerp(Color("#2a2a26"), day)
	street_light_energy = clampf(1.0 - day * 1.6, 0.0, 1.0)
