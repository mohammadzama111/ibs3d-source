class_name TrafficVehicle
extends Node3D




var circuit: PackedVector3Array = PackedVector3Array()
var cumulative: PackedFloat32Array = PackedFloat32Array()
var total_len: = 0.0
var dist: = 0.0
var speed: = 8.0
var cruise: = 9.0
var kind: = "car"
var lane_offset: = 0.0
var stopped: = false
var _wheel_nodes: Array[Node3D] = []
# a car keeps its paint for its whole life: it is picked once, when the mesh is built, and only
# re-rolled if nobody handed us a colour (a bare setup() call)
var paint: = Color(0, 0, 0, 0)
var _built_kind: = ""
var _built_paint: = Color(0, 0, 0, 0)
var _wheel_r: = 0.32
var _cabin_c: = Vector3.ZERO
var _cabin_s: = Vector3.ZERO
var _spin: = 0.0
var _bob: = 0.0


func setup(kind_id: String, path: PackedVector3Array, start_dist: float, cruise_speed: float, paint_color: = Color(0, 0, 0, 0)) -> void :
	kind = kind_id
	circuit = path
	_rebuild_lengths()
	dist = fposmod(start_dist, maxf(total_len, 1.0))
	cruise = cruise_speed
	speed = cruise_speed
	if paint_color is Color and (paint_color as Color).a > 0.0:
		paint = paint_color
	if paint.a <= 0.0:
		var pal: Array = palette_for(kind)
		paint = pal[randi() % pal.size()]
	# a vehicle that changes kind takes a colour from its new palette: a truck should not wear a
	# colour that only exists in the car list
	if _built_kind != "" and _built_kind != kind and not palette_for(kind).has(paint):
		var npal: Array = palette_for(kind)
		paint = npal[randi() % npal.size()]
	# recycling calls setup() again: the meshes must NOT be rebuilt then. They are rebuilt only
	# when the kind changes (car -> truck) or the paint is different, otherwise every recycle
	# stacked another seven MeshInstance3D on the vehicle and re-rolled its colour.
	if _built_kind != kind or _built_paint != paint or get_child_count() == 0:
		_clear_meshes()
		_build_body()
		_built_kind = kind
		_built_paint = paint


func _clear_meshes() -> void :
	for ch in get_children():
		if ch is MeshInstance3D:
			remove_child(ch)
			ch.free()
	_wheel_nodes.clear()


func _rebuild_lengths() -> void :
	cumulative = PackedFloat32Array()
	cumulative.append(0.0)
	var acc: = 0.0
	for i in range(1, circuit.size()):
		acc += circuit[i - 1].distance_to(circuit[i])
		cumulative.append(acc)
	total_len = acc


func _windows(gm: MeshBuilder) -> void :
	# glass sits just proud of the body so it never fights the panel it lies on. the cabin is
	# raked: its front face leans back 25 cm over its height and its rear face 7 cm forward, so
	# both end panes are rotated to match the wall they sit on.
	if _cabin_s == Vector3.ZERO:
		return
	var h: = _cabin_s.y * 0.38
	var y: = _cabin_c.y + _cabin_s.y * 0.05
	for side in [-1.0, 1.0]:
		gm.box(Vector3(_cabin_c.x + (_cabin_s.x * 0.5 - 0.036) * side, y, _cabin_c.z - 0.56), 
			Vector3(0.01, h * 0.92, _cabin_s.z * 0.34))
		gm.box(Vector3(_cabin_c.x + (_cabin_s.x * 0.5 - 0.036) * side, y, _cabin_c.z + 0.54), 
			Vector3(0.01, h * 0.92, _cabin_s.z * 0.34))
	gm.box(Vector3(_cabin_c.x, y - 0.03, _cabin_c.z - 0.925), 
		Vector3(_cabin_s.x * 0.62, _cabin_s.y * 0.80, 0.012), 
		Basis(Vector3.RIGHT, deg_to_rad(24.0)))
	gm.box(Vector3(_cabin_c.x, y - 0.03, _cabin_c.z + 1.008), 
		Vector3(_cabin_s.x * 0.62, _cabin_s.y * 0.72, 0.012), 
		Basis(Vector3.RIGHT, deg_to_rad(-7.0)))


