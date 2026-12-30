extends Node
## Live particle capture: the world is NOT frozen here (abstill freezes it, and a frozen world never
## advances a particle). Fixed frame count, fixed camera, fixed bike speed, so two runs can be compared.
## godot --path . scenes/fxshot.tscn -- <tag> <frames> <speed>

var world: Node
var bike: CharacterBody3D
var frames_left: int = 60
var want_speed: float = 8.0
var tag: String = "fx"


func _ready() -> void :
	var a: = OS.get_cmdline_user_args()
	tag = String(a[0]) if a.size() > 0 else "fx"
	frames_left = int(a[1]) if a.size() > 1 else 60
	want_speed = float(a[2]) if a.size() > 2 else 8.0
	GameState.set_setting("quality", 0)
	Engine.time_scale = 1.0
	world = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 4000:
		guard += 1
		await get_tree().process_frame
	bike = world.get("bike") as CharacterBody3D
	if world.get("hud"):
		world.hud.visible = false
	# a fixed camera behind the bike, looking down the road: same pose every run
	var cam: = Camera3D.new()
	cam.name = "FXCam"
	cam.fov = 70.0
	cam.current = true
	world.add_child(cam)
	cam.global_position = bike.global_position + Vector3(0.0, 2.7, 8.5)
	cam.look_at(bike.global_position + Vector3(0.0, 0.7, -6.0))
	# Find real dirt instead of pretending: the game decides dust from bike.surface, and forcing that to
	# "dirt" on a tarmac road proved nothing (the parent caught exactly that). Raycast down from a grid of
	# village-area points and stand the bike on the first genuine dirt surface.
	if OS.has_environment("IBS_DIRTFIND"):
		var found_n: = 0
		for dz in range( - 600, 601, 40):
			for dx in range( - 600, 601, 40):
				var f: = Vector3(float(dx), 80.0, float(dz))
				var qq: = PhysicsRayQueryParameters3D.create(f, f + Vector3(0, - 160, 0))
				var hh: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(qq)
				if hh.is_empty():
					continue
				var cc: Object = hh.get("collider")
				if cc != null and cc.has_meta("surface") and String(cc.get_meta("surface")) == "dirt":
					print("DIRTHIT ", dx, " ", dz, " y=", snappedf((hh.get("position") as Vector3).y, 0.1), " body=", cc.name)
					found_n += 1
					if found_n > 12:
						break
			if found_n > 12:
				break
		get_tree().quit()
		return
	var no_dirt: bool = OS.get_cmdline_user_args().size() > 3 and String(OS.get_cmdline_user_args()[3]) == "nodirt"
	var spot: = Vector3.ZERO
	var found: = false
	# the village lanes are the dirt roads (probed with IBS_DIRTFIND: Road_Village_Lanes at -600, 280)
	for cz in range(220, 341, 20):
		for cx in range( - 660, - 380, 20):
			var from: = Vector3(float(cx), 60.0, float(cz))
			var q: = PhysicsRayQueryParameters3D.create(from, from + Vector3(0, - 120, 0))
			var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty():
				continue
			var col: Object = hit.get("collider")
			if col != null and col.has_meta("surface") and String(col.get_meta("surface")) == "dirt":
				spot = (hit.get("position") as Vector3) + Vector3(0, 1.2, 0)
				found = true
				break
		if found:
			break
	if no_dirt:
		found = false
		print("FXSHOT nodirt: staying on the spawn surface (", bike.surface, ")")
	if found:
		bike.global_position = spot
		print("FXSHOT dirt spot ", spot)
	else:
		print("FXSHOT NO DIRT FOUND - dust must not appear")
	# hold a constant speed so the wake is the same every run
	for i in range(frames_left):
		bike.velocity = Vector3(0.0, bike.velocity.y, - want_speed)
		bike.speed_mps = want_speed
		cam.global_position = bike.global_position + Vector3(0.0, 2.7, 8.5)
		cam.look_at(bike.global_position + Vector3(0.0, 0.7, -6.0))
		await get_tree().process_frame
	var img: = get_viewport().get_texture().get_image()
	img.save_png("res://build/fx_%s.png" % tag)
	print("FXSHOT ", tag, " frames=", frames_left, " speed=", want_speed, " saved")
	get_tree().quit()
