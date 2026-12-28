class_name UITheme
extends RefCounted



const BG: = Color("#070a0e")
const PANEL: = Color("#111722")
const PANEL_HI: = Color("#182130")
const BORDER: = Color("#243044")
const ACCENT: = Color("#ff8a1e")
const ACCENT_DEEP: = Color("#c9660f")
const TEAL: = Color("#00d1b2")
const TEXT: = Color("#e9eef5")
const TEXT_DIM: = Color("#8a95a6")
const DANGER: = Color("#ff4d4d")
const SUCCESS: = Color("#37d67a")

static var _font_bold: Font
static var _font_semi: Font
static var _font_medium: Font


# The usable rectangle of the screen: the canvas minus whatever the phone eats (punch-hole
# cutout, rounded corners, navigation bar). Every HUD element is placed inside this, so nothing
# can be half cut off at a screen edge. On desktop the display safe area is the whole window.
# IBS_SAFEINSET="top,right,bottom,left" overrides it so the insets can be tested on a desktop.
static func safe_rect(canvas_size: Vector2) -> Rect2:
	var full: = Rect2(Vector2.ZERO, canvas_size)
	if canvas_size.x < 2.0 or canvas_size.y < 2.0:
		return full
	var inset: = OS.get_environment("IBS_SAFEINSET")
	if inset != "":
		var parts: = inset.split(",")
		if parts.size() == 4:
			var top: = maxf(0.0, float(parts[0]))
			var right: = maxf(0.0, float(parts[1]))
			var bottom: = maxf(0.0, float(parts[2]))
			var left: = maxf(0.0, float(parts[3]))
			var r2: = Rect2(Vector2(left, top), canvas_size - Vector2(left + right, top + bottom))
			if r2.size.x > 100.0 and r2.size.y > 100.0:
				return r2
	# The display safe area only means something on a phone. On the desktop it reports the whole
	# monitor (1280x1024 under the test display), which is wider than the game window and used to
	# squeeze the HUD into a strip in the middle of the screen.
	if not OS.has_feature("mobile"):
		return full
	var ds: = DisplayServer.get_display_safe_area()
	var win: = DisplayServer.window_get_size()
	if ds.size.x > 0 and ds.size.y > 0 and win.x > 0 and win.y > 0 \
			and ds.size.x <= win.x + 1 and ds.size.y <= win.y + 1:
		var sx: = canvas_size.x / float(win.x)
		var sy: = canvas_size.y / float(win.y)
		var rr: = Rect2(Vector2(float(ds.position.x) * sx, float(ds.position.y) * sy), 
			Vector2(float(ds.size.x) * sx, float(ds.size.y) * sy))
		rr = rr.intersection(full)
		# A safe area bigger than the window, or a tiny sliver, is a bad reading: ignore it.
		if rr.size.x > canvas_size.x * 0.55 and rr.size.y > canvas_size.y * 0.55:
			return rr
	return full


static func font_bold() -> Font:
	if _font_bold == null:
		_font_bold = _load_font("res://assets/fonts/Rajdhani-Bold.ttf")
	return _font_bold


static func font_semi() -> Font:
	if _font_semi == null:
		_font_semi = _load_font("res://assets/fonts/Rajdhani-SemiBold.ttf")
	return _font_semi


static func font_medium() -> Font:
	if _font_medium == null:
		_font_medium = _load_font("res://assets/fonts/Rajdhani-Medium.ttf")
	return _font_medium


static func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		return load(path)
	return ThemeDB.fallback_font


static func panel_box(radius: = 14, bg: = PANEL, border: = BORDER, border_w: = 1) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


static func accent_box(radius: = 12) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = ACCENT
	sb.border_color = ACCENT_DEEP
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


