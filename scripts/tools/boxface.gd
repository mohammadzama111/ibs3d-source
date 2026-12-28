extends Node
## Six-face test for MeshBuilder.box(): renders one box from each of the six axis directions and
## prints the centre pixel. Grey box on a bright green background, so a face that is culled (wrong
## winding) shows the background through the box instead of the box colour.

const OUT: = "/tmp/"


func _ready() -> void :
	var mb: = MeshBuilder.new()
	mb.begin()
	mb.box(Vector3.ZERO, Vector3(1.0, 1.0, 1.0))
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.6, 0.6)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi: = MeshInstance3D.new()
	mi.mesh = mb.commit(mat)
	add_child(mi)
	# a small red box inside the grey one: if the grey box's faces are wound inwards, the near face
	# is culled and this red core shows through, which settles the question in one frame
	var mb2: = MeshBuilder.new()
	mb2.begin()
	mb2.box(Vector3.ZERO, Vector3(0.5, 0.5, 0.5))
	var red: = StandardMaterial3D.new()
	red.albedo_color = Color(1, 0, 0)
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi2: = MeshInstance3D.new()
	mi2.mesh = mb2.commit(red)
	add_child(mi2)
	print("BOXFACE determinant=", mi.global_transform.basis.determinant(), " scale=", mi.scale)
	var cam: = Camera3D.new()
	add_child(cam)
	cam.fov = 30.0
	cam.current = true
	var env: = WorldEnvironment.new()
	var e: = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.0, 1.0, 0.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	env.environment = e
	add_child(env)
	var dirs: = {
		"front_-z": Vector3(0, 0, -4), "back_+z": Vector3(0, 0, 4), 
		"right_+x": Vector3(4, 0, 0), "left_-x": Vector3( - 4, 0, 0), 
		"top_+y": Vector3(0, 4, 0.001), "bottom_-y": Vector3(0, - 4, 0.001), 
	}
	for name in dirs.keys():
		cam.position = dirs[name]
		cam.look_at(Vector3.ZERO, Vector3.UP)
		for i in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: = get_viewport().get_texture().get_image()
		var c: = img.get_pixel(img.get_width() / 2, img.get_height() / 2)
		print("BOXFACE ", name, " centre=", c.r8, ",", c.g8, ",", c.b8, 
			" face_visible=", c.r8 > 100 and c.g8 < 200 and absi(c.r8 - c.b8) < 40)
		img.save_png(OUT + "boxface_%s.png" % name)
	print("BOXFACE done")
	get_tree().quit()
