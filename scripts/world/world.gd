extends Node3D

## Emitted when the world is completely assembled. Tools that measure the world must wait for THIS,
## not for `bike != null`: the bike spawns at the 0.92 step, so anything that waited for it measured a
## world missing the street lights, traffic, coins, systems and the static batcher.
signal world_ready

var _world_ready: = false



var quality: Dictionary = {}
var _street_lights: Array = []
var _lamp_pick: = 0.0
var builder: WorldBuilder
var traffic: TrafficManager
var missions: MissionManager
var weather: WeatherSystem
var clock: DayNightCycle
var bike: PlayerBike
var cam: BikeCamera
var hud: HUD
var env_node: Environment
var sun: DirectionalLight3D

var coins: Array = []
var coin_mesh: Mesh
var coin_mat: StandardMaterial3D
var _paused: = false
var _loading: CanvasLayer
var _load_bar: ProgressBar
var _load_label: Label
var _overlay: CanvasLayer
var _map_overlay: CanvasLayer
var _pending_mission: = ""
var _start_time: = 0.0
var _pump_cooldown: = 0.0


func _ready() -> void :
	quality = GameState.quality_preset()
	if GameState.has_meta("pending_mission"):
		_pending_mission = String(GameState.get_meta("pending_mission"))
		GameState.remove_meta("pending_mission")
	_build_loading_ui()
	await _build_world()
	_start_time = Time.get_ticks_msec()


func _build_loading_ui() -> void :
	_loading = CanvasLayer.new()
	add_child(_loading)
	var bg: = ColorRect.new()
	bg.color = Color("#070a0e")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(bg)
	var box: = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = Vector2(-240, -60)
	box.custom_minimum_size = Vector2(480, 120)
	box.add_theme_constant_override("separation", 14)
	_loading.add_child(box)
	var title: = UITheme.title("INDIAN BIKE SIMULATOR 3D", 40, UITheme.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_load_label = UITheme.dim_label("Preparing the world", 20)
	_load_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_load_label)
	_load_bar = UITheme.stat_bar(0.0, 1.0, UITheme.ACCENT, 480, 14)
	box.add_child(_load_bar)


func _step(step_name: String, frac: float) -> void :
	if _load_label:
		_load_label.text = step_name
	if _load_bar:
		_load_bar.value = frac
	await get_tree().process_frame


