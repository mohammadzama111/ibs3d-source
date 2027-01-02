extends Control



var _preview_bike: BikeModel
var _viewport: SubViewport
var _panel: Control
var _ui: Control
const BUILD_LINE: = "build 0.4.83 · 2 Jan 2027"
var _fps_label: Label
var _quality_buttons: Array = []
var _fps_t: float = 0.0
var _coins_label: Label
var _stats_label: Label
var _orbit: = 0.0


func _ready() -> void :
	theme = UITheme.build_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Audio.play_music()
	_build_background()
	_build_ui()


func _build_background() -> void :
	var bg: = ColorRect.new()
	bg.color = UITheme.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var container: = SubViewportContainer.new()
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	add_child(container)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(720, 1280)
	_viewport.transparent_bg = false
	_viewport.own_world_3d = true
	container.add_child(_viewport)

	var scene: = Node3D.new()
	_viewport.add_child(scene)
	var cam: = Camera3D.new()
	cam.fov = 45.0
	scene.add_child(cam)
	cam.position = Vector3(2.2, 1.5, 3.4)
	cam.look_at(Vector3(0, 0.85, 0))

	var light: = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42, -30, 0)
	light.light_energy = 1.3
	scene.add_child(light)
	var rim: = DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 150, 0)
	rim.light_energy = 0.7
	rim.light_color = Color("#ff9c4a")
	scene.add_child(rim)

	var env: = WorldEnvironment.new()
	var e: = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#0a0d13")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#4a5a72")
	e.ambient_light_energy = 1.1
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	scene.add_child(env)

	var floor_mesh: = PlaneMesh.new()
	floor_mesh.size = Vector2(14, 14)
	var floor_mat: = StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#151a22")
	floor_mat.metallic = 0.5
	floor_mat.roughness = 0.25
	floor_mesh.material = floor_mat
	var floor_node: = MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	scene.add_child(floor_node)

	var bike_data: = GameState.selected_bike()
	_preview_bike = BikeModel.create(bike_data, 
		GameState.paint_of(GameState.selected_bike_id()), 
		GameState.wheels_of(GameState.selected_bike_id()), 
		GameState.sticker_of(GameState.selected_bike_id()))
	scene.add_child(_preview_bike)


