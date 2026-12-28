extends Node
## Prints the live light/shadow state of the world so we know what the renderer is actually doing.

func _ready() -> void:
	GameState.set_setting("quality", 1)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 900:
		guard += 1
		await get_tree().process_frame
	for i in range(30):
		await get_tree().process_frame
	print("ADAPTER ", RenderingServer.get_video_adapter_name())
	print("METHOD ", ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	var sun: DirectionalLight3D = world.sun
	print("SUN vis=", sun.visible, " energy=", sun.light_energy, " shadow=", sun.shadow_enabled,
		" rot=", sun.rotation_degrees, " mode=", sun.directional_shadow_mode,
		" dist=", sun.directional_shadow_max_distance, " bias=", sun.shadow_bias,
		" nbias=", sun.shadow_normal_bias, " split1=", sun.directional_shadow_split_1,
		" blend=", sun.directional_shadow_blend_splits, " fade=", sun.directional_shadow_fade_start)
	print("CLOCK ", world.clock.hours, " day=", world.clock.daylight())
	var on: = 0
	var off: = 0
	var onnames: Array = []
	for n in world.find_children("*", "GeometryInstance3D", true, false):
		var g: = n as GeometryInstance3D
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			on += 1
			if onnames.size() < 12:
				onnames.append(n.name)
		else:
			off += 1
	print("CASTERS on=", on, " off=", off)
	print("CASTERS_SAMPLE ", onnames)
	var bike: Node3D = world.bike
	print("BIKE pos=", bike.global_position, " scale=", bike.scale)
	for c in bike.find_children("*", "MeshInstance3D", true, false):
		var mi: = c as MeshInstance3D
		print("  BIKEMESH ", mi.name, " cast=", mi.cast_shadow, " aabb=", mi.get_aabb())
	get_tree().quit()