func _build_world() -> void :
	builder = WorldBuilder.new()
	builder.root = self
	# The builder seeds itself inside build(), but the world is assembled by calling its steps
	# directly, so the seed was never set: RandomNumberGenerator.new() picks a random one and every
	# run produced a different street (two frozen stills of the same build differed by 29% of the
	# building band). Pin it so the city, the shop colours and the props are the same every run.
	builder.rng.seed = 20261222
	builder.quality = quality
	builder._make_materials()
	builder._prepare_nature_tints()
	await _step("Lighting", 0.06)
	builder._build_environment()
	env_node = builder.env
	sun = builder.sun
	await _step("Ground and terrain", 0.14)
	builder._build_ground()
	builder._build_mountain()
	builder._build_clouds()
	# 0.4.62 me lake nahi (parent, 09:33): kinara hard cut aur paani flat tha.
	# _build_lake() code maujood hai, agle build me chalu hoga.
	# 0.4.63 ke order me lake sabse aakhir me hai (parent 09:38). Tab tak band.
	#builder._build_lake()
	await _step("Roads", 0.28)
	builder._build_roads()
	await _step("City", 0.44)
	builder._build_city()
	# the planted verges and palms on the open ground between blocks. This has to run HERE, not in
	# build(): the world is assembled by calling the builder's steps one by one, so a call added to
	# build() never runs (found the hard way - the maidan pass measured 0 px and printed nothing).
	builder._city_maidan()
	await _step("Village", 0.54)
	builder._build_village()
	await _step("Industrial estate", 0.62)
	builder._build_industrial()
	await _step("Highway", 0.7)
	builder._build_highway_props()
	builder._build_mountain_props()
	await _step("Trees and lights", 0.78)
	builder._build_scatter()
	await _step("Signals and fuel", 0.86)
	builder._build_signals()
	builder._build_pumps()
	builder._build_coins()
	builder._build_boundary()
	builder.finish_lamps()
	builder.finish_lamp_pools()
	builder._batcher.flush(self)
	builder.batch_static_props()
	# find the batch that holds the window glow quads so day/night can show or hide it
	for ch in get_children():
		if ch is MultiMeshInstance3D and (ch as MultiMeshInstance3D).material_override == builder._win_mat:
			builder.win_batch = ch as MultiMeshInstance3D
	# Windows used to be visible only at night, because the day wall texture had the windows painted
	# into it and the quads would have doubled them. The wall tile is plain plaster now, so the
	# quads ARE the windows and they have to show in daylight too - hiding them here is what made
	# every building look bare after the facade change.
	builder.win_batch.visible = builder.win_batch != null
	builder.fix_flat_winding()
	builder.check_all_winding()
	# The night pass only runs when the clock FLIPS, so on a daytime start it had never run: every
	# night-only layer (shop-board glow and spill, hoarding glow, lamp pools) sat visible in daylight.
	# Measured at 13:00: hiding the shop-board glow alone changed 969 px of the street frame, i.e. the
	# bazaar's signs were lit at noon. Apply the day state once, right after the build.
	builder.set_night_facades(false)
	if OS.get_environment("IBS_ROADDBG") != "":
		for c in get_children():
			var mi: = c as MeshInstance3D
			if mi == null or mi.mesh == null or not String(mi.name).begins_with("RoadsAsphalt"):
				continue
			print("ROADDBG %s surfaces=%d override=%s" % [mi.name, mi.mesh.get_surface_count(), str(mi.material_override)])
			for si in range(mi.mesh.get_surface_count()):
				var fmt: int = mi.mesh.surface_get_format(si)
				var has_c: bool = (fmt & Mesh.ARRAY_FORMAT_COLOR) != 0
				var sm: = mi.mesh.surface_get_material(si)
				var arr: = mi.mesh.surface_get_arrays(si)
				var dark: int = 0
				if has_c and arr[Mesh.ARRAY_COLOR] != null:
					for col in arr[Mesh.ARRAY_COLOR]:
						if col.r < 0.95:
							dark += 1
				print("ROADDBG   dark_colour_verts=%d" % dark)
				var vv: int = arr[Mesh.ARRAY_VERTEX].size() if arr[Mesh.ARRAY_VERTEX] != null else 0
				var cc: int = arr[Mesh.ARRAY_COLOR].size() if arr[Mesh.ARRAY_COLOR] != null else 0
				print("ROADDBG   verts_array=%d colours_array=%d equal=%s" % [vv, cc, str(vv == cc)])
				print("ROADDBG   surf %d colour=%s verts=%d mat=%s vcol=%s" % [si, str(has_c), mi.mesh.surface_get_array_len(si), str(sm.get_instance_id() if sm != null else 0), str((sm as StandardMaterial3D).vertex_color_use_as_albedo if sm is StandardMaterial3D else false)])
	# Isolation switch for stills: IBS_HIDE=<substring> hides every node whose name contains it, so
	# a suspect layer can be taken out and the same camera angle shot again. Without this, "which of
	# these five stacked meshes is the dark band" is a guess.
	var hide: = OS.get_environment("IBS_HIDE")
	if hide != "":
		_hide_named(self, hide)
	await _step("Spawning the bike", 0.92)

	_spawn_bike()
	_build_street_lights()
	_spawn_traffic()
	_spawn_coins()
	_spawn_systems()
	_spawn_fx()
	_spawn_clouds()
	await _step("Ready", 1.0)
	if _loading:
		_loading.queue_free()
		_loading = null
	# Spawn hint: down by the buttons, Hinglish, one line, once per save (see HUD.hint_once).
	hud.hint_once("Naya sheher? MAP kholo", 4.0)
	if OS.get_environment("IBS_SCENESTATS") == "1":
		# Whole-scene cost, not one wall: what the phone actually draws when the player is here.
		var tot_v: int = 0
		var tot_t: int = 0
		var mi_n: int = 0
		var surf_n: int = 0
		var stack: Array = [get_tree().root]
		while stack.size() > 0:
			var n: Node = stack.pop_back()
			stack.append_array(n.get_children())
			if n is MeshInstance3D and n.mesh != null:
				mi_n += 1
				for si in range(n.mesh.get_surface_count()):
					surf_n += 1
					var arr: Array = n.mesh.surface_get_arrays(si)
					if arr.size() == 0:
						continue
					var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					var idx = arr[Mesh.ARRAY_INDEX]
					if idx != null and idx.size() > 0:
						tot_t += idx.size() / 3
					else:
						tot_t += verts.size() / 3
					tot_v += verts.size()
		print("SCENESTATS meshinst=", mi_n, " surfaces=", surf_n, " verts=", tot_v, " tris=", tot_t)
	_world_ready = true
	world_ready.emit()


