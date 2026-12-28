extends Control




var _viewport: SubViewport
var _bike: BikeModel
var _turntable: Node3D
var _orbit: = 0.0
var _dragging: = false
var _viewing: = ""
var _coins: Label
var _name: Label
var _class: Label
var _price: Label
var _stat_bars: Dictionary = {}
var _buy_btn: Button
var _select_btn: Button
var _list_box: VBoxContainer
var _upgrade_labels: Dictionary = {}
var _auto_spin: = true


func _ready() -> void :
	theme = UITheme.build_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewing = GameState.selected_bike_id()
	_build_3d()
	_build_ui()
	_refresh()


func _build_3d() -> void :
	var bg: = ColorRect.new()
	bg.color = UITheme.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var container: = SubViewportContainer.new()
	container.position = Vector2(330, 90)
	container.size = Vector2(620, 470)
	container.stretch = true
	add_child(container)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(620, 470)
	_viewport.own_world_3d = true
	container.add_child(_viewport)

	var scene: = Node3D.new()
	_viewport.add_child(scene)
	var cam: = Camera3D.new()
	cam.position = Vector3(0, 1.6, 3.9)
	cam.look_at(Vector3(0, 0.75, 0))
	cam.fov = 42.0
	scene.add_child(cam)

	var key: = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-45, -35, 0)
	key.light_energy = 1.5
	key.shadow_enabled = true
	scene.add_child(key)
	var fill: = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, 140, 0)
	fill.light_energy = 0.8
	fill.light_color = Color("#66a3ff")
	scene.add_child(fill)
	var rim: = DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 60, 0)
	rim.light_energy = 1.0
	rim.light_color = Color("#ff8a1e")
	scene.add_child(rim)

	var env: = WorldEnvironment.new()
	var e: = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#0c1016")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#48586e")
	e.ambient_light_energy = 1.2
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	scene.add_child(env)


	var floor_mesh: = CylinderMesh.new()
	floor_mesh.top_radius = 3.4
	floor_mesh.bottom_radius = 3.4
	floor_mesh.height = 0.12
	floor_mesh.radial_segments = 40
	var fm: = StandardMaterial3D.new()
	fm.albedo_color = Color("#1a2029")
	fm.metallic = 0.55
	fm.roughness = 0.3
	floor_mesh.material = fm
	var floor_node: = MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	scene.add_child(floor_node)

	_turntable = Node3D.new()
	scene.add_child(_turntable)


