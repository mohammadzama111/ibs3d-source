extends Node3D
## Minimal shot scene for the city wires: builds ONLY the poles and wires, not the whole world.
## The full world build had grown to over six minutes on this box, which made every verification
## shot impossible; this scene exists so a picture costs seconds, not minutes.
## godot --path . scenes/shot_wires.tscn  (env: IBS_TAG, IBS_NOWIRES=1 for the without-wires A/B)

func _ready() -> void :
	var we: = WorldEnvironment.new()
	var env: = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.60, 0.72, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.72)
	env.ambient_light_energy = 0.9
	we.environment = env
	add_child(we)
	var sun: = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3( - 52.0, 38.0, 0.0)
	sun.light_energy = 1.1
	add_child(sun)

	# WorldBuilder extends RefCounted, not Node: it is a builder that writes into a root node, so it
	# must not be added to the tree - only given the root to build into.
	var wb: RefCounted = load("res://scripts/world/world_builder.gd").new()
	wb.root = self
	if OS.get_environment("IBS_NOWIRES") != "1":
		wb._city_wires()

	# ground: a plain slab under the poles so they are not floating in space
	var ground: = MeshInstance3D.new()
	var pm: = PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	var gm: = StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.35, 0.33)
	ground.material_override = gm
	ground.position = Vector3(0, -0.05, 0)
	add_child(ground)

	var road: = {}
	for r in WorldLayout.roads():
		if String(r["kind"]) == "city":
			road = r
			break
	var cam: = Camera3D.new()
	cam.fov = 68.0
	add_child(cam)
	if not road.is_empty():
		var pts: PackedVector3Array = wb._sample_polyline(road["points"], 6.0)
		var i: int = int(float(pts.size()) * 0.35)
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[mini(i + 4, pts.size() - 1)]
		var d: = (p1 - p0)
		d.y = 0.0
		d = d.normalized()
		cam.global_position = p0 + Vector3(0.0, 2.2, 0.0)
		cam.look_at(p0 + d * 40.0 + Vector3(0.0, 4.5, 0.0))
	cam.current = true
	print("SHOTWIRES road=", road.get("kind", "none"), " cam=", cam.global_position)

	for i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	var tag: = OS.get_environment("IBS_TAG")
	if tag == "":
		tag = "wires"
	print("SHOT ", tag, " saved=", img.save_png("res://build/ab_%s.png" % tag))
	get_tree().quit()