func is_world_ready() -> bool:
	return _world_ready


var _facade_lit: = false


func _update_facade_emission() -> void :
	# windows glow at night. emission_enabled is a material feature toggle, so it is only written
	# when the state actually flips - setting it every frame would recompile the shader.
	if builder == null or builder._facade_mats.is_empty() or clock == null:
		return
	var night: = clock.hours < 6.3 or clock.hours > 18.6
	if night == _facade_lit:
		return
	_facade_lit = night
	builder.set_night_facades(night)


func _build_street_lights() -> void :
	# A city full of lamp posts with no light in them reads as a black street at night. Instead of one
	# light per post (far too many for a 3 GB phone) keep a small pool and move it to the nearest lamps.
	var budget: = int(quality.get("lights", 8))
	if budget <= 0 or builder.lamp_spots.is_empty():
		return
	# the compatibility renderer gives one object at most 8 lights, and the road is one huge mesh.
	# with 8 street lamps in the pool the bike's headlight was crowded out and the night road stayed
	# black (render check: lamps off -> the beam appears). Keep two slots free for the headlight.
	# 8 omni lights on a 3 GB phone is expensive and the compatibility renderer gives one object at
	# most 8 anyway. Cap the pool at 5 (two slots stay free for the headlight) and let the quality
	# preset pick 4 or 5 - the phone test must not be the thing that discovers this.
	budget = mini(mini(budget, 5), builder.lamp_spots.size())
	for i in range(budget):
		var l: = OmniLight3D.new()
		l.name = "StreetLight%d" % i
		l.light_color = _lamp_color()
		l.omni_range = 25.0
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_street_lights.append(l)



func _lamp_color() -> Color:
	var e: = OS.get_environment("IBS_LAMPCOLOR")
	if e == "":
		return Color(1.0, 0.72, 0.42)
	var p: = e.split(",")
	return Color(float(p[0]), float(p[1]), float(p[2]))


func _lamp_energy() -> float:
	var e: = OS.get_environment("IBS_LAMPENERGY")
	if e == "":
		return 8.0
	return float(e)


func _update_street_lights(delta: float) -> void :
	_update_facade_emission()
	if _street_lights.is_empty() or bike == null or clock == null:
		return
	_lamp_pick -= delta
	if _lamp_pick > 0.0:
		return
	_lamp_pick = 0.4
	var night: = clock.hours < 6.5 or clock.hours > 18.5
	if not night:
		for l in _street_lights:
			l.light_energy = 0.0
			l.visible = false
		return
	var bp: = bike.global_position
	var spots: = builder.lamp_spots
	var order: Array = []
	for i in range(spots.size()):
		var p: Vector3 = spots[i]
		var dz: float = p.z - bp.z
		if absf(dz) > 220.0:
			continue
		order.append([Vector2(p.x - bp.x, dz).length_squared(), i])
	order.sort_custom(func(a, b): return a[0] < b[0])
	for k in range(_street_lights.size()):
		var l: OmniLight3D = _street_lights[k]
		if k < order.size():
			var sp: Vector3 = spots[int(order[k][1])]
			l.global_position = sp - Vector3(0, 0.8, 0)
			l.light_energy = _lamp_energy()
			l.visible = true
		else:
			l.light_energy = 0.0
			l.visible = false