func _build_ui() -> void :
	# Every menu widget lives under one container, so opening a panel can take the whole menu off
	# screen instead of letting its 76 px title show through a translucent panel.
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui)
	var grad: = ColorRect.new()
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat: = CanvasItemMaterial.new()
	grad.material = mat
	grad.color = Color(0.02, 0.03, 0.05, 0.35)
	_ui.add_child(grad)

	var title: = UITheme.title("INDIAN BIKE", 76, UITheme.TEXT)
	title.position = Vector2(70, 54)
	_ui.add_child(title)
	var title2: = UITheme.title("SIMULATOR 3D", 76, UITheme.ACCENT)
	title2.position = Vector2(70, 128)
	_ui.add_child(title2)
	var sub: = UITheme.dim_label("City  /  Village  /  Highway  /  Ghat Mountains  /  Industrial", 22)
	sub.position = Vector2(74, 214)
	_ui.add_child(sub)

	var menu: = VBoxContainer.new()
	menu.position = Vector2(74, 246)
	menu.custom_minimum_size = Vector2(330, 0)
	menu.add_theme_constant_override("separation", 6)
	_ui.add_child(menu)

	var items: = [
		{"text": "RIDE", "cb": func(): _start_world("")}, 
		{"text": "MISSIONS", "cb": func(): _show_missions()}, 
		{"text": "GARAGE", "cb": func(): _goto("res://scenes/garage.tscn")}, 
		{"text": "WORLD MAP", "cb": func(): _show_map()}, 
		{"text": "SETTINGS", "cb": func(): _show_settings()}, 
		{"text": "PROFILE", "cb": func(): _show_profile()}, 
	]
	for it in items:
		var b: = Button.new()
		b.text = String(it["text"])
		b.custom_minimum_size = Vector2(330, 50)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(it["cb"])
		menu.add_child(b)

	var quit: = Button.new()
	quit.text = "QUIT"
	quit.custom_minimum_size = Vector2(330, 46)
	quit.pressed.connect( func(): get_tree().quit())
	menu.add_child(quit)

	# FPS + QUALITY OVERLAY (parent, 2 Jan): "smooth on the phone" cannot be judged from a sandbox,
	# so the title screen carries a big FPS readout, a one-tap Low/Medium/High switch and the build
	# number under it. He opens the game, sees the number, taps a preset, and the next number is a
	# real measurement from his own phone. Street Empire has the same overlay, so both games report
	# the same way.
	var ov: = VBoxContainer.new()
	ov.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ov.position = Vector2(-330, 152)
	ov.custom_minimum_size = Vector2(300, 0)
	ov.add_theme_constant_override("separation", 6)
	_ui.add_child(ov)
	_fps_label = UITheme.title("FPS --", 44, UITheme.ACCENT)
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ov.add_child(_fps_label)
	var qrow: = HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 6)
	qrow.alignment = BoxContainer.ALIGNMENT_END
	ov.add_child(qrow)
	for qi in range(3):
		var qb: = Button.new()
		qb.text = ["LOW", "MEDIUM", "HIGH"][qi]
		qb.custom_minimum_size = Vector2(94, 40)
		var qidx: int = qi
		qb.pressed.connect( func():
			Audio.play_ui()
			GameState.set_setting("quality", qidx)
			_refresh_quality())
		qrow.add_child(qb)
		_quality_buttons.append(qb)
	# one version number per screen: the menu already prints the project version under the coins, so
	# the overlay does not print a second one
	_refresh_quality()

	_coins_label = UITheme.title("%d" % GameState.coins(), 40, UITheme.ACCENT)
	_coins_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_coins_label.position = Vector2(-260, 40)
	_coins_label.size = Vector2(200, 44)
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ui.add_child(_coins_label)
	var coin_tag: = UITheme.dim_label("COINS", 18)
	coin_tag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	coin_tag.position = Vector2(-260, 84)
	coin_tag.size = Vector2(200, 24)
	coin_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ui.add_child(coin_tag)

	var bike_name: = UITheme.dim_label(
		"%s  -  %s" % [String(GameState.selected_bike()["name"]), String(GameState.selected_bike()["cls"])], 
		22, UITheme.TEAL)
	bike_name.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bike_name.position = Vector2( - 400, - 96)
	bike_name.size = Vector2(330, 24)
	bike_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ui.add_child(bike_name)
	_stats_label = UITheme.dim_label(
		"Top %d km/h   0-100 in %.1fs   Fuel %.0f L" % [
			int(GameState.selected_bike()["top_speed"]), 
			maxf(1.0, 100.0 / maxf(float(GameState.selected_bike()["accel"]), 1.0) * 1.6), 
			float(GameState.selected_bike()["fuel"])], 18)
	_stats_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_stats_label.position = Vector2( - 400, - 64)
	_stats_label.size = Vector2(330, 24)
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ui.add_child(_stats_label)

	# Build tag in the corner: the number comes from project.godot, so it cannot drift from the
	# export like the old hard-coded 0.1.0 did.
	var ver: = UITheme.dim_label("v%s" % String(ProjectSettings.get_setting("application/config/version", "?")), 20, UITheme.ACCENT)
	ver.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ver.position = Vector2( - 190, 96)
	ver.size = Vector2(120, 24)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.name = "VersionTag"
	_ui.add_child(ver)


func _refresh_quality() -> void :
	# the active preset stays bright, the other two dim: the first version of this overlay in the
	# other game had all three looking equally active, which reads as three dead buttons
	var cur: int = int(GameState.get_setting("quality"))
	for i in range(_quality_buttons.size()):
		var b: Button = _quality_buttons[i]
		b.modulate = Color(1, 1, 1, 1) if i == cur else Color(0.55, 0.55, 0.6, 1)


func _process(delta: float) -> void :
	_fps_t += delta
	if _fps_t >= 0.25:
		_fps_t = 0.0
		if _fps_label:
			_fps_label.text = "FPS %d" % Engine.get_frames_per_second()
	_orbit += delta * 0.45
	if _preview_bike:
		_preview_bike.rotation.y = _orbit


func _goto(path: String) -> void :
	Audio.play_ui()
	GameState.save_all()
	get_tree().change_scene_to_file(path)


func _start_world(mission_id: String) -> void :
	Audio.play_ui()
	GameState.save_all()
	if mission_id != "":
		GameState.set_meta("pending_mission", mission_id)
	get_tree().change_scene_to_file("res://scenes/world.tscn")



func _clear_panel() -> void :
	if _panel:
		_panel.queue_free()
		_panel = null
	if _ui:
		_ui.visible = true


