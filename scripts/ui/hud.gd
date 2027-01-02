class_name HUD
extends CanvasLayer




signal map_requested
signal pause_requested

var bike: PlayerBike
var missions: MissionManager
var world_ref: Node
var touch: TouchControls
var minimap: MiniMap
var speedo: Speedometer

var _coins: Label
var _fps: Label
var _fps_panel: PanelContainer
var _fps_t: float = 0.0
var _clock: Label
var _weather: Label
var _zone: Label
var _objective: Label
var _timer: Label
var _toast: Label
var _hint: Label
var _hint_pill: PanelContainer
var _hint_link: ColorRect
var _fuel_bar: ProgressBar
var _cond_bar: ProgressBar
var _nitro_bar: ProgressBar
var _fuel_lbl: Label
var _cond_lbl: Label
var _toast_time: = 0.0
var _hint_time: = 0.0
var _font_small: Font


func setup(bike_node: PlayerBike, mission_mgr: MissionManager, circuits: Array, pois: Array) -> void :
	bike = bike_node
	missions = mission_mgr
	_build(circuits, pois)


func _build(circuits: Array, pois: Array) -> void :
	var root: = Control.new()
	root.name = "HUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.build_theme()
	add_child(root)
	_font_small = UITheme.font_semi()


	# Left column. Everything on the left used to be placed with hand-picked pixel offsets, so the
	# clock, weather and zone block ended up sitting under the minimap circle and the fuel bars ran
	# into it. They now live in one VBox: the container stacks them, so they cannot overlap at any
	# screen size, and each block gets a dark panel so the text is readable over sky or road.
	# The safe rect is the screen minus whatever the phone hides (punch-hole, rounded corners,
	# navigation bar). Everything below is placed from it, so no element can sit half off an edge.
	var sr: = UITheme.safe_rect(get_viewport().get_visible_rect().size)

	var left: = VBoxContainer.new()
	left.name = "LeftColumn"
	left.position = sr.position + Vector2(36, 26)
	left.add_theme_constant_override("separation", 12)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(left)

	minimap = MiniMap.new()
	minimap.name = "MiniMap"
	minimap.circuits = circuits
	minimap.pois = pois
	minimap.bike = bike
	minimap.custom_minimum_size = Vector2(176, 176)
	minimap.size = Vector2(176, 176)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(minimap)

	var info_panel: = PanelContainer.new()
	info_panel.name = "InfoPanel"
	info_panel.add_theme_stylebox_override("panel", UITheme.panel_box(12, Color(0.06, 0.08, 0.11, 0.88), UITheme.BORDER, 1))
	left.add_child(info_panel)
	var info_pad: = MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		info_pad.add_theme_constant_override("margin_" + side, 9)
	info_panel.add_child(info_pad)
	var info: = VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info_pad.add_child(info)
	_clock = UITheme.dim_label("10:00", 22, UITheme.TEXT)
	_weather = UITheme.dim_label("Clear", 17)
	_zone = UITheme.dim_label("Shahpur City", 17, UITheme.ACCENT)
	info.add_child(_clock)
	info.add_child(_weather)
	info.add_child(_zone)


	_coins = UITheme.title("0", 34, UITheme.ACCENT)
	_coins.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# offsets are measured inwards from the safe rect's right edge, so the money label keeps a
	# 20 px gap from the screen edge at every width
	var right_inset: = maxf(0.0, get_viewport().get_visible_rect().size.x - sr.end.x)
	_coins.offset_left = -220.0
	_coins.offset_right = -(right_inset + 40.0)
	_coins.offset_top = sr.position.y + 10.0
	_coins.offset_bottom = sr.position.y + 54.0
	_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_coins)

	# IN-GAME FPS (parent, 2 Jan): an FPS number on the title screen cannot answer "does it stutter
	# while riding" - the menu can run at 60 while the street runs at 12. This is the same reading,
	# small, in the corner, with the preset name beside it, and the Settings toggle turns it off.
	# The first version used UITheme.dim_label straight on the scene: on a dark building the number
	# was unreadable (measured on a frame - "FPS 10 · Medium" nearly vanished). A dark rounded plate
	# behind bright white text is what the mission pill does, and it stays readable over anything.
	_fps_panel = PanelContainer.new()
	var fps_sb: = StyleBoxFlat.new()
	fps_sb.bg_color = Color(0.02, 0.03, 0.05, 0.75)
	fps_sb.corner_radius_top_left = 7
	fps_sb.corner_radius_top_right = 7
	fps_sb.corner_radius_bottom_left = 7
	fps_sb.corner_radius_bottom_right = 7
	fps_sb.content_margin_left = 10.0
	fps_sb.content_margin_right = 10.0
	fps_sb.content_margin_top = 3.0
	fps_sb.content_margin_bottom = 3.0
	_fps_panel.add_theme_stylebox_override("panel", fps_sb)
	_fps_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fps_panel.offset_left = -352.0
	_fps_panel.offset_right = -(right_inset + 124.0)
	_fps_panel.offset_top = sr.position.y + 86.0
	_fps_panel.offset_bottom = sr.position.y + 116.0
	_fps_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_panel.visible = bool(GameState.get_setting("show_fps"))
	_fps = Label.new()
	_fps.add_theme_font_size_override("font_size", 18)
	_fps.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_fps.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_fps.add_theme_constant_override("outline_size", 4)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_panel.add_child(_fps)
	root.add_child(_fps_panel)


	# the objective pill: was a fixed 460 px black slab with one word in it. Now it sizes to
	# its own text and sits centred, so a short line gives a small pill.
	var obj_holder: = HBoxContainer.new()
	obj_holder.set_anchors_preset(Control.PRESET_TOP_WIDE)
	obj_holder.offset_top = sr.position.y + 10.0
	obj_holder.alignment = BoxContainer.ALIGNMENT_CENTER
	obj_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(obj_holder)
	var obj_panel: = PanelContainer.new()
	obj_panel.add_theme_stylebox_override("panel", UITheme.panel_box(14, Color(0.06, 0.08, 0.11, 0.66), UITheme.BORDER, 1))
	obj_holder.add_child(obj_panel)
	var obj_box: = VBoxContainer.new()
	obj_box.add_theme_constant_override("separation", 2)
	obj_panel.add_child(obj_box)
	_objective = UITheme.dim_label("FREE ROAM", 18, UITheme.TEXT)
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer = UITheme.dim_label("", 26, UITheme.ACCENT)
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# an empty 26 px label still claims a full line of height, which made the one line objective
	# pill twice as tall as its text with a black block above it. Hidden until it has a time.
	_timer.visible = false
	obj_box.add_child(_objective)
	obj_box.add_child(_timer)


	speedo = Speedometer.new()
	speedo.bike = bike
	speedo.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	var bottom_inset: = maxf(0.0, get_viewport().get_visible_rect().size.y - sr.end.y)
	speedo.position = Vector2(-305, -(222.0 + bottom_inset))
	speedo.size = Vector2(190, 190)
	root.add_child(speedo)


	var bars_panel: = PanelContainer.new()
	bars_panel.name = "BarsPanel"
	bars_panel.add_theme_stylebox_override("panel", UITheme.panel_box(12, Color(0.06, 0.08, 0.11, 0.88), UITheme.BORDER, 1))
	left.add_child(bars_panel)
	var bars_pad: = MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		bars_pad.add_theme_constant_override("margin_" + side, 9)
	bars_panel.add_child(bars_pad)
	var bars: = VBoxContainer.new()
	bars.custom_minimum_size = Vector2(176, 0)
	bars.add_theme_constant_override("separation", 4)
	bars_pad.add_child(bars)
	_fuel_lbl = UITheme.dim_label("FUEL", 15)
	_fuel_bar = UITheme.stat_bar(11.0, 11.0, Color("#37d67a"), 180, 10)
	_cond_lbl = UITheme.dim_label("CONDITION", 15)
	_cond_bar = UITheme.stat_bar(100.0, 100.0, Color("#4aa3ff"), 180, 10)
	var nitro_lbl: = UITheme.dim_label("NITRO", 15)
	_nitro_bar = UITheme.stat_bar(1.0, 1.0, Color("#00d1b2"), 180, 10)
	for lb in [_fuel_lbl, _cond_lbl, nitro_lbl]:
		lb.custom_minimum_size = Vector2(0, 21)
	bars.add_child(_fuel_lbl)
	bars.add_child(_fuel_bar)
	bars.add_child(_cond_lbl)
	bars.add_child(_cond_bar)
	bars.add_child(nitro_lbl)
	bars.add_child(_nitro_bar)


	_toast = UITheme.title("", 28, UITheme.TEXT)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position = Vector2(-300, 120)
	_toast.size = Vector2(600, 40)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0
	root.add_child(_toast)

	# First-run hint. It used to be the spawn toast, which parked a line of English across the
	# middle of the screen at the exact moment the player first sees the game. The hint is still
	# useful (a new player does not know where the map is), so it lives down by the buttons now:
	# bottom right, just above the driving cluster, one short line, gone in four seconds, and only
	# ever shown once per save.
	# First-run hint. It used to be the spawn toast, which parked a line of English across the
	# middle of the screen at the exact moment the player first sees the game. It is a pill now, in
	# the same style as the objective banner, sitting right beside the MAP button with a thin
	# connector, so it points at the button instead of floating on the screen.
	_hint_pill = PanelContainer.new()
	_hint_pill.add_theme_stylebox_override("panel", UITheme.panel_box(14, Color(0.06, 0.08, 0.11, 0.66), UITheme.BORDER, 1))
	_hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint = UITheme.dim_label("", 17, UITheme.TEXT)
	_hint_pill.add_child(_hint)
	_hint_pill.modulate.a = 0.0
	root.add_child(_hint_pill)
	_hint_link = ColorRect.new()
	_hint_link.color = Color(1.0, 1.0, 1.0, 0.5)
	_hint_link.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_link.modulate.a = 0.0
	root.add_child(_hint_link)


	touch = TouchControls.new()
	touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	# the money label owns the top right corner; the button column starts underneath it
	touch.top_reserved = 56.0
	root.add_child(touch)
	touch.setup(bike)
	touch.apply_settings()
	touch.action.connect(_on_action)