func _hide_named(n: Node, s: String) -> void :
	for ch in n.get_children():
		if ch.name.contains(s):
			(ch as Node3D).visible = false
			print("HIDE ", ch.name)
		_hide_named(ch, s)


func _spawn_bike() -> void :
	var bike_data: = GameState.selected_bike()
	bike = PlayerBike.new()
	bike.name = "PlayerBike"
	var shape: = CollisionShape3D.new()
	var box: = BoxShape3D.new()
	box.size = Vector3(0.6, 1.1, 1.9)
	shape.shape = box
	shape.position = Vector3(0, 0.55, 0)
	bike.add_child(shape)
	bike.collision_layer = 2
	bike.collision_mask = 1
	add_child(bike)
	bike.setup(bike_data, GameState.upgrades_of(GameState.selected_bike_id()), 
		GameState.paint_of(GameState.selected_bike_id()), 
		GameState.wheels_of(GameState.selected_bike_id()), 
		GameState.sticker_of(GameState.selected_bike_id()))
	bike.teleport(WorldLayout.SPAWN, WorldLayout.SPAWN_YAW)
	bike.crashed.connect(_on_crash)

	cam = BikeCamera.new()
	cam.name = "BikeCamera"
	add_child(cam)
	cam.shake_amount = float(GameState.get_setting("shake"))
	cam.setup(bike, int(GameState.get_setting("camera_mode")))
	cam.collision_mask = 1


func _spawn_traffic() -> void :
	traffic = TrafficManager.new()
	traffic.name = "Traffic"
	add_child(traffic)
	# IBS_NOTRAFFIC=1 spawns the manager with zero vehicles and zero pedestrians instead of skipping it,
	# so nothing downstream meets a null traffic. bikeshot and the street camera place their vehicles
	# from a random seed, so two runs of the SAME build differ where traffic sits (measured: 821 px) and
	# an A/B on them proves nothing. With this set, a before/after frame differs only by the change.
	var _nt: = OS.get_environment("IBS_NOTRAFFIC") == "1"
	var _tn: int = 0 if _nt else int(quality.get("traffic", 16))
	var _pn: int = 0 if _nt else int(quality.get("peds", 20))
	# IBS_TRAFFICN / IBS_PEDN (2 Jan): the CAP audit showed traffic costs 91 draws on top of the
	# 496 the city costs. To cut that the per-actor cost has to be measurable one group at a time:
	# these two let a run hold the city fixed and vary only vehicles, or only pedestrians, so
	# "draws per car" is a subtraction and not a guess.
	if OS.get_environment("IBS_TRAFFICN") != "":
		_tn = int(OS.get_environment("IBS_TRAFFICN"))
	if OS.get_environment("IBS_PEDN") != "":
		_pn = int(OS.get_environment("IBS_PEDN"))
	traffic.setup(builder.circuits, builder.signals, bike, _tn, _pn)


func _spawn_coins() -> void :
	var mb: = MeshBuilder.new()
	mb.begin()
	mb.tube(Vector3(0, -0.03, 0), Vector3(0, 0.03, 0), 0.34, 0.34, 14, true)
	coin_mat = StandardMaterial3D.new()
	coin_mat.albedo_color = Color("#ffcf4d")
	coin_mat.metallic = 0.9
	coin_mat.roughness = 0.25
	coin_mat.emission_enabled = true
	coin_mat.emission = Color("#ffb020")
	coin_mat.emission_energy_multiplier = 0.5
	coin_mesh = mb.commit(coin_mat)
	for p in builder.coin_spawns:
		var mi: = MeshInstance3D.new()
		mi.mesh = coin_mesh
		mi.position = p
		mi.rotation_degrees = Vector3(90, 0, 0)
		add_child(mi)
		coins.append(mi)


var _dust: CPUParticles3D = null
var _exhaust: CPUParticles3D = null
var _exhaust_t: float = 0.0
var _exhaust_done: bool = false


