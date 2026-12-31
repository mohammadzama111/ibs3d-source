class_name SettingsPanel
extends VBoxContainer



signal changed

var _fps_label: Label


func _ready() -> void :
	add_theme_constant_override("separation", 10)

	_row_label("GRAPHICS")
	var quality: = OptionButton.new()
	for i in range(QualityPresets.count()):
		quality.add_item(QualityPresets.name_of(i), i)
	quality.selected = int(GameState.get_setting("quality"))
	quality.item_selected.connect( func(idx: int):
		GameState.set_setting("quality", idx)
		GameState.save_all()
		changed.emit())
	add_child(quality)

	_slider_row("Master volume", "master", 0.0, 1.0)
	_slider_row("Music volume", "music", 0.0, 1.0)
	_slider_row("Effects volume", "sfx", 0.0, 1.0)
	_slider_row("Button size", "button_scale", 0.7, 1.6)
	_slider_row("Button opacity", "button_opacity", 0.25, 1.0)
	_slider_row("Camera shake", "shake", 0.0, 1.0)

	_row_label("CONTROLS")
	var steer: = OptionButton.new()
	steer.add_item("Steering buttons", 0)
	steer.add_item("Virtual joystick", 1)
	steer.add_item("Tilt steering", 2)
	steer.selected = int(GameState.get_setting("steer_mode"))
	steer.item_selected.connect( func(idx: int):
		GameState.set_setting("steer_mode", idx)
		GameState.save_all()
		changed.emit())
	add_child(steer)

	var lefty: = CheckButton.new()
	lefty.text = "Left-handed layout"
	lefty.button_pressed = bool(GameState.get_setting("left_handed"))
	lefty.toggled.connect( func(on: bool):
		GameState.set_setting("left_handed", on)
		GameState.save_all()
		changed.emit())
	add_child(lefty)

	_row_label("CAMERA")
	var cam: = OptionButton.new()
	for i in range(BikeCamera.MODES.size()):
		cam.add_item(BikeCamera.MODES[i], i)
	cam.selected = int(GameState.get_setting("camera_mode"))
	cam.item_selected.connect( func(idx: int):
		GameState.set_setting("camera_mode", idx)
		GameState.save_all()
		changed.emit())
	add_child(cam)

	# Shadows: Auto keeps the owner out of it - the game measures its own first seconds and turns them
	# off if this phone cannot hold the frame rate.
	var sh: = OptionButton.new()
	sh.add_item("Shadows: Auto", 0)
	sh.add_item("Shadows: On", 1)
	sh.add_item("Shadows: Off", 2)
	var shmode: String = str(GameState.get_setting("shadows"))
	sh.selected = 2 if shmode == "off" else (1 if shmode == "on" else 0)
	sh.item_selected.connect( func(idx: int):
		GameState.set_setting("shadows", "auto" if idx == 0 else ("on" if idx == 1 else "off"))
		GameState.save_all()
		changed.emit())
	add_child(sh)

	var fx: = CheckButton.new()
	fx.text = "Effects"
	fx.button_pressed = bool(GameState.get_setting("effects"))
	fx.toggled.connect( func(on: bool):
		GameState.set_setting("effects", on)
		GameState.save_all())
	add_child(fx)

	var fps: = CheckButton.new()
	fps.text = "Show FPS"
	fps.button_pressed = bool(GameState.get_setting("show_fps"))
	fps.toggled.connect( func(on: bool):
		GameState.set_setting("show_fps", on)
		GameState.save_all())
	add_child(fps)

	_fps_label = UITheme.dim_label("", 16)
	add_child(_fps_label)


func _row_label(text: String) -> void :
	add_child(UITheme.dim_label(text, 18, UITheme.ACCENT))


func _slider_row(text: String, key: String, min_v: float, max_v: float) -> void :
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var lbl: = UITheme.dim_label(text, 17)
	lbl.custom_minimum_size = Vector2(220, 0)
	row.add_child(lbl)
	var slider: = HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = 0.01
	slider.value = float(GameState.get_setting(key))
	slider.custom_minimum_size = Vector2(420, 26)
	var value_lbl: = UITheme.dim_label("%.2f" % slider.value, 16)
	slider.value_changed.connect( func(v: float):
		GameState.set_setting(key, v)
		value_lbl.text = "%.2f" % v
		GameState.save_all()
		changed.emit())
	row.add_child(slider)
	row.add_child(value_lbl)
	add_child(row)


func _process(_delta: float) -> void :
	if _fps_label:
		_fps_label.text = "FPS %d   -   draw calls %d" % [
			int(Engine.get_frames_per_second()), 
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