static func build_theme() -> Theme:
	var t: = Theme.new()
	t.default_font = font_medium()
	t.default_font_size = 20


	var normal: = panel_box(12, PANEL_HI, BORDER, 1)
	normal.content_margin_top = 14
	normal.content_margin_bottom = 14
	var hover: = panel_box(12, Color("#1d2838"), ACCENT, 1)
	hover.content_margin_top = 14
	hover.content_margin_bottom = 14
	var pressed: = panel_box(12, ACCENT, ACCENT_DEEP, 1)
	pressed.content_margin_top = 14
	pressed.content_margin_bottom = 14
	var disabled: = panel_box(12, Color("#0e131b"), Color("#1a2230"), 1)
	disabled.content_margin_top = 14
	disabled.content_margin_bottom = 14
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", panel_box(12, Color(0, 0, 0, 0), ACCENT, 2))
	t.set_font("font", "Button", font_semi())
	t.set_font_size("font_size", "Button", 24)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color("#101418"))
	t.set_color("font_disabled_color", "Button", Color("#4a5566"))


	t.set_stylebox("panel", "Panel", panel_box(14, PANEL, BORDER, 1))
	t.set_stylebox("panel", "PanelContainer", panel_box(14, PANEL, BORDER, 1))


	t.set_font("font", "Label", font_medium())
	t.set_font_size("font_size", "Label", 20)
	t.set_color("font_color", "Label", TEXT)


	var slider_bg: = StyleBoxFlat.new()
	slider_bg.bg_color = Color("#1c2534")
	slider_bg.set_corner_radius_all(4)
	slider_bg.content_margin_top = 4
	slider_bg.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", slider_bg)
	var grabber: = StyleBoxFlat.new()
	grabber.bg_color = ACCENT
	grabber.set_corner_radius_all(8)
	t.set_stylebox("grabber_area", "HSlider", grabber)
	t.set_stylebox("grabber_area_highlight", "HSlider", grabber)


	t.set_font("font", "CheckButton", font_medium())
	t.set_font_size("font_size", "CheckButton", 20)
	t.set_color("font_color", "CheckButton", TEXT)
	t.set_font("font", "OptionButton", font_medium())
	t.set_font_size("font_size", "OptionButton", 20)
	t.set_color("font_color", "OptionButton", TEXT)
	t.set_stylebox("normal", "OptionButton", panel_box(10, PANEL_HI, BORDER, 1))
	t.set_stylebox("hover", "OptionButton", panel_box(10, Color("#1d2838"), ACCENT, 1))


	var pb_bg: = StyleBoxFlat.new()
	pb_bg.bg_color = Color("#161d29")
	pb_bg.set_corner_radius_all(6)
	var pb_fill: = StyleBoxFlat.new()
	pb_fill.bg_color = ACCENT
	pb_fill.set_corner_radius_all(6)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)
	t.set_font("font", "ProgressBar", font_semi())
	t.set_font_size("font_size", "ProgressBar", 18)
	t.set_color("font_color", "ProgressBar", TEXT)


	var empty: = StyleBoxEmpty.new()
	t.set_stylebox("panel", "ScrollContainer", empty)
	return t


static func title(text: String, size: = 64, color: = TEXT) -> Label:
	var l: = Label.new()
	l.text = text
	l.add_theme_font_override("font", font_bold())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func dim_label(text: String, size: = 18, color: = TEXT_DIM) -> Label:
	var l: = Label.new()
	l.text = text
	l.add_theme_font_override("font", font_medium())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func stat_bar(value: float, max_value: float, color: = ACCENT, width: = 220.0, height: = 10.0) -> ProgressBar:
	var pb: = ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = max_value
	pb.value = value
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(width, height)
	var fill: = StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(int(height / 2.0))
	pb.add_theme_stylebox_override("fill", fill)
	var bg: = StyleBoxFlat.new()
	bg.bg_color = Color("#1a2230")
	bg.set_corner_radius_all(int(height / 2.0))
	pb.add_theme_stylebox_override("background", bg)
	return pb