func _fx_soft_tex() -> ImageTexture:
	# A hard quad reads as a cardboard square. A 32 px radial falloff makes the same quad read as a
	# puff; it is one tiny texture shared by every particle effect.
	var n: = 32
	var img: = Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c: = (float(n) - 1.0) * 0.5
	for y in range(n):
		for x in range(n):
			var d: = Vector2(float(x) - c, float(y) - c).length() / c
			var a: = clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)


func _fx_material() -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1, 1, 1, 1)
	m.albedo_texture = _fx_soft_tex()
	return m


var _cloud_dome: MeshInstance3D = null


func _spawn_clouds() -> void :
	# DAY SKY (parent, 2 Jan): the sky is roughly a third of every frame and it was a flat gradient -
	# no cloud, nothing. The sky itself stays a ProceduralSkyMaterial because day_night.gd drives its
	# colours every frame; swapping the material type would break that. Instead the clouds are a
	# separate hemisphere of geometry that rides with the camera: one draw call, no texture file, and
	# IBS_NOCLOUDS=1 removes it for an A/B.
	if OS.get_environment("IBS_NOCLOUDS") == "1":
		return
	var n: = FastNoiseLite.new()
	n.seed = 8811
	n.frequency = 0.012
	n.fractal_octaves = 5
	var w: = 256
	var h: = 128
	var img: = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var rr: float = float(y) / float(h)
		for x in range(w):
			var ang: float = float(x) / float(w) * TAU
			var v: float = n.get_noise_2d(cos(ang) * 60.0, sin(ang) * 60.0 + rr * 34.0) * 0.5 + 0.5
			var a: float = smoothstep(0.42, 0.66, v) * smoothstep(0.02, 0.18, rr) * (1.0 - smoothstep(0.72, 0.99, rr))
			a = clampf(a * 1.5, 0.0, 0.95)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	var m: = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_fog = true
	m.albedo_color = Color(1, 1, 1, 0.9)
	var sm: = SphereMesh.new()
	sm.radius = 900.0
	sm.height = 900.0
	sm.is_hemisphere = true
	sm.radial_segments = 48
	sm.rings = 12
	_cloud_dome = MeshInstance3D.new()
	_cloud_dome.name = "CloudDome"
	_cloud_dome.mesh = sm
	_cloud_dome.material_override = m
	_cloud_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cloud_dome)


func _spawn_fx() -> void:
	# Step E, effect 1: dust off the rear wheel on a dirt shoulder. CPU particles, because the
	# compatibility renderer on a 3 GB phone is the target and 24 particles cost nothing there.
	if bike == null:
		return
	var q: = QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	q.material = _fx_material()
	_dust = CPUParticles3D.new()
	_dust.name = "DustWake"
	_dust.mesh = q
	_dust.amount = 14
	_dust.lifetime = 1.6
	_dust.preprocess = 1.0
	_dust.local_coords = false
	_dust.emitting = false
	_dust.direction = Vector3(0, 0.35, 1)
	_dust.spread = 58.0
	_dust.initial_velocity_min = 0.6
	_dust.initial_velocity_max = 1.6
	_dust.gravity = Vector3(0, 0.9, 0)
	# a wide spread alone still leaves them in a line down the road: a little angular drift and a
	# sideways kick is what makes them wander instead of marching in step.
	_dust.angular_velocity_min = - 40.0
	_dust.angular_velocity_max = 40.0
	_dust.linear_accel_min = 0.0
	_dust.linear_accel_max = 1.2
	_dust.scale_amount_min = 0.45
	_dust.scale_amount_max = 3.4
	_dust.color = Color(0.74, 0.73, 0.70, 0.50)
	# One flat alpha for every particle read as a single smudge. A ramp fades each puff as it ages and
	# the size range above (0.22 to 2.1) makes some puffs small and sharp, some big and faint - which is
	# what lets an eye count them instead of seeing one blurred blob.
	var ramp: = Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.70))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	_dust.color_ramp = ramp
	_dust.hue_variation_min = - 0.03
	_dust.hue_variation_max = 0.03
	_dust.position = Vector3(0, 0.34, 1.05)
	bike.add_child(_dust)
	# effect 2: a small exhaust puff at idle
	var q2: = QuadMesh.new()
	q2.size = Vector2(0.62, 0.62)
	q2.material = _fx_material()
	_exhaust = CPUParticles3D.new()
	_exhaust.name = "ExhaustPuff"
	_exhaust.mesh = q2
	_exhaust.amount = 14
	_exhaust.lifetime = 0.6
	_exhaust.one_shot = true
	_exhaust.explosiveness = 0.7
	_exhaust.local_coords = false
	_exhaust.emitting = false
	_exhaust.direction = Vector3(0, 0.5, 0.6)
	_exhaust.spread = 20.0
	_exhaust.initial_velocity_min = 0.5
	_exhaust.initial_velocity_max = 1.1
	_exhaust.gravity = Vector3(0, 0.35, 0)
	_exhaust.scale_amount_min = 0.4
	_exhaust.scale_amount_max = 1.0
	_exhaust.color = Color(0.80, 0.80, 0.78, 0.42)
	_exhaust.position = Vector3(0, 0.30, 0.55)
	bike.add_child(_exhaust)


