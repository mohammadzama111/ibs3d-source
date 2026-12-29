class_name MistScreen
extends CanvasLayer
# Screen fog for riding through ghat mist. The mist sheets are geometry, and they always stay at a
# distance - the near fade that stops a sheet flashing white as the bike passes under it also means
# the player never feels inside the mist. So the FEELING is done on the screen: one distance per
# frame (to the nearest bank), one full-screen tint whose alpha falls from full at 0 m to zero at
# 40 m. Cost: one distance and one quad, no geometry, no per-sheet work.

var rect: ColorRect
var banks: Array = []
var tint: Color = Color(0.86, 0.88, 0.92)
var max_alpha: float = 0.32
# A curve, not a straight ramp: full inside 8 m, gone by 26 m. Real mist does not fade linearly with
# distance - you are either in it or you are not, with a short transition between.
var full_m: float = 16.0
var zero_m: float = 28.0
var _printed: bool = false


func setup(points: Array) -> void:
	banks = points
	layer = 5
	rect = ColorRect.new()
	rect.name = "MistScreenTint"
	# A vertical gradient, not a flat wash: mist sits on the ground, so the bottom of the frame is
	# dense and the sky stays clear. A flat tint over the whole frame reads as a filter on the
	# camera, which is exactly what the first version looked like.
	var sh: = Shader.new()
	sh.code = """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(0.86, 0.88, 0.92, 1.0);
uniform float alpha = 0.0;
void fragment() {
	// near the bottom of the frame (close ground) stays clear, the top (the horizon and everything
	// far) goes white. Distance, not height: that is what being inside mist looks like.
	float g = mix(0.60, 0.10, UV.y);
	COLOR = vec4(tint.rgb, alpha * g);
}
"""
	var sm: = ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("tint", Color(tint.r, tint.g, tint.b, 1.0))
	sm.set_shader_parameter("alpha", 0.0)
	rect.material = sm
	rect.color = Color(1.0, 1.0, 1.0, 1.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.offset_left = 0.0
	rect.offset_top = 0.0
	rect.offset_right = 0.0
	rect.offset_bottom = 0.0
	add_child(rect)


func nearest_bank_distance(p: Vector3) -> float:
	var best: float = 1e18
	for b in banks:
		best = minf(best, p.distance_to(b))
	return best


func _process(_delta: float) -> void:
	if rect == null or banks.is_empty():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var d: float = nearest_bank_distance(cam.global_position)
	var a: float = (1.0 - smoothstep(full_m, zero_m, d)) * max_alpha
	if rect.material is ShaderMaterial:
		(rect.material as ShaderMaterial).set_shader_parameter("alpha", a)
	if not _printed:
		_printed = true
		print("MISTDBG screen cam_dist=", d, " alpha=", a, " cam=", cam.global_position)
