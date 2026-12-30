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
	cam.global_position = bike.global_position + Vector3(0.0, 1.9, 5.4)
	cam.look_at(bike.global_position + Vector3(0.0, 0.7, -6.0))
	# hold a constant speed so the wake is the same every run
	for i in range(frames_left):
		bike.velocity = Vector3(0.0, bike.velocity.y, - want_speed)
		bike.speed_mps = want_speed
		bike.surface = "dirt"
		cam.global_position = bike.global_position + Vector3(0.0, 1.9, 5.4)
		cam.look_at(bike.global_position + Vector3(0.0, 0.7, -6.0))
		await get_tree().process_frame
	var img: = get_viewport().get_texture().get_image()
	img.save_png("res://build/fx_%s.png" % tag)
	print("FXSHOT ", tag, " frames=", frames_left, " speed=", want_speed, " saved")
	get_tree().quit()