func _build_ui() -> void :
	var back: = Button.new()
	back.text = "BACK"
	back.position = Vector2(24, 24)
	back.custom_minimum_size = Vector2(140, 52)
	back.pressed.connect( func(): _goto("res://scenes/main_menu.tscn"))
	add_child(back)

	var title: = UITheme.title("GARAGE", 56)
	title.position = Vector2(330, 18)
	add_child(title)

	_coins = UITheme.title("%d" % GameState.coins(), 34, UITheme.ACCENT)
	_coins.position = Vector2(1100, 26)
	add_child(_coins)

	_name = UITheme.title("", 44)
	_name.position = Vector2(340, 566)
	add_child(_name)
	_class = UITheme.dim_label("", 20, UITheme.TEAL)
	_class.position = Vector2(344, 616)
	add_child(_class)
	_price = UITheme.dim_label("", 20, UITheme.TEXT_DIM)
	_price.position = Vector2(344, 644)
	add_child(_price)


	var list_panel: = PanelContainer.new()
	list_panel.position = Vector2(24, 96)
	list_panel.custom_minimum_size = Vector2(290, 600)
	list_panel.add_theme_stylebox_override("panel", UITheme.panel_box(12, Color(0.06, 0.08, 0.11, 0.9), UITheme.BORDER, 1))
	add_child(list_panel)
	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 6)
	list_panel.add_child(_list_box)


	var stat_panel: = PanelContainer.new()
	stat_panel.position = Vector2(970, 96)
	stat_panel.custom_minimum_size = Vector2(290, 600)
	stat_panel.add_theme_stylebox_override("panel", UITheme.panel_box(12, Color(0.06, 0.08, 0.11, 0.9), UITheme.BORDER, 1))
	add_child(stat_panel)
	var stats: = VBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	stat_panel.add_child(stats)
	stats.add_child(UITheme.dim_label("SPECIFICATIONS", 18, UITheme.ACCENT))
	for key in [["top_speed", "Top speed", 220.0], ["accel", "Acceleration", 100.0], 
		["brake", "Braking", 100.0], ["handling", "Handling", 100.0], ["susp", "Suspension", 100.0]]:
		var row: = VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		var lbl: = UITheme.dim_label(String(key[1]), 16)
		var bar: = UITheme.stat_bar(0, float(key[2]), UITheme.ACCENT, 250, 9)
		row.add_child(lbl)
		row.add_child(bar)
		stats.add_child(row)
		_stat_bars[String(key[0])] = bar
	stats.add_child(UITheme.dim_label("UPGRADES", 18, UITheme.ACCENT))
	for kind in ["engine", "exhaust", "suspension", "tyres"]:
		var b: = Button.new()
		b.custom_minimum_size = Vector2(250, 40)
		b.text = String(kind).capitalize()
		b.pressed.connect( func(): _buy_upgrade(String(kind)))
		stats.add_child(b)
		_upgrade_labels[String(kind)] = b


	var row: = HBoxContainer.new()
	row.position = Vector2(340, 686)
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	_buy_btn = Button.new()
	_buy_btn.text = "BUY"
	_buy_btn.custom_minimum_size = Vector2(170, 56)
	_buy_btn.pressed.connect(_buy_current)
	row.add_child(_buy_btn)
	_select_btn = Button.new()
	_select_btn.text = "RIDE THIS"
	_select_btn.custom_minimum_size = Vector2(190, 56)
	_select_btn.pressed.connect(_select_current)
	row.add_child(_select_btn)
	var wheel_btn: = Button.new()
	wheel_btn.text = "WHEELS"
	wheel_btn.custom_minimum_size = Vector2(150, 56)
	wheel_btn.pressed.connect(_cycle_wheels)
	row.add_child(wheel_btn)
	var sticker_btn: = Button.new()
	sticker_btn.text = "STICKER"
	sticker_btn.custom_minimum_size = Vector2(150, 56)
	sticker_btn.pressed.connect(_cycle_sticker)
	row.add_child(sticker_btn)

	var palette: = HBoxContainer.new()
	palette.position = Vector2(340, 756)
	palette.add_theme_constant_override("separation", 6)
	add_child(palette)
	var colors: = [Color("#e53935"), Color("#1f6feb"), Color("#0b0f14"), Color("#f9a825"), 
		Color("#2e7d32"), Color("#7b1fa2"), Color("#eceff1"), Color("#ff6d00"), 
		Color("#00acc1"), Color("#8d6e63")]
	for c in colors:
		var sw: = Button.new()
		sw.custom_minimum_size = Vector2(44, 44)
		var sb: = StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(8)
		sw.add_theme_stylebox_override("normal", sb)
		sw.add_theme_stylebox_override("hover", sb)
		sw.pressed.connect( func(): _set_paint(c))
		palette.add_child(sw)