func _update_fx(delta: float) -> void:
	if _dust == null or bike == null:
		return
	var fx: bool = bool(GameState.get_setting("effects"))
	if OS.has_environment("IBS_FXEXH") and _exhaust != null:
		# exhaust-only proof hook: one puff, restarted once, so the frame shows the puff alone and not
		# the dust emitter forced on beside it.
		_exhaust.emitting = true
		if not _exhaust_done:
			_exhaust_done = true
			_exhaust.restart()
		return
	if OS.has_environment("IBS_FXFORCE"):
		# proof hook for the live capture tool: emit regardless of surface and speed
		_dust.emitting = true
		return
	if OS.has_environment("IBS_FXSHOW"):
		# still-frame proof hook: the world is frozen in abstill, so the wake cannot be produced by
		# riding. This forces the emitter on with its preprocess already warm.
		_dust.emitting = true
		if _exhaust != null:
			_exhaust.emitting = true
		return
	# 1.6 m/s, not 3: at walking pace the player still has to see the feature is there.
	# direction is world space (local_coords false), so it has to follow the bike's heading each frame:
	# the puffs then stream out behind and STAY there, instead of hanging around the rear wheel and
	# smearing into one blur in front of the camera.
	_dust.direction = bike.global_transform.basis.z
	_dust.emitting = fx and bike.surface == "dirt" and bike.speed_mps > 1.6
	if _exhaust != null:
		if not fx:
			_exhaust.emitting = false
		elif bike.speed_mps < 1.0:
			_exhaust_t -= delta
			if _exhaust_t <= 0.0:
				_exhaust_t = 2.0
				_exhaust.restart()
		else:
			_exhaust_t = 0.0


func _spawn_systems() -> void :
	missions = MissionManager.new()
	missions.name = "Missions"
	add_child(missions)
	missions.setup(bike, WorldLayout.missions())
	missions.mission_completed.connect(_on_mission_completed)
	missions.mission_failed.connect(_on_mission_failed)

	weather = WeatherSystem.new()
	weather.name = "Weather"
	add_child(weather)
	weather.setup(env_node, bike, quality)
	weather.bike = bike

	clock = DayNightCycle.new()
	clock.name = "Clock"
	add_child(clock)
	clock.setup(sun, env_node, builder.sky_material)

	hud = HUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.world_ref = self
	var map_pois: Array = WorldLayout.pois()
	if "village_pois" in builder:
		map_pois.append_array(builder.village_pois)
	hud.setup(bike, missions, builder.circuits, map_pois)
	hud.map_requested.connect(_toggle_map)
	hud.pause_requested.connect(_toggle_pause)

	if _pending_mission != "":
		missions.start(_pending_mission)
		_pending_mission = ""


