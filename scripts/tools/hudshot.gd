extends Node
## HUD layout still: godot --path . scenes/hudshot.tscn -- <tag> [quality]
## Renders the live HUD over the city at whatever window size Godot was started with, so the
## layout can be checked at several screen sizes without a phone. IBS_HUDLAYOUT=1 also prints
## every button's centre and radius, and IBS_SAFEINSET="top,right,bottom,left" fakes a cutout.

const OUT: = "res://build/"


func _ready() -> void :
	var a: = OS.get_cmdline_user_args()
	var tag: = String(a[0]) if a.size() > 0 else "hud"
	var q: = int(a[1]) if a.size() > 1 else 2
	GameState.set_setting("quality", q)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 900:
		guard += 1
		await get_tree().process_frame
	if world.get("hud"):
		world.hud.visible = true
	# IBS_FREEZE also stops the clock: the world geometry is deterministic once the batcher keys are
	# stable, but the bike, traffic, pedestrians and clouds keep moving, so two runs still differed by
	# 12% of the frame. With time_scale 0 nothing advances and the frame becomes comparable.
	if OS.get_environment("IBS_FREEZE") == "1":
		Engine.time_scale = 0.0
	for i in range(8):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if world.get("hud"):
		var hr: Control = world.hud.get_child(0) if world.hud.get_child_count() > 0 else null
		print("HUDSIZES viewport=", get_viewport().get_visible_rect().size, " root=", hr.size if hr else "none", 
			" touch=", world.hud.touch.size if world.hud.get("touch") else "none", 
			" win=", DisplayServer.window_get_size(), " safe=", DisplayServer.get_display_safe_area())
	var img: = get_viewport().get_texture().get_image()
	var vp: = get_viewport().get_visible_rect().size
	print("HUDSHOT ", tag, " viewport=", vp, " image=", img.get_width(), "x", img.get_height())
	print("HUDSHOT saved ", img.save_png(OUT + "q_%s.png" % tag))
	get_tree().quit()