static func palette_for(kind_id: String) -> Array:
	# wide enough that a road full of traffic does not repeat a colour. The traffic manager asks
	# for this table and hands each car a colour nobody else on the road is wearing.
	var palette: = {
		"car": [Color("#e6e6e6"), Color("#2f4f7f"), Color("#8c2f2f"), Color("#3f6b45"), 
			Color("#c9c1a8"), Color("#5a6472"), Color("#1f1f24"), Color("#b8bcc4"), 
			Color("#7a4a2a"), Color("#33565e"), Color("#9c5f2f"), Color("#6b2f6b"), 
			Color("#c9a227"), Color("#394a3a")], 
		"truck": [Color("#c97a2b"), Color("#2f5f8c"), Color("#7d3b3b"), Color("#4a5a3a"), 
			Color("#8a8f96"), Color("#b8892f")], 
		"bus": [Color("#2f6f9c"), Color("#b23a2f"), Color("#2f7d4f"), Color("#c9a227"), 
			Color("#5a4a8c"), Color("#8c5a2f")], 
		"auto": [Color("#1f7a3a"), Color("#d9a521"), Color("#2f4f7f"), Color("#8c2f2f")], 
		"bike": [Color("#20242b"), Color("#8c2f2f"), Color("#2f4f7f"), Color("#3f6b45")], 
	}
	return palette.get(kind_id, palette["car"])