func _panel_base(title_text: String) -> VBoxContainer:
	_clear_panel()
	# The menu goes off screen while a panel is open. Before this the panel was a translucent sheet
	# over a 76 px title, so the title showed through the panel and the CLOSE button landed in the
	# middle of it. A panel owns the screen; the menu comes back when it closes.
	if _ui:
		_ui.visible = false
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.z_index = 20
	add_child(_panel)
	var bg: = ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(bg)
	# The project stretches canvas_items, so the layout is always computed at 1280x720 and only the
	# scale changes with the window. One layout, anchored to the panel edges, is therefore correct at
	# every window size.
	var side: float = 70.0
	var box: = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = side
	box.offset_top = 40.0
	box.offset_right = - side
	box.offset_bottom = - 34.0
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	var head: = HBoxContainer.new()
	head.add_theme_constant_override("separation", 24)
	box.add_child(head)
	head.add_child(UITheme.title(title_text, 44))
	# CLOSE sits at the far end of the panel's own header row, never over the panel title.
	var spacer: = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close: = Button.new()
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(140, 50)
	close.pressed.connect( func(): _clear_panel();Audio.play_ui())
	head.add_child(close)
	var scroll: = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list: = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	# SETTINGS runs past the bottom edge on a short screen. The scrollbar alone was not readable as
	# "there is more below", so a hint sits on the panel floor and goes away at the end of the list.
	var more: = UITheme.dim_label("SCROLL FOR MORE  v", 16, UITheme.ACCENT)
	more.name = "ScrollHint"
	more.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	# kept off the very edge: a phone navigation bar can sit over the bottom few pixels
	more.position = Vector2( - 260, - 44)
	more.size = Vector2(220, 20)
	more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_panel.add_child(more)
	var upd: = func() -> void :
		var bar: = scroll.get_v_scroll_bar()
		var over: bool = bar.max_value > scroll.size.y + 4.0
		var at_end: bool = bar.value >= bar.max_value - scroll.size.y - 4.0
		more.visible = over and not at_end
	scroll.get_v_scroll_bar().value_changed.connect( func(_v: float) -> void : upd.call())
	scroll.resized.connect( func() -> void : upd.call())
	upd.call_deferred()
	return list


func _show_missions() -> void :
	var list: = _panel_base("MISSIONS")
	for m in WorldLayout.missions():
		var row: = HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var info: = VBoxContainer.new()
		info.custom_minimum_size = Vector2(700, 0)
		info.add_child(UITheme.title(String(m["name"]), 26, UITheme.TEXT))
		info.add_child(UITheme.dim_label(String(m["desc"]), 17))
		var meta: = "%s  -  reward %d coins  -  %s" % [
			String(m["type"]).replace("_", " "), 
			int(m["reward"]), 
			("timer %ds" % int(m["time"])) if float(m["time"]) > 0.0 else "no timer"]
		info.add_child(UITheme.dim_label(meta, 16, UITheme.TEAL))
		row.add_child(info)
		var b: = Button.new()
		b.text = "DONE" if GameState.mission_done(String(m["id"])) else "START"
		b.custom_minimum_size = Vector2(180, 56)
		b.pressed.connect( func(): _start_world(String(m["id"])))
		row.add_child(b)
		list.add_child(row)


func _show_map() -> void :
	var list: = _panel_base("WORLD MAP")
	var map: = WorldMap.new()
	map.bike = null
	map.circuits = []
	map.custom_minimum_size = Vector2(980, 540)
	map.closed.connect( func(): _clear_panel())
	list.add_child(map)


func _show_settings() -> void :
	var list: = _panel_base("SETTINGS")
	var settings: = SettingsPanel.new()
	settings.custom_minimum_size = Vector2(960, 0)
	list.add_child(settings)
	settings.changed.connect( func(): pass)


func _show_profile() -> void :
	var list: = _panel_base("PROFILE")
	list.add_child(UITheme.title("Rider: Zama", 30))
	list.add_child(UITheme.dim_label("Level %d   -   %d XP" % [GameState.level(), int(GameState.profile.get("xp", 0))], 20))
	list.add_child(UITheme.dim_label("Coins: %d" % GameState.coins(), 20, UITheme.ACCENT))
	list.add_child(UITheme.dim_label("Distance ridden: %.1f km" % (GameState.odometer() / 1000.0), 20))
	var done: = 0
	for m in WorldLayout.missions():
		if GameState.mission_done(String(m["id"])):
			done += 1
	list.add_child(UITheme.dim_label("Missions completed: %d / %d" % [done, WorldLayout.missions().size()], 20))
	list.add_child(UITheme.dim_label("Bikes owned: %d / %d" % [(GameState.profile.get("owned", []) as Array).size(), BikeDB.all_bikes().size()], 20))
	var reset: = Button.new()
	reset.text = "RESET PROGRESS"
	reset.custom_minimum_size = Vector2(300, 56)
	reset.pressed.connect( func():
		GameState.reset_progress()
		_coins_label.text = str(GameState.coins())
		_clear_panel())
	list.add_child(reset)
