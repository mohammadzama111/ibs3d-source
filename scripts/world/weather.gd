class_name WeatherSystem
extends Node3D




signal weather_changed(state: String)

const STATES: = ["clear", "cloudy", "rain", "storm", "fog", "haze"]

var state: = "clear"
var next_state: = "clear"
var blend: = 1.0
var change_interval: = 95.0
var time_to_change: = 95.0
var wet: = false

var rain_particles: CPUParticles3D
var fog_density_base: = 0.0034
var env: Environment
var bike: PlayerBike
var player: Node3D
var road_materials: Array[Material] = []

var _target_fog: = 0.0018
var _target_energy: = 1.0
var _rain_amount: = 0.0
var _rng: = RandomNumberGenerator.new()


func setup(environment: Environment, follow: Node3D, quality: Dictionary) -> void :
	env = environment
	player = follow
	fog_density_base = float(quality.get("fog_density", 0.0034))
	_rng.seed = 4242
	_build_rain(int(quality.get("rain", 400)))
	_pick_next(true)


func _build_rain(count: int) -> void :
	rain_particles = CPUParticles3D.new()
	rain_particles.name = "Rain"
	rain_particles.amount = clampi(count, 60, 900)
	rain_particles.lifetime = 1.1
	rain_particles.preprocess = 0.5
	rain_particles.emitting = false
	rain_particles.local_coords = false
	rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_particles.emission_box_extents = Vector3(26, 1, 26)
	rain_particles.direction = Vector3(0.12, -1, 0.05)
	rain_particles.spread = 4.0
	rain_particles.gravity = Vector3(0, -22, 0)
	rain_particles.initial_velocity_min = 16.0
	rain_particles.initial_velocity_max = 24.0
	rain_particles.scale_amount_min = 0.6
	rain_particles.scale_amount_max = 1.4
	var mesh: = BoxMesh.new()
	mesh.size = Vector3(0.03, 0.55, 0.03)
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.82, 0.95, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	rain_particles.mesh = mesh
	add_child(rain_particles)


func _pick_next(force: = false) -> void :
	var choices: = ["clear", "clear", "cloudy", "rain", "fog", "haze"]
	next_state = choices[_rng.randi() % choices.size()]
	if force:
		state = next_state
		blend = 1.0
	time_to_change = change_interval * _rng.randf_range(0.7, 1.3)
	_apply_state(next_state)
	weather_changed.emit(next_state)


func _apply_state(s: String) -> void :
	match s:
		"clear":
			_target_fog = fog_density_base * 0.6
			_target_energy = 1.0
			_rain_amount = 0.0
			wet = false
		"cloudy":
			_target_fog = fog_density_base * 0.9
			_target_energy = 0.72
			_rain_amount = 0.0
			wet = false
		"rain":
			_target_fog = fog_density_base * 1.6
			_target_energy = 0.5
			_rain_amount = 0.6
			wet = true
		"storm":
			_target_fog = fog_density_base * 2.1
			_target_energy = 0.38
			_rain_amount = 1.0
			wet = true
		"fog":
			_target_fog = fog_density_base * 4.2
			_target_energy = 0.55
			_rain_amount = 0.0
			wet = false
		"haze":
			_target_fog = fog_density_base * 2.6
			_target_energy = 0.85
			_rain_amount = 0.0
			wet = false


func _process(delta: float) -> void :
	time_to_change -= delta
	if time_to_change <= 0.0:
		_pick_next()
	if env and env.fog_enabled:
		env.fog_density = lerpf(env.fog_density, _target_fog, clampf(delta * 0.6, 0.0, 1.0))
		# The scene uses depth fog, where density does nothing. Keep the weather's effect by
		# pulling the fog's end distance in the same proportion density would have changed it.
		if env.fog_mode == Environment.FOG_MODE_DEPTH:
			var want_end: float = clampf(1.05 / maxf(env.fog_density, 0.0002), 120.0, 900.0)
			env.fog_depth_end = lerpf(env.fog_depth_end, want_end, clampf(delta * 0.6, 0.0, 1.0))
	if rain_particles:
		rain_particles.emitting = _rain_amount > 0.15
		if player:
			rain_particles.global_position = player.global_position + Vector3(0, 14, 0)
	if bike:
		bike.wet = wet


func force_state(s: String) -> void :
	if not STATES.has(s):
		return
	state = s
	next_state = s
	_apply_state(s)
	time_to_change = change_interval
	weather_changed.emit(s)