# SHADOWS ON A 3 GB PHONE. The sun shadow is the thing that grounds the whole scene, but an entry-level
# GPU may not carry it. So it is not a setting the owner has to understand: "auto" (the default) runs
# the first seconds of real play, and if the phone cannot hold 25 fps with shadows on, they are turned
# off and the cheaper configuration is used. A settings switch (Shadows: Auto / On / Off) overrides it.
var _sh_t: float = 0.0
var _sh_frames: int = 0
var _sh_done: bool = false
var _sh_stage: int = 0


func _apply_shadow_config(kind: String) -> void :
	if sun == null:
		return
	match kind:
		"off":
			sun.shadow_enabled = false
		"fallback":
			sun.shadow_enabled = true
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = 45.0
			sun.shadow_blur = 1.0
		_:
			sun.shadow_enabled = true


func _shadow_autotune(delta: float) -> void :
	if _sh_done or sun == null:
		return
	var mode: String = str(GameState.get_setting("shadows"))
	if mode == "off" or mode == "on":
		_apply_shadow_config(mode)
		_sh_done = true
		return
	# auto: skip the loading second, then average five seconds of real play
	_sh_t += delta
	if _sh_t < 1.5:
		return
	_sh_frames += 1
	if _sh_t < 6.5:
		return
	var fps: float = float(_sh_frames) / maxf(_sh_t - 1.5, 0.001)
	# Two stages, so the owner never has to choose: the full configuration is tried first; if this
	# phone cannot hold 25 fps, the cheap one (one split, 45 m) gets its own five seconds; only if
	# that also fails are shadows turned off.
	if fps < 25.0 and _sh_stage == 0:
		_sh_stage = 1
		_sh_t = 1.5
		_sh_frames = 0
		_apply_shadow_config("fallback")
		print("SHADOWS auto: %.1f fps -> fallback config, measuring again" % fps)
		return
	_sh_done = true
	if fps < 25.0:
		_apply_shadow_config("off")
		print("SHADOWS auto: %.1f fps -> OFF" % fps)
	else:
		if _sh_stage == 0:
			_apply_shadow_config("on")
		print("SHADOWS auto: %.1f fps -> ON (%s)" % [fps, "fallback" if _sh_stage == 1 else "full"])


func _process(delta: float) -> void :
	if _cloud_dome and cam:
		# the dome rides with the camera, so it never gets closer and never needs to be bigger
		_cloud_dome.global_position = cam.global_position
	_shadow_autotune(delta)
	_update_fx(delta)
	if bike == null:
		return
	_update_street_lights(delta)

	var bp: = bike.global_position
	for c in coins:
		if not c.visible:
			continue
		var ci: MeshInstance3D = c
		ci.rotation.y += delta * 2.4
		if ci.global_position.distance_to(bp) < 2.6:
			ci.visible = false
			GameState.add_coins(15)
			Audio.play("coin", -4.0)

	_pump_cooldown = maxf(0.0, _pump_cooldown - delta)
	if _pump_cooldown <= 0.0 and bike.speed_kmh() < 8.0:
		for p in builder.pumps:
			if bike.global_position.distance_to(p["pos"]) < float(p["radius"]):
				if bike.fuel < bike.fuel_capacity - 0.1:
					bike.refuel()
					_pump_cooldown = 4.0
					hud.toast("Tank filled")
					Audio.play("coin", -8.0, 0.7)
				break

	if Input.is_action_just_pressed("camera_next"):
		cycle_camera()
	if Input.is_action_just_pressed("map_toggle"):
		_toggle_map()
	if Input.is_action_just_pressed("pause"):
		_toggle_pause()
	if Input.is_action_just_pressed("horn"):
		bike.horn()
	if Input.is_action_just_pressed("reset_bike"):
		bike.reset_upright()
	if Input.is_action_just_pressed("gear_up"):
		bike.auto_gearbox = false
		bike.shift_up()
	if Input.is_action_just_pressed("gear_down"):
		bike.auto_gearbox = false
		bike.shift_down()
	if Input.is_action_just_pressed("engine_toggle"):
		bike.toggle_engine()
	if Input.is_action_just_pressed("nitro"):
		bike.in_nitro = true
	if Input.is_action_just_released("nitro"):
		bike.in_nitro = false