func _on_action(id: String) -> void :
	match id:
		"map":
			map_requested.emit()
		"pause":
			pause_requested.emit()
		"camera":
			if world_ref and world_ref.has_method("cycle_camera"):
				world_ref.cycle_camera()
		"lights":
			if bike:
				_lights_on = not bike.lights_on
				bike.set_lights(_lights_on, true)
				toast("Lights %s" % ("on" if _lights_on else "off"))
		"horn":
			if bike:
				bike.horn()
		"reset":
			if bike:
				bike.reset_upright()
				toast("Bike reset")
		"engine":
			if bike:
				bike.toggle_engine()
				toast("Engine %s" % ("on" if bike.engine_on else "off"))
		"gear_up":
			if bike:
				bike.auto_gearbox = false
				bike.shift_up()
		"gear_down":
			if bike:
				bike.auto_gearbox = false
				bike.shift_down()

var _lights_on: = false


func _process(delta: float) -> void :
	_fps_t += delta
	if _fps and _fps_t >= 0.25:
		_fps_t = 0.0
		_fps_panel.visible = bool(GameState.get_setting("show_fps"))
		var pn: = String(QualityPresets.get_preset(int(GameState.get_setting("quality"))).get("name", "?"))
		_fps.text = "FPS %d  ·  %s" % [Engine.get_frames_per_second(), pn]
	if bike == null:
		return
	if _coins:
		_coins.text = str(GameState.coins())
	if _fuel_bar:
		_fuel_bar.value = bike.fuel
		_fuel_bar.max_value = maxf(bike.fuel_capacity, 0.1)
		_cond_bar.value = bike.condition
		_nitro_bar.value = bike.nitro_charge
		_fuel_lbl.text = "FUEL  %.1f L" % bike.fuel
		_cond_lbl.text = "CONDITION  %d%%" % int(bike.condition)
	if missions:
		_objective.text = missions.objective_text() if missions.state == "active" else "FREE ROAM  ·  MAP se mission chuno"
		if missions.timer_on and missions.state == "active":
			_timer.text = "%d:%02d" % [int(missions.time_left) / 60, int(missions.time_left) % 60]
			_timer.add_theme_color_override("font_color", 
				UITheme.DANGER if missions.time_left < 10.0 else UITheme.ACCENT)
		else:
			_timer.text = ""
		_timer.visible = _timer.text != ""
		minimap.target = missions.current_target()
	if world_ref:
		if world_ref.has_method("clock_string"):
			_clock.text = String(world_ref.clock_string())
		if world_ref.has_method("weather_name"):
			_weather.text = String(world_ref.weather_name())
		if world_ref.has_method("zone_name"):
			_zone.text = String(world_ref.zone_name())

	if bike and touch:
		bike.in_throttle = touch.throttle
		bike.in_brake = touch.brake
		bike.in_steer = touch.steer
		bike.in_nitro = touch.nitro
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time, 0.0, 1.0)
	elif _toast:
		_toast.modulate.a = 0.0
	if _hint_time > 0.0:
		_hint_time -= delta
		var ha: = clampf(_hint_time, 0.0, 1.0)
		if _hint_pill:
			_hint_pill.modulate.a = ha
		if _hint_link:
			_hint_link.modulate.a = ha
		_place_hint()
	elif _hint_pill:
		_hint_pill.modulate.a = 0.0
		if _hint_link:
			_hint_link.modulate.a = 0.0


