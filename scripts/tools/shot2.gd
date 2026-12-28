extends Node
## Renders the same zones with an explicit quality preset.
## godot --headless res://scenes/shot2.tscn -- <quality_index>

const OUT: = "res://build/"

func _ready() -> void:
	var args: = OS.get_cmdline_user_args()
	var q: = int(args[0]) if args.size() > 0 else 2
	GameState.set_setting("quality", q)
	var tag: = String(args[1]) if args.size() > 1 else QualityPresets.name_of(q).to_lower()
	print("QUALITY_REQUEST ", q, " -> ", QualityPresets.name_of(q))
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	await _wait(80)
	print("QUALITY_ACTIVE ", world.quality.get("name"))
	if args.size() > 2:
		world.clock.hours = float(args[2])
		await _wait(20)
		print("CLOCK ", world.clock.time_string())
	await _shot("q_%s_city" % tag)
	if world.get("bike"):
		world.bike.teleport(Vector3(-700, 0.6, 300), 1.2)
		await _wait(25)
		await _shot("q_%s_village" % tag)
		var ghat: = PackedVector3Array()
		for r in WorldLayout.roads():
			if String(r["kind"]) == "mountain":
				ghat = r["points"]
		if ghat.size() > 2:
			world.bike.teleport(ghat[ghat.size() / 2] + Vector3(0, 0.6, 0), 2.4)
			await _wait(30)
			await _shot("q_%s_mountain" % tag)
	get_tree().quit()

func _wait(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	print("shot ", name, " -> ", img.save_png(OUT + name + ".png"))