func _refresh() -> void :
	_coins.text = str(GameState.coins())
	var bike: = BikeDB.get_bike(_viewing)
	var stats: = GameState.tuned_stats(_viewing)
	_name.text = String(bike["name"])
	_class.text = String(bike["cls"])
	var owned: = GameState.owns(_viewing)
	var unlocked: = GameState.level() >= int(bike["unlock_level"])
	_price.text = "Owned" if owned else "Price %d coins  -  needs level %d" % [int(bike["price"]), int(bike["unlock_level"])]
	_buy_btn.disabled = owned or not unlocked
	_buy_btn.text = "OWNED" if owned else ("LOCKED" if not unlocked else "BUY")
	_select_btn.disabled = not owned
	_select_btn.text = "SELECTED" if GameState.selected_bike_id() == _viewing else "RIDE THIS"
	for key in _stat_bars:
		var bar: ProgressBar = _stat_bars[key]
		var v: = 0.0
		match key:
			"top_speed":
				v = float(stats["top_speed"])
			"accel":
				v = float(stats["accel"])
			"brake":
				v = float(stats["brake"])
			"handling":
				v = float(stats["handling"])
			"susp":
				v = float(stats["susp"])
		bar.value = v
	var ups: = GameState.upgrades_of(_viewing)
	for kind in _upgrade_labels:
		var b: Button = _upgrade_labels[kind]
		var lvl: = int(ups.get(kind, 0))
		b.text = "%s  Lv %d/%d   %s" % [String(kind).capitalize(), lvl, BikeDB.UPGRADE_STEPS - 1, 
			("-" if lvl >= BikeDB.UPGRADE_STEPS - 1 else str(BikeDB.upgrade_cost(lvl)))]
		b.disabled = not owned or lvl >= BikeDB.UPGRADE_STEPS - 1

	for c in _list_box.get_children():
		c.queue_free()
	for b in BikeDB.all_bikes():
		var id: = String(b["id"])
		var btn: = Button.new()
		var owned_this: = GameState.owns(id)
		btn.text = "%s%s" % [String(b["name"]), "" if owned_this else "  (locked)"]
		btn.custom_minimum_size = Vector2(260, 46)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.disabled = not owned_this and GameState.level() < int(b["unlock_level"])
		btn.pressed.connect( func():
			_viewing = id
			_rebuild_preview()
			_refresh())
		_list_box.add_child(btn)
	_rebuild_preview()


func _rebuild_preview() -> void :
	if _bike:
		_bike.queue_free()
	_bike = BikeModel.create(BikeDB.get_bike(_viewing), 
		GameState.paint_of(_viewing), GameState.wheels_of(_viewing), GameState.sticker_of(_viewing))
	_turntable.add_child(_bike)


func _process(delta: float) -> void :
	if _turntable:
		if _auto_spin and not _dragging:
			_orbit += delta * 0.5
		_turntable.rotation.y = _orbit


func _gui_input(event: InputEvent) -> void :
	if event is InputEventScreenDrag:
		_dragging = true
		_orbit += (event as InputEventScreenDrag).relative.x * 0.01
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_dragging = true
		_orbit += (event as InputEventMouseMotion).relative.x * 0.01
	elif event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed:
		_dragging = false
	elif event is InputEventMouseButton and not (event as InputEventMouseButton).pressed:
		_dragging = false


func _set_paint(c: Color) -> void :
	Audio.play_ui()
	GameState.set_paint(_viewing, c)
	if _bike:
		_bike.set_paint(c)
	GameState.save_all()


func _cycle_wheels() -> void :
	Audio.play_ui()
	var styles: = ["spoke", "alloy", "forged", "knobby"]
	var cur: = GameState.wheels_of(_viewing)
	var idx: = styles.find(cur)
	var nxt: String = String(styles[(idx + 1) % styles.size()])
	GameState.set_wheels(_viewing, nxt)
	GameState.save_all()
	_rebuild_preview()


func _cycle_sticker() -> void :
	Audio.play_ui()
	var opts: = ["none", "stripe", "flame", "number"]
	var cur: = GameState.sticker_of(_viewing)
	var idx: = opts.find(cur)
	GameState.set_sticker(_viewing, opts[(idx + 1) % opts.size()])
	GameState.save_all()
	_rebuild_preview()


func _buy_current() -> void :
	Audio.play_ui()
	if GameState.buy_bike(_viewing):
		Audio.play("mission_complete", -6.0)
		_refresh()
	else:
		Audio.play("brake", -8.0)


func _select_current() -> void :
	Audio.play_ui()
	GameState.set_selected(_viewing)
	GameState.save_all()
	_refresh()


func _buy_upgrade(kind: String) -> void :
	Audio.play_ui()
	if GameState.buy_upgrade(_viewing, kind):
		Audio.play("shift", -4.0, 1.2)
	_refresh()


func _goto(path: String) -> void :
	Audio.play_ui()
	GameState.save_all()
	get_tree().change_scene_to_file(path)