func _build_body() -> void :
	var color: = Color("#d9d9d9")
	var length: = 4.4
	var width: = 1.8
	var height: = 1.4
	match kind:
		"truck":
			length = 7.5
			width = 2.4
			height = 3.0
		"bus":
			length = 10.5
			width = 2.5
			height = 3.2
		"auto":
			length = 2.7
			width = 1.4
			height = 1.7
		"bike":
			length = 1.9
			width = 0.75
			height = 1.2
		_:
			length = 4.3
			width = 1.8
			height = 1.45

	color = paint

	# Step B of the graphics plan: car paint. A car's paint is a dielectric clear coat over a metallic
	# flake base, so it needs a tighter highlight than a flat plastic box: lower roughness, a higher
	# metallic and a specular lift. The rim term adds the thin bright edge that makes a panel read as
	# painted metal at 8 m. All of it is material-only - no geometry, no extra draw calls - and the
	# cheap version stays on Low so the phone does not pay for it.
	# material parameters are shader uniforms: they cost nothing per frame, so the paint is the same
	# on every tier. What the tiers gate are the expensive things (shadows, reflections, particles).
	var paint_hi: = true
	var body_mat: = StandardMaterial3D.new()
	body_mat.albedo_color = color
	# car paint is a dielectric clear coat, not bare metal: metallic near zero keeps the body's own
	# colour (metal has no diffuse and the car turned grey in the first attempt), while the low
	# roughness and high specular give the tight clear-coat highlight that reads as paint.
	body_mat.metallic = 0.12 if paint_hi else 0.35
	body_mat.roughness = 0.20 if paint_hi else 0.35
	body_mat.metallic_specular = 0.72 if paint_hi else 0.5
	if paint_hi:
		body_mat.rim_enabled = true
		body_mat.rim = 0.22
		body_mat.rim_tint = 0.55
	# the body carries a vertex-colour gradient into its corners; the rest of the car keeps white
	# vertex colours, so only the shaded panels change
	body_mat.vertex_color_use_as_albedo = true
	var glass: = StandardMaterial3D.new()
	# opaque dark windows: see-through glass over a light body washed out to white and read as a hole
	glass.albedo_color = Color(0.07, 0.09, 0.13)
	glass.metallic = 0.3
	glass.roughness = 0.15
	var dark: = StandardMaterial3D.new()
	dark.albedo_color = Color("#101216")
	dark.roughness = 0.8
	var arch: = StandardMaterial3D.new()
	arch.albedo_color = Color("#3d424a")
	arch.roughness = 0.95
	var light: = StandardMaterial3D.new()
	light.albedo_color = Color("#fff3cc")
	light.emission_enabled = true
	light.emission = Color("#fff3cc")
	light.emission_energy_multiplier = 1.2
	var tail: = StandardMaterial3D.new()
	tail.albedo_color = Color("#8c1410")
	tail.emission_enabled = true
	tail.emission = Color("#c02015")
	tail.emission_energy_multiplier = 0.9

	var mb: = MeshBuilder.new()
	mb.begin()
	if kind == "auto":

		mb.box(Vector3(0, 0.55, 0), Vector3(width, 0.9, length * 0.75))
		var rings: Array = []
		for i in range(4):
			var t: = float(i) / 3.0
			rings.append(MeshBuilder.ellipse_ring(
				Vector3(0, 0.95 + 0.42 * sin(PI * t * 0.5), lerpf(length * 0.42, - length * 0.42, t)), 
				width * 0.5 * (0.6 + 0.4 * sin(PI * t)), 0.42, 10, 0.4))
		mb.loft(rings, true, true)
	elif kind == "bus":
		mb.box(Vector3(0, height * 0.55, 0), Vector3(width, height * 0.9, length))
		mb.box(Vector3(0, height * 0.25, 0), Vector3(width * 1.01, 0.35, length * 0.98))
	elif kind == "bike":
		mb.box(Vector3(0, 0.62, 0), Vector3(0.32, 0.3, length * 0.6))
		mb.box(Vector3(0, 0.9, 0.1), Vector3(0.26, 0.22, 0.5))
	elif kind == "truck":
		# Indian goods truck: flat chassis, tall cargo body behind, cab up front.
		mb.box(Vector3(0, height * 0.22, 0), Vector3(width * 0.92, height * 0.10, length * 0.98))
		mb.box(Vector3(0, height * 0.625, length * 0.127), Vector3(width, height * 0.717, length * 0.653))
		_cabin_c = Vector3(0, height * 0.517, - length * 0.333)
		_cabin_s = Vector3(width * 0.96, height * 0.50, length * 0.293)
		mb.box(_cabin_c, _cabin_s)
	else:
		# A car used to be one wide slab with a cabin box on top and its wheels tucked inside the
		# body, so from the side it read as a flat deck with a dark stripe (the parent caught a
		# light grey one in the first frame of the phone recording). Now it is a three-box car:
		# floor lifted off the road, chassis, a low bonnet, a taller cabin and a closed boot.
		var floor_y: = 0.30
		var belt: = 0.88
		var cw: = 1.66
		# upper body runs the whole length; the lower half is built in three pieces so the wheel
		# arches are real openings instead of wheels glued on a flat side
		# 0.4.68: the vertical corners are chamfered, so the body does not end in four razor edges
		if OS.get_environment("IBS_NOCHAMFER") == "1":
			mb.box(Vector3(0, (0.66 + belt) * 0.5, 0), Vector3(cw, belt - 0.66, 4.30))
		elif OS.get_environment("IBS_NOSHADE") == "1":
			mb.box_chamfer(Vector3(0, (0.66 + belt) * 0.5, 0), Vector3(cw, belt - 0.66, 4.30), 0.15)
		else:
			mb.box_chamfer_shaded(Vector3(0, (0.66 + belt) * 0.5, 0), Vector3(cw, belt - 0.66, 4.30), 0.15, 0.88, 6)
		mb.box(Vector3(0, (floor_y + 0.40) * 0.5, 0), Vector3(1.40, 0.10, 4.30))
		# 2 cm proud of the upper body, so no two faces are coplanar and no light crack runs along
		# the flank where the two halves of the body meet
		# the rear segment stops 3 cm short of the rear panel: overlapping it, the two nearly coplanar
		# surfaces fought and left a mottled patch across the boot
		for seg in [[ - 2.15, - 1.67], [ - 0.97, 0.97], [1.67, 2.02]]:
			# the two end segments carry the car's front and rear corners, so they get the chamfer too;
			# square, they crossed the chamfered body and rear panel in a striped patch
			# the panels reach down to 0.20 instead of 0.30, so the body flanks the wheel and the tyre
			# sits inside the arch opening instead of hanging under a flat floor
			var seg_c: = Vector3(0, (0.20 + 0.66) * 0.5, (seg[0] + seg[1]) * 0.5)
			var seg_s: = Vector3(cw + 0.02, 0.66 - 0.20, seg[1] - seg[0])
			if OS.get_environment("IBS_NOCHAMFER") == "1" or seg[1] - seg[0] < 1.0:
				mb.box(seg_c, seg_s)
			else:
				mb.box_chamfer_shaded(seg_c, seg_s, 0.15, 0.88, 6)
		# rear panel closes the boot: the boot lid used to sit on an open body, so the back of every
		# car read as an open crate, and the player follows traffic and looks at that face all day
		# 2 cm narrower than the body: at full width its side faces were coplanar with the body's
		# and z-fought along the rear edge, which is what put a jagged light strip on the back
		# full width plus 1 mm a side: at cw - 0.02 the panel left a 1 cm step on the body's edge,
		# and at exactly cw its side faces were coplanar with the body's and z-fought
		# top stops 5 mm under the boot deck: flush with it, the two top faces were coplanar over a
		# 5 cm strip and showed as a speckled line once the body got vertex colours
		# chamfered like the body: square, its side faces crossed the body's chamfer and showed as a
		# striped patch between the taillights
		# 2 cm proud of the body's rear face: flush at z 2.15 the two rear faces were exactly coplanar
		# and fought across the whole back of the car (the mottled band between the taillights)
		mb.box_chamfer_shaded(Vector3(0, (floor_y + 0.995) * 0.5, 2.11), Vector3(cw + 0.002, 0.995 - floor_y, 0.12), 0.15, 0.88, 4)
		# bonnet and boot are the full body width: at 1.60 they left a 3 cm ledge along each top
		# edge, which showed up as dark notches on the corners
		# the lids start 2 cm inside the body: sitting exactly on the body's top face made two coplanar
		# surfaces, which was invisible while both were one flat colour but showed as a speckled patch
		# once the body got its vertex-colour gradient
		# the lids get the same chamfer as the body: at full width with square corners they poked
		# 15 cm outside the body's chamfered corners, and the two surfaces crossed in a striped patch
		# bonnet drops 10 cm toward the nose and the deck 8 cm toward the tail: three different top
		# heights (bonnet < beltline, deck < beltline, roof highest) is what stops the three-box read
		mb.slab_shaded(Vector3(0, (belt - 0.02 + 0.99) * 0.5, - 1.50), Vector3(cw, 0.99 - belt + 0.02, 1.30), 0.10, 0.0, 0.88, 4)
		mb.slab_shaded(Vector3(0, (belt - 0.02 + 1.00) * 0.5, 1.60), Vector3(cw, 1.00 - belt + 0.02, 0.88), 0.0, 0.08, 0.88, 4)
		# boot lid seam, so the back reads as a closed lid and not a plate lying on a box
		mb.box(Vector3(0, 0.998, 1.16), Vector3(cw * 0.94, 0.02, 0.02))
		# cabin: roof is the same shape as the cabin, no separate plate hanging over the windscreen
		_cabin_c = Vector3(0, (belt + 1.44) * 0.5, 0.08)
		_cabin_s = Vector3(1.52, 1.44 - belt, 2.06)
		if OS.get_environment("IBS_CABINRED") == "1":
			# diagnostic only: the cabin as six separately coloured faces, to name exactly which
			# face is showing where it should not in the rear view
			var c: = _cabin_c
			var hs: = _cabin_s * 0.5
			var faces: = {
				"rear_+z": [Color("#ff0000"), [Vector3( - hs.x, - hs.y, hs.z), Vector3(hs.x, - hs.y, hs.z), Vector3(hs.x, hs.y, hs.z), Vector3( - hs.x, hs.y, hs.z)]], 
				"left_-x": [Color("#00ff00"), [Vector3( - hs.x, - hs.y, - hs.z), Vector3( - hs.x, - hs.y, hs.z), Vector3( - hs.x, hs.y, hs.z), Vector3( - hs.x, hs.y, - hs.z)]], 
				"right_+x": [Color("#0000ff"), [Vector3(hs.x, - hs.y, hs.z), Vector3(hs.x, - hs.y, - hs.z), Vector3(hs.x, hs.y, - hs.z), Vector3(hs.x, hs.y, hs.z)]], 
				"front_-z": [Color("#ffff00"), [Vector3(hs.x, - hs.y, - hs.z), Vector3( - hs.x, - hs.y, - hs.z), Vector3( - hs.x, hs.y, - hs.z), Vector3(hs.x, hs.y, - hs.z)]], 
				"top_+y": [Color("#00ffff"), [Vector3( - hs.x, hs.y, hs.z), Vector3(hs.x, hs.y, hs.z), Vector3(hs.x, hs.y, - hs.z), Vector3( - hs.x, hs.y, - hs.z)]], 
				"bottom_-y": [Color("#ff00ff"), [Vector3( - hs.x, - hs.y, - hs.z), Vector3(hs.x, - hs.y, - hs.z), Vector3(hs.x, - hs.y, hs.z), Vector3( - hs.x, - hs.y, hs.z)]], 
			}
			for fname in faces.keys():
				var col: Color = faces[fname][0]
				var q: Array = faces[fname][1]
				var cm: = MeshBuilder.new()
				cm.begin()
				cm.quad(c + q[0], c + q[1], c + q[2], c + q[3], (q[1] - q[0]).cross(q[3] - q[0]).normalized())
				var m: = StandardMaterial3D.new()
				m.albedo_color = col
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				_commit(cm, m, "CabinDiag_" + fname)
		elif OS.get_environment("IBS_NOCHAMFER") == "1":
			mb.box(_cabin_c, _cabin_s)
		elif OS.get_environment("IBS_NOSHADE") == "1":
			mb.box_chamfer(_cabin_c, _cabin_s, 0.12)
		else:
			# the roof is 16 cm narrower and 14 cm shorter than the beltline: a cabin as wide as the
			# body is the single biggest reason the car read as a stack of rectangles
			# the roof sits 9 cm behind the cabin's centre and is 32 cm shorter, so the windscreen
			# rakes back 25 cm over its height and the rear glass leans forward 7 cm
			mb.box_taper_shaded(_cabin_c, _cabin_s, Vector3(_cabin_s.x - 0.16, _cabin_s.y, _cabin_s.z - 0.32), 0.12, 0.90, 6, Vector3(0, 0, 0.09))
		# door seams and mirrors: at this poly level they are what turns a box into a car
		for side in [-1.0, 1.0]:
			pass
			mb.box(Vector3((cw * 0.5 + 0.07) * side, 0.94, - 0.72), Vector3(0.14, 0.09, 0.05))
		# shoulder crease: a 1.5 cm ridge along the beltline. It catches light as a line down the
		# flank, which is what stops the side reading as one flat slab. Kept shallow on purpose.
		for side in [-1.0, 1.0]:
			mb.box(Vector3((cw * 0.5 + 0.008) * side, belt, 0.0), Vector3(0.02, 0.015, length - 0.3))
		# bumpers: separate bars, 10 cm deep and a shade darker, standing proud of the body at both
		# ends. Without them the front and rear read as flat cut faces.
		var bp: = MeshBuilder.new()
		bp.begin()
		bp.box_chamfer_shaded(Vector3(0, 0.42, - 2.20), Vector3(cw + 0.03, 0.26, 0.10), 0.06, 0.86, 2)
		bp.box_chamfer_shaded(Vector3(0, 0.42, 2.22), Vector3(cw + 0.03, 0.26, 0.10), 0.06, 0.86, 2)
		var bumper_mat: = StandardMaterial3D.new()
		bumper_mat.albedo_color = Color("#34373d")
		bumper_mat.metallic = 0.25
		bumper_mat.roughness = 0.5
		bumper_mat.vertex_color_use_as_albedo = true
		_commit(bp, bumper_mat, "Bumpers")
	_commit(mb, body_mat, "Body")

	var gm: = MeshBuilder.new()
	gm.begin()
	if kind == "bus":
		# one long glass box read as a flat painted slab whenever the camera came close (the parent
		# caught it at 4 m). A row of separate windows with body pillars between them, plus a
		# windscreen, a rear window and a door, makes the side read as a bus at any distance.
		var win_n: = 6
		var span: float = length * 0.72
		var win_len: float = span / float(win_n)
		for side in [-1.0, 1.0]:
			for i in range(win_n):
				var wz: float = - span * 0.5 + (float(i) + 0.5) * win_len
				gm.box(Vector3(width * 0.5 * side, height * 0.70, wz), 
					Vector3(0.035, 0.62, win_len * 0.80))
		# windscreen and rear window
		gm.box(Vector3(0, height * 0.70, - length * 0.5 + 0.035), Vector3(width * 0.86, 0.74, 0.05))
		gm.box(Vector3(0, height * 0.70, length * 0.5 - 0.035), Vector3(width * 0.80, 0.60, 0.05))
		# passenger door on the kerb side, ahead of the windows
		gm.box(Vector3( - width * 0.5, height * 0.50, - length * 0.40), Vector3(0.035, 1.35, 0.95))
	elif kind == "auto":
		gm.box(Vector3(0, 1.35, - length * 0.1), Vector3(width * 0.75, 0.5, length * 0.45))
	elif kind == "bike":
		gm.box(Vector3(0, 0.98, -0.2), Vector3(0.2, 0.16, 0.06))
	elif kind == "truck" or kind == "car":
		_windows(gm)
	_commit(gm, glass, "Glass")

	var dm: = MeshBuilder.new()
	dm.begin()
	if kind == "bike":
		dm.torus(Vector3(0, 0.32, length * 0.36), Vector3.RIGHT, 0.26, 0.06, 12, 6)
		dm.torus(Vector3(0, 0.32, - length * 0.36), Vector3.RIGHT, 0.26, 0.06, 12, 6)
		dm.tube(Vector3(0, 0.32, -0.2), Vector3(0, 0.8, 0.2), 0.04, 0.04, 6)
	else:
		# tyre radius is big_r + small_r: at 0.3 + 0.11 the wheels hung 9 cm below the road and
		# swallowed the body from the side. 0.24 + 0.09 = 0.33 outer, sitting exactly on y = 0.
		var big: = 0.24
		var small: = 0.09
		var wy: = 0.33
		var wheels: Array = []
		if kind == "auto":
			wheels = [Vector3( - width * 0.5, wy, length * 0.3), Vector3(width * 0.5, wy, length * 0.3), 
				Vector3(0, wy, - length * 0.36)]
		elif kind == "bus" or kind == "truck":
			wheels = [Vector3( - width * 0.45, wy, length * 0.33), Vector3(width * 0.45, wy, length * 0.33), 
				Vector3( - width * 0.45, wy, - length * 0.32), Vector3(width * 0.45, wy, - length * 0.32)]
		elif kind == "car":
			# the parent's complaint was "4 pahiye bahar nikle hue": wheels sat outside the body.
			# Now they sit under it, so the body covers the top of each wheel like an arch does.
			wheels = [Vector3( - 0.70, wy, 1.32), Vector3(0.70, wy, 1.32), 
				Vector3( - 0.70, wy, - 1.32), Vector3(0.70, wy, - 1.32)]
		else:
			wheels = [Vector3( - width * 0.47, wy, length * 0.30), Vector3(width * 0.47, wy, length * 0.30), 
				Vector3( - width * 0.47, wy, - length * 0.30), Vector3(width * 0.47, wy, - length * 0.30)]
		# door seams in the dark material so they read as panel gaps and not as scratches. They were
		# indented into the else-branch of the wheel table, so they were never built for a car at all.
		if kind == "car":
			for side in [-1.0, 1.0]:
				for dz in [ - 0.62, 0.30]:
					dm.box(Vector3(0.842 * side, 0.60, dz), Vector3(0.012, 0.44, 0.022))
			# shut lines: a bonnet is a separate panel from the wing and the boot is separate from the
			# rear quarter, and that gap is what the eye uses to read a car instead of a moulded block.
			# Three thin strips on the top surfaces, 8 mm deep so they catch a shadow line at 8 m.
			dm.box(Vector3(0, 0.986, - 0.97), Vector3(1.52, 0.010, 0.020))
			dm.box(Vector3(0, 0.880, - 2.06), Vector3(1.52, 0.010, 0.020))
			dm.box(Vector3(0, 0.990, 1.16), Vector3(1.52, 0.010, 0.020))
			# sill line along the bottom of the doors, so the flank has a lower edge too
			for side in [-1.0, 1.0]:
				dm.box(Vector3(0.836 * side, 0.34, - 0.15), Vector3(0.012, 0.014, 2.30))
		for w in wheels:
			dm.torus(w, Vector3.RIGHT, big, small, 10, 6)
			# a bare torus is a ring with a hole through it; the disc fills the hole so a wheel
			# reads as a wheel and not as a black donut
			dm.tube(Vector3(w.x - 0.035, w.y, w.z), Vector3(w.x + 0.035, w.y, w.z), big + small * 0.55, big + small * 0.55, 10)
			_wheel_r = big + small
		if kind == "truck":
			# a plain cargo box read as a floating slab; ribs and a skirt give the side some structure
			for side in [-1.0, 1.0]:
				for i in range(4):
					var ry: float = height * (0.35 + 0.16 * float(i))
					dm.box(Vector3(width * 0.5 * side, ry, length * 0.127), 
						Vector3(0.03, 0.05, length * 0.64))
	_commit(dm, dark, "Wheels")
	if kind == "car":
		# the dark cavity box is gone: it painted the opening black and made it read as a hole.
		# The arch is now a round lip on the body's flank instead, and the shadow comes from lighting.
		var lm2: = MeshBuilder.new()
		lm2.begin()
		for wz in [1.32, - 1.32]:
			lm2.arch_lip(Vector3(0, 0.315, wz), _wheel_r + 0.012, _wheel_r + 0.058, 0.834, 12, 0.88)
		# plain body-coloured material: with body_mat's vertex colours the lip came out dark red
		var lip_mat: = StandardMaterial3D.new()
		lip_mat.albedo_color = color
		lip_mat.metallic = 0.35
		lip_mat.roughness = 0.35
		_commit(lm2, lip_mat, "ArchLips")

	if kind == "car":
		# Wheels read as flat black discs from behind, which is the one car part the player looks at
		# all day. A rim face with five spokes and a hub gives the wheel something to catch light on.
		# One extra mesh per car, everything else unchanged.
		var rm: = MeshBuilder.new()
		rm.begin()
		for w in [Vector3( - 0.70, 0.33, 1.32), Vector3(0.70, 0.33, 1.32), 
			Vector3( - 0.70, 0.33, - 1.32), Vector3(0.70, 0.33, - 1.32)]:
			var out_x: float = w.x + signf(w.x) * 0.092
			# rim face, sunk 1 cm into the tyre so the tyre wall still shows as a black ring
			rm.disc(Vector3(out_x, w.y, w.z), Vector3.RIGHT, _wheel_r * 0.62, 12)
			# five spokes, radial in the wheel's own plane (a box rotated about the axle)
			for k in range(5):
				var ang: float = TAU * float(k) / 5.0 + 0.3
				var rad: float = _wheel_r * 0.34
				var spoke_b: = Basis(Vector3.RIGHT, ang)
				rm.box(Vector3(out_x + signf(w.x) * 0.006, w.y + cos(ang) * rad, w.z + sin(ang) * rad), 
					Vector3(0.012, _wheel_r * 0.52, 0.042), spoke_b)
			# hub cap
			rm.disc(Vector3(out_x + signf(w.x) * 0.012, w.y, w.z), Vector3.RIGHT, _wheel_r * 0.16, 8)
		var rim_mat: = StandardMaterial3D.new()
		rim_mat.albedo_color = Color("#b6bcc2")
		rim_mat.metallic = 0.65
		rim_mat.roughness = 0.34
		_commit(rm, rim_mat, "Rims")

	var front: = - length * 0.5
	# lamp height follows the body, capped so a 3 m truck does not wear its lights at waist height
	var ly: = 0.80 if kind == "car" else minf(height * 0.42, 1.05)
	var lm: = MeshBuilder.new()
	lm.begin()
	# side was already scaled here and then multiplied again, which pulled both lamps to the middle of the nose
	if kind == "car":
		for side in [-1.0, 1.0]:
			lm.box(Vector3(0.55 * side, 0.78, front + 0.005), Vector3(0.26, 0.10, 0.03))
	else:
		for side in [-1.0, 1.0]:
			lm.box(Vector3(width * 0.35 * side, ly, front + 0.02), Vector3(0.3, 0.16, 0.06))
	_commit(lm, light, "Lights")
	var tm: = MeshBuilder.new()
	tm.begin()
	if kind == "car":
		for side in [-1.0, 1.0]:
			# after the winding fix the body correctly hides the lamp boxes, which used to show
			# through its inside-out rear face: the taillights now sit 3 cm proud of the panel
			tm.box(Vector3(0.62 * side, ly, - front), Vector3(0.32, 0.12, 0.06))
	else:
		for side in [-1.0, 1.0]:
			tm.box(Vector3(width * 0.34 * side, ly, - front - 0.02), Vector3(0.26, 0.14, 0.05))
	_commit(tm, tail, "Taillights")


