extends Control
## Menu still: godot --path . scenes/menushot.tscn -- <tag> <none|profile|settings|missions>
## Loads the real main menu, optionally opens a panel, saves res://build/ms_<tag>.png

func _ready() -> void :
	var a: = OS.get_cmdline_user_args()
	var tag: = String(a[0]) if a.size() > 0 else "menu"
	var what: = String(a[1]) if a.size() > 1 else "none"
	# This rig is itself a Control filling the window, so the menu's own full-rect anchors resolve
	# against a real rect exactly as they do when the menu is the scene root in the game.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in range(12):
		await get_tree().process_frame
	match what:
		"profile":
			menu.call("_show_profile")
		"settings":
			menu.call("_show_settings")
		"missions":
			menu.call("_show_missions")
	for i in range(12):
		await get_tree().process_frame
	var uic: Control = menu.get("_ui")
	if uic:
		print("MSDBG2 ui_rect=", uic.get_global_rect(), " clip=", uic.clip_contents, " vis=", uic.visible, " mod=", uic.modulate, " idx=", uic.get_index())
		uic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	print("MSDBG menu=", menu.size, " ui=", menu.get("_ui"), " ui_size=", (menu.get("_ui").size if menu.get("_ui") else Vector2.ZERO), " children=", menu.get_child_count())
	var ui: Control = menu.get("_ui")
	if ui:
		for c in ui.get_children():
			print("  MSCHILD ", c.get_class(), " ", c.name, " size=", c.size, " vis=", c.visible)
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	img.save_png("res://build/ms_%s.png" % tag)
	print("MENUSHOT ", tag, " ", img.get_size(), " what=", what)
	get_tree().quit()