func toast(text: String, seconds: = 2.5) -> void :
	if _toast == null:
		return
	_toast.text = text
	_toast_time = seconds
	_toast.modulate.a = 1.0


func _place_hint() -> void :
	# the MAP button's own centre, straight from the touch pad's layout, so the pill stays glued to
	# it at every screen size and safe-area inset instead of at a hand-picked pixel offset
	if _hint_pill == null or touch == null:
		return
	var btns = touch.get("_buttons")
	if btns == null:
		return
	var mc: = Vector2.ZERO
	var mr: = 0.0
	var found: = false
	for b in btns:
		if String(b["id"]) == "map":
			mc = b["pos"]
			mr = float(b["r"])
			found = true
			break
	if not found:
		return
	var sz: = _hint_pill.get_combined_minimum_size()
	_hint_pill.size = sz
	var gap: = 30.0
	var px: = mc.x - mr - gap - sz.x
	var py: = mc.y - sz.y * 0.5
	_hint_pill.position = Vector2(px, py)
	if _hint_link:
		_hint_link.position = Vector2(px + sz.x + 2.0, mc.y - 1.0)
		_hint_link.size = Vector2(gap - 6.0, 2.0)


func hint_once(text: String, seconds: = 4.0) -> void :
	# shown at most once per save: the flag lives in the saved settings, so a returning player never
	# sees the same tip again
	if _hint == null:
		return
	if GameState.get_setting("hint_map_seen") == true:
		return
	GameState.set_setting("hint_map_seen", true)
	_hint.text = text
	_hint_time = seconds
	_hint_pill.modulate.a = 1.0
	_hint_link.modulate.a = 1.0
	_place_hint()


func set_steer_visible(v: bool) -> void :
	if touch:
		touch.visible = v
