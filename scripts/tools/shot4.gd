extends Node
## One shot of the village only (shot2 renders city first, which eats the timeout).
## godot --path . scenes/shot4.tscn -- <quality_index> <tag>

const OUT: = "res://build/"

func _ready() -> void:
	var args: = OS.get_cmdline_user_args()
	var q: = int(args[0]) if args.size() > 0 else 3
	GameState.set_setting("quality", q)
	var tag: = String(args[1]) if args.size() > 1 else "v"
	var hide_hud: = args.size() > 2 and String(args[2]) == "nohud"
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	await _wait(80)
	if world.get("bike"):
		world.bike.teleport(Vector3(-700, 0.6, 300), 1.2)
	await _wait(25)
	if hide_hud and world.get("hud"):
		world.hud.visible = false
		await _wait(3)
	await _shot("q_%s_village" % tag)
	get_tree().quit()

func _wait(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	print("shot ", name, " -> ", img.save_png(OUT + name + ".png"))