func _physics_process(_delta: float) -> void :
	if bike and bike.is_moving():
		GameState.add_distance(bike.speed_mps * _delta)
	# the bike had a headlight lamp that was never switched on, so night riding was blind
	if bike and clock:
		bike.auto_lights(clock.hours < 6.5 or clock.hours > 18.5)


func cycle_camera() -> void :
	if cam:
		var m: = cam.cycle_mode()
		GameState.set_setting("camera_mode", m)
		if hud:
			hud.toast(cam.mode_name())


func clock_string() -> String:
	return clock.time_string() if clock else "10:00"


func weather_name() -> String:
	return weather.state.capitalize() if weather else "Clear"


func zone_name() -> String:
	if bike == null:
		return "Shahpur City"
	match WorldLayout.zone_at(bike.global_position):
		WorldLayout.ZONE_VILLAGE:
			return "Rampur Village"
		WorldLayout.ZONE_HIGHWAY:
			return "NH-44 Highway"
		WorldLayout.ZONE_MOUNTAIN:
			return "Ghat Mountains"
		WorldLayout.ZONE_INDUSTRIAL:
			return "Industrial Estate"
		_:
			return "Shahpur City"


func _on_crash(impact: float) -> void :
	if cam:
		cam.add_impact(impact)
	if hud:
		hud.toast("Crash! Condition %d%%" % int(bike.condition))
	if impact > 12.0 and bike.condition < 1.0:
		hud.toast("Bike wrecked - returning to the garage", 4.0)


func _on_mission_completed(m: Dictionary, reward: int) -> void :
	GameState.record_mission(String(m["id"]), missions.time_left if missions.timer_on else 0.0, 
		reward, int(m.get("xp", 50)))
	Audio.play("mission_complete", -3.0)
	if hud:
		hud.toast("Mission complete: %s  +%d coins" % [String(m["name"]), reward], 4.0)


func _on_mission_failed(m: Dictionary, reason: String) -> void :
	Audio.play("brake", -6.0)
	if hud:
		hud.toast("Mission failed: %s" % reason, 4.0)


func _toggle_pause() -> void :
	_paused = not _paused
	get_tree().paused = _paused
	if _paused:
		_show_pause_menu()
	elif _overlay:
		_overlay.queue_free()
		_overlay = null


func _show_pause_menu() -> void :
	if _overlay:
		return
	_overlay = CanvasLayer.new()
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_overlay)
	var bg: = ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 0.78)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(bg)
	var box: = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = Vector2(-170, -190)
	box.custom_minimum_size = Vector2(340, 0)
	box.add_theme_constant_override("separation", 12)
	_overlay.add_child(box)
	var t: = UITheme.title("PAUSED", 52)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	for item in [
		{"label": "Resume", "cb": func(): _toggle_pause()}, 
		{"label": "Garage", "cb": func(): _goto("res://scenes/garage.tscn")}, 
		{"label": "World Map", "cb": func(): _toggle_pause();_toggle_map()}, 
		{"label": "Save game", "cb": func(): GameState.save_all();hud.toast("Progress saved")}, 
		{"label": "Main Menu", "cb": func(): _goto("res://scenes/main_menu.tscn")}, 
	]:
		var b: = Button.new()
		b.text = String(item["label"])
		b.custom_minimum_size = Vector2(340, 58)
		b.pressed.connect(item["cb"])
		box.add_child(b)


func _goto(path: String) -> void :
	get_tree().paused = false
	GameState.save_all()
	get_tree().change_scene_to_file(path)


func _toggle_map() -> void :
	if _map_overlay:
		_map_overlay.queue_free()
		_map_overlay = null
		return
	var map_scene: = WorldMap.new()
	map_scene.bike = bike
	map_scene.circuits = builder.circuits
	_map_overlay = CanvasLayer.new()
	_map_overlay.add_child(map_scene)
	add_child(_map_overlay)
	map_scene.closed.connect( func():
		if _map_overlay:
			_map_overlay.queue_free()
			_map_overlay = null)


func _input(event: InputEvent) -> void :
	if event.is_action_pressed("ui_cancel"):
		_toggle_pause()