func _commit(mb: MeshBuilder, mat: Material, node_name: String) -> void :
	var mi: = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mb.commit(mat)
	add_child(mi)


func update_vehicle(delta: float, target_speed: float) -> void :
	speed = lerpf(speed, target_speed, clampf(delta * 3.0, 0.0, 1.0))
	stopped = speed < 0.4
	if total_len < 0.5:
		return
	dist = fposmod(dist + speed * delta, total_len)
	var p: = _pos_at(dist)
	var ahead: = _pos_at(fposmod(dist + 2.5, total_len))
	var dir: = (ahead - p)
	if dir.length() > 0.001:
		var yaw: = atan2(dir.x, dir.z)
		rotation.y = yaw
	position = p
	_spin += speed * delta / maxf(_wheel_r, 0.1)
	_bob += delta

	rotation.z = sin(_bob * 2.0) * 0.004


func _pos_at(d: float) -> Vector3:
	if circuit.size() < 2:
		return Vector3.ZERO
	var dd: = clampf(d, 0.0, total_len)
	var lo: = 0
	var hi: = cumulative.size() - 1
	while lo < hi - 1:
		var mid: = int((lo + hi) / 2)
		if cumulative[mid] <= dd:
			lo = mid
		else:
			hi = mid
	var seg_len: float = cumulative[lo + 1] - cumulative[lo]
	var t: = 0.0 if seg_len < 0.0001 else (dd - cumulative[lo]) / seg_len
	return circuit[lo].lerp(circuit[lo + 1], t)


func distance_along() -> float:
	return dist
