class_name BikeModel
extends Node3D








var bike_id: = ""
var params: Dictionary = {}
var paint_color: = Color("#1f6feb")
var wheel_style: = "alloy"
var sticker: = "none"

var lean_pivot: Node3D
var steer_pivot: Node3D
var front_wheel: Node3D
var rear_wheel: Node3D
var rider: Node3D
var headlight: Node3D
var taillight: Node3D
var headlight_spot: SpotLight3D
var fp_hands: Node3D

var _paint_mats: Array[StandardMaterial3D] = []
var _light_mat: StandardMaterial3D
var _tail_mat: StandardMaterial3D

var _front_r: = 0.32
var _rear_r: = 0.32
var _wb: = 1.35
var _seat_h: = 0.8
var _bar_y: = 1.0
var _bar_z: = -0.5
var _grip_x: = 0.34
var _peg: = Vector3(0.22, 0.35, 0.12)
var _tank_w: = 0.3
var _tank_h: = 0.3
var _fairing: = 0.0
var _exhaust: = 0.3
var _rake: = 0.18


static func create(bike: Dictionary, paint: Color, wheel: String, sticker_id: = "none") -> BikeModel:
	var m: = BikeModel.new()
	m.bike_id = String(bike.get("id", "gully_100"))
	m.params = bike.get("model", {})
	m.paint_color = paint
	m.wheel_style = wheel
	m.sticker = sticker_id
	m._setup_params()
	if not m._try_glb():
		m._build()
	m._build_contact_shadow()
	return m




func _build_contact_shadow() -> void :
	if OS.get_environment("IBS_NOBLOB") == "1":
		return
	# At midday the sun is almost overhead, so the real shadow hides under the bike and the bike
	# reads as floating. That is what this patch is for - but it was three flat concentric discs,
	# each at ONE alpha across the whole disc, so the edge was hard and the parent read it as an
	# oval halo painted on the road, not as shade. A contact shadow has to FADE: this is one quad
	# with a generated alpha texture, dark right under the wheels and the engine, gone by the edge.
	# Same cost class as before (one draw call, one 64x128 texture, no light, no shadow map).
	var W: int = 64
	var H: int = 128
	var img: = Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in range(H):
		for x in range(W):
			# quad is 1.15 m across x and 2.55 m along z; uv 0..1 both ways
			var u: float = (float(x) + 0.5) / float(W) * 2.0 - 1.0
			var v: float = (float(y) + 0.5) / float(H) * 2.0 - 1.0
			# the body: an ellipse, soft edge, so the falloff is over ~35% of the radius
			var r: float = sqrt(u * u * 1.0 + v * v * 0.62)
			var a: float = clampf(1.0 - r, 0.0, 1.0)
			a = pow(a, 1.5) * 0.30
			# the two tyres sit on the road: darker, and tighter, than the body between them
			for wz: float in [ - 0.66, 0.52]:
				var dx: float = u / 0.42
				var dz: float = (v - wz) / 0.20
				var d: float = sqrt(dx * dx + dz * dz)
				a += pow(clampf(1.0 - d, 0.0, 1.0), 2.0) * 0.20
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, minf(a, 0.46)))
	var tex: = ImageTexture.create_from_image(img)
	var quad: = QuadMesh.new()
	quad.size = Vector2(1.35, 2.90)
	var mat: = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 1)
	mat.albedo_texture = tex
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if OS.get_environment("IBS_BLOBDEBUG") == "1":
		mat.albedo_color = Color(1, 0, 0, 1)
	quad.material = mat
	var mi: = MeshInstance3D.new()
	mi.name = "ContactShadow"
	mi.mesh = quad
	mi.rotation = Vector3( - PI * 0.5, 0.0, 0.0)
	mi.position = Vector3(0.0, 0.03, - 0.30)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _try_glb() -> bool:
	var path: = "res://assets/bikes/%s.glb" % bike_id
	if not ResourceLoader.exists(path):
		return false
	var packed: PackedScene = load(path)
	if packed == null:
		return false
	lean_pivot = Node3D.new()
	lean_pivot.name = "LeanPivot"
	add_child(lean_pivot)
	var inst: Node3D = packed.instantiate()
	lean_pivot.add_child(inst)
	if not _fit_model(inst):
		# not a usable bike in game space: drop it and let _build() make the bike procedurally
		lean_pivot.free()
		lean_pivot = null
		return false
	_collect_glb_materials(inst)

	var steer_node: Node3D = inst.find_child("Steer", true, false)
	var fw: Node3D = inst.find_child("Wheel_Front", true, false)
	var rw: Node3D = inst.find_child("Wheel_Rear", true, false)
	if OS.get_cmdline_user_args().has("nopivot"):
		steer_pivot = steer_node if steer_node else lean_pivot
		front_wheel = fw
		rear_wheel = rw
	else:
		steer_pivot = _pivot_at(steer_node, lean_pivot, lean_pivot, true) if steer_node else lean_pivot
		front_wheel = _pivot_at(fw, lean_pivot, lean_pivot, false) if fw else null
		rear_wheel = _pivot_at(rw, lean_pivot, lean_pivot, false) if rw else null
	_add_bar_detail()
	rider = inst.find_child("Rider", true, false)
	if rider == null:
		rider = inst
	var fw0: = inst.find_child("Wheel_Front", true, false) as Node3D
	var rw0: = inst.find_child("Wheel_Rear", true, false) as Node3D
	var st0: = inst.find_child("Steer", true, false) as Node3D
	_build_fp_hands(st0)
	# The baked rider cannot be re-posed (single static mesh, joints baked straight) and in most
	# files it does not even sit on the bike. Build the rider from the bike's own measurements and
	# hide the baked one. IBS_RIDER=glb keeps the baked rider for an A/B.
	# The glb's own rider is a T-pose mannequin baked into a single mesh: it cannot be posed, it
	# lies over the bike like a capsule, and its head is a plain sphere. `_build_posed_rider` tried
	# to replace it but never ran, because the wheel and steer nodes have already been re-parented
	# onto the lean pivot by this point and `inst.find_child` came back null (proven with
	# IBS_RIDERINFO). Hide the baked rider and build the same posed rider the procedural path uses,
	# from the bike's own measurements, so both paths give one shape.
	var baked: = inst.find_child("Rider", true, false) as Node3D
	if OS.get_environment("IBS_RIDER") == "glb":
		pass
	elif baked:
		baked.visible = false
		_build_rider(lean_pivot)


	var lens: Node3D = inst.find_child("HeadlampLens", true, false)
	headlight = lens if lens else inst
	headlight_spot = SpotLight3D.new()
	headlight_spot.spot_range = 55.0
	headlight_spot.spot_angle = 34.0
	headlight_spot.light_energy = 0.0
	headlight_spot.light_color = Color("#fff3d6")
	headlight_spot.shadow_enabled = false
	headlight.add_child(headlight_spot)
	# the lens node sits at the bike origin, so the spot was starting on the tarmac: the beam lit
	# the air and the road ahead stayed black. Put it at lamp height and aim it slightly down.
	headlight_spot.position = Vector3(0, 0.86, -0.5)
	headlight_spot.rotation_degrees = Vector3( - 5.0, 0.0, 0.0)

	var tl: Node3D = inst.find_child("Tail", true, false)
	taillight = tl if tl else null
	_build_fp_hands(null)
	set_paint(paint_color)
	return true




func _build_fp_hands(_steer_node: Node3D) -> void :
	# In first person the rider mesh is hidden so the head does not block the view, which left the
	# camera floating above the bars with nothing in frame. These forearms and gloves put hands on
	# the grips in every first-person mode. They hang off the steer pivot, so they turn with the bars.
	# The grips are the ones _add_bar_detail() draws at (_grip_x, _bar_y, _bar_z); measuring the
	# steer node instead gave an empty box on the glb bikes that carry no meshes under Steer.
	var hand_x: = _grip_x
	var hand_y: = _bar_y
	var hand_z: = _bar_z
	var pal: = _rider_palette()
	var sleeve_col: Color = pal["jacket"].lightened(0.22)
	var sleeve: = _mat(sleeve_col, 0.02, 0.6)
	var glove: = _mat(Color(0.32, 0.19, 0.10), 0.0, 0.5)
	var glove_dark: = _mat(Color(0.24, 0.14, 0.075), 0.0, 0.5)
	fp_hands = Node3D.new()
	fp_hands.name = "FPHands"
	# bike-local space, the same space _add_part() takes: parenting to the steer pivot put the hands
	# two metres in the air because that pivot carries the glb's own transform.
	lean_pivot.add_child(fp_hands)
	for sgn in [ - 1.0, 1.0]:
		var hx: float = sgn * hand_x
		# forearm: from below and behind the camera line, up to the wrist, so it enters the frame
		# from the bottom instead of hanging in the air beside the bar
		var am: = MeshBuilder.new()
		am.begin()
		am.tube(Vector3(hx * 0.88, hand_y - 0.34, hand_z + 0.22), Vector3(hx, hand_y - 0.03, hand_z + 0.10), 0.058, 0.044, 10)
		_add_mesh(fp_hands, am.commit(sleeve), "FPForearm")
		# palm: sits on top of the grip, long axis along the bar
		var pm: = MeshBuilder.new()
		pm.begin()
		pm.box(Vector3(hx, hand_y + 0.035, hand_z + 0.02), Vector3(0.135, 0.085, 0.185))
		_add_mesh(fp_hands, pm.commit(glove), "FPPalm")
		# four fingers: each one is two short segments that curl over the front of the grip, so the
		# grip is visibly inside a hand and not just next to a block
		for f in range(4):
			var fz: float = hand_z - 0.055 + float(f) * 0.058
			var fm: = MeshBuilder.new()
			fm.begin()
			fm.box(Vector3(hx + sgn * 0.045, hand_y + 0.005, fz), Vector3(0.075, 0.062, 0.040))
			fm.box(Vector3(hx + sgn * 0.012, hand_y - 0.055, fz), Vector3(0.050, 0.070, 0.036))
			_add_mesh(fp_hands, fm.commit(glove_dark), "FPFinger")
		# thumb wraps the near side of the grip
		var tm: = MeshBuilder.new()
		tm.begin()
		tm.tube(Vector3(hx - sgn * 0.055, hand_y + 0.03, hand_z + 0.10), Vector3(hx - sgn * 0.075, hand_y - 0.03, hand_z - 0.02), 0.030, 0.024, 8)
		_add_mesh(fp_hands, tm.commit(glove), "FPThumb")
	fp_hands.visible = false


func set_fp_view(on: bool, hide_forearm: bool = false) -> void :
	if fp_hands == null:
		return
	fp_hands.visible = on
	# the closest camera sits right behind the arms, so there they read as dark wedges in the
	# corners and steal attention from the road. Hands stay, forearms go in that one mode.
	for n in fp_hands.get_children():
		if str(n.name).begins_with("FPForearm"):
			(n as Node3D).visible = not hide_forearm


func _add_part(mesh: Mesh, mat: Material, root_xf: Transform3D) -> void :
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steer_pivot.add_child(mi)
	mi.transform = steer_pivot.transform.affine_inverse() * root_xf


func _add_bar_detail() -> void :
	# the GLB handlebar is one plain bar; in handlebar / helmet view it reads as a grey slab.
	# these parts are built in bike-local space and re-parented onto the steer pivot so they turn
	# with the bars.
	if steer_pivot == null or steer_pivot == lean_pivot:
		return
	var rubber: = StandardMaterial3D.new()
	rubber.albedo_color = Color("#151517")
	rubber.roughness = 0.9
	var chrome: = StandardMaterial3D.new()
	chrome.albedo_color = Color("#c3c8cf")
	chrome.metallic = 0.85
	chrome.roughness = 0.3
	var glass: = StandardMaterial3D.new()
	glass.albedo_color = Color("#93a8bd")
	glass.metallic = 0.9
	glass.roughness = 0.1
	var by: = _bar_y
	var bz: = _bar_z
	var gx: = _grip_x
	for sgn in [ - 1.0, 1.0]:
		var grip: = CylinderMesh.new()
		grip.top_radius = 0.031
		grip.bottom_radius = 0.031
		grip.height = 0.13
		grip.radial_segments = 10
		_add_part(grip, rubber, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), 
			Vector3(sgn * (gx - 0.03), by, bz)))
		var cap: = CylinderMesh.new()
		cap.top_radius = 0.036
		cap.bottom_radius = 0.036
		cap.height = 0.025
		cap.radial_segments = 10
		_add_part(cap, chrome, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), 
			Vector3(sgn * (gx + 0.045), by, bz)))
		var lever: = BoxMesh.new()
		lever.size = Vector3(0.13, 0.014, 0.03)
		var lb: = Basis(Vector3(0, 1, 0), sgn * - 0.22)
		_add_part(lever, chrome, Transform3D(lb, Vector3(sgn * (gx - 0.11), by - 0.008, bz - 0.05)))
		var stalk: = CylinderMesh.new()
		stalk.top_radius = 0.008
		stalk.bottom_radius = 0.01
		stalk.height = 0.15
		stalk.radial_segments = 8
		var sb: = Basis(Vector3(0, 0, 1), sgn * - 0.30)
		_add_part(stalk, chrome, Transform3D(sb, Vector3(sgn * (gx - 0.055), by + 0.072, bz - 0.07)))
		var head: = BoxMesh.new()
		head.size = Vector3(0.085, 0.06, 0.012)
		var hb: = Basis(Vector3(0, 1, 0), sgn * 0.26) * Basis(Vector3(1, 0, 0), -0.14)
		_add_part(head, glass, Transform3D(hb, Vector3(sgn * (gx + 0.015), by + 0.148, bz - 0.075)))


func _rel_xform(node: Node3D, root: Node3D) -> Transform3D:
	var t: = Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


func _pivot_at(node: Node3D, parent: Node3D, root: Node3D, top_pivot: bool) -> Node3D:
	if node == null:
		return null
	var box: = _node_aabb(node, root)
	var centre: = box.get_center()
	if top_pivot:
		centre.y = box.end.y - box.size.y * 0.25
	var node_xf: = _rel_xform(node, root)
	var pivot: = Node3D.new()
	pivot.name = "Pivot_" + String(node.name)
	parent.add_child(pivot)
	pivot.transform = Transform3D(Basis.IDENTITY, node_xf * centre)
	node.reparent(pivot, false)
	node.transform = pivot.transform.affine_inverse() * node_xf
	return pivot


func _node_aabb(node: Node3D, root: Node3D) -> AABB:
	var box: = AABB()
	var first: = true
	for c in node.find_children("*", "MeshInstance3D", true, false):
		var mi: = c as MeshInstance3D
		if mi.mesh == null:
			continue
		var b: AABB = _rel_xform(mi, root) * mi.get_aabb()
		if first:
			box = b
			first = false
		else:
			box = box.merge(b)
	if first:
		return AABB(Vector3.ZERO, Vector3(0.1, 0.1, 0.1))
	return box


func _collect_glb_materials(node: Node) -> void :
	for c in node.get_children():
		if c is MeshInstance3D:
			var mi: = c as MeshInstance3D
			var mesh: = mi.mesh
			if mesh == null:
				continue
			for i in range(mesh.get_surface_count()):
				var mat: = mi.get_active_material(i)
				if mat is StandardMaterial3D:
					var sm: = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					mi.set_surface_override_material(i, sm)
					var nm: = String(sm.resource_name)
					if nm.begins_with("Paint"):
						_paint_mats.append(sm)
					elif nm.begins_with("Lamp"):
						_light_mat = sm
					elif nm.begins_with("Tail"):
						_tail_mat = sm
					elif nm.begins_with("Cloth_") or nm.begins_with("Gloves") or nm.begins_with("Boots"):
						_rider_look(sm, nm)
		_collect_glb_materials(c)


func _rider_look(sm: StandardMaterial3D, nm: String) -> void :
	# the glb rider came in as one pale grey mannequin (jersey 0.35/0.40/0.51 linear = light
	# blue-grey). glb albedo is linear, so these are linear values: dark jacket, dark denim,
	# near-black boots and gloves, which is what makes the rider read as a person on the bike.
	match nm:
		"Cloth_Jersey":
			sm.albedo_color = Color(0.165, 0.028, 0.032)
			sm.roughness = 0.62
		"Cloth_Jeans":
			sm.albedo_color = Color(0.105, 0.128, 0.190)
			sm.roughness = 0.85
		"Gloves":
			sm.albedo_color = Color(0.012, 0.012, 0.015)
			sm.roughness = 0.55
		"Boots":
			sm.albedo_color = Color(0.009, 0.009, 0.011)
			sm.roughness = 0.50


# The glb rider is one baked static mesh: knees and elbows are baked nearly straight, so it reads
# as a mannequin and cannot be re-posed. This builds a rider whose joints are placed from anchors
# measured off the glb rider itself (boot soles, hands on the grips, helmet top), so it sits on any
# glb bike and gets a real seated posture: knees ~95 deg, elbows ~120 deg, torso leaning forward.
func _build_posed_rider(parent: Node3D, fw: Node3D, rw: Node3D, steer: Node3D) -> bool :
	if OS.get_environment("IBS_RIDERINFO") == "1":
		print("RIDERINFO enter fw=", fw, " rw=", rw, " steer=", steer)
	if fw == null or rw == null or steer == null:
		if OS.get_environment("IBS_RIDERINFO") == "1":
			print("RIDERINFO bail: null node")
		return false
	var bf: = _model_bounds(fw)
	var br: = _model_bounds(rw)
	var bs: = _model_bounds(steer)
	if bf.size == Vector3.ZERO or br.size == Vector3.ZERO or bs.size == Vector3.ZERO:
		if OS.get_environment("IBS_RIDERINFO") == "1":
			print("RIDERINFO bail: empty bounds bf=", bf, " br=", br, " bs=", bs)
		return false
	# measured off the bike, not off a rider mesh: these hold for any bike in the game
	var wheel_r: = bf.size.y * 0.5
	var rear_z: = br.get_center().z
	var hip: = Vector3(0.0, wheel_r + 0.55, rear_z - 0.45)
	var shoulder: = Vector3(0.0, hip.y + 0.55, hip.z - 0.14)
	var head_c: = Vector3(0.0, hip.y + 0.68, shoulder.z - 0.03)
	var hand_x: = bs.size.x * 0.40
	var hand_y: = bs.end.y - 0.17
	var hand_z: = bs.end.z - 0.10
	if OS.get_environment("IBS_RIDERINFO") == "1":
		print("RIDERINFO wheel_r=", wheel_r, " hip=", hip, " shoulder=", shoulder, " hand=(", hand_x, ",", hand_y, ",", hand_z, ") bf=", bf, " br=", br, " bs=", bs)
	if hand_y < hip.y + 0.05 or hand_z > hip.z:
		if OS.get_environment("IBS_RIDERINFO") == "1":
			print("RIDERINFO bail: hand_y ", hand_y, " < ", hip.y + 0.05, " or hand_z ", hand_z, " > ", hip.z)
		return false

	var pal: = _rider_palette()
	var jacket: = _mat(pal["jacket"], 0.02, 0.6)
	var jeans: = _mat(pal["jeans"], 0.0, 0.85)
	var skin: = _mat(Color(0.36, 0.22, 0.145), 0.0, 0.7)
	var dark: = _mat(Color(0.012, 0.012, 0.015), 0.0, 0.55)
	var helmet: = _mat(pal["helmet"], 0.35, 0.25)
	var visor: = _emissive(Color(0.02, 0.03, 0.05), 0.2)

	# torso: hip -> shoulder, with a chest cap and shoulder caps so it is not a bare tube
	var tm: = MeshBuilder.new()
	tm.begin()
	tm.tube(hip, shoulder, 0.150, 0.170, 12)
	tm.sphere(shoulder + Vector3(0, -0.02, 0.01), 0.170, 12, 8, Vector3(1.05, 0.85, 0.95))
	tm.sphere(hip, 0.150, 12, 8, Vector3(1.0, 0.8, 0.95))
	for side in [-1.0, 1.0]:
		tm.sphere(shoulder + Vector3(0.155 * side, -0.03, 0.0), 0.080, 10, 8)
	_add_mesh(parent, tm.commit(jacket), "RiderTorso")

	# arms: shoulder -> elbow (out and down) -> hand on the grip. The elbow offset is what makes the
	# arm read as bent instead of a stick.
	var am: = MeshBuilder.new()
	am.begin()
	for side in [-1.0, 1.0]:
		var sp: = shoulder + Vector3(0.155 * side, -0.03, 0.0)
		var hp: = Vector3(hand_x * side, hand_y, hand_z)
		var elbow: = sp.lerp(hp, 0.48) + Vector3(0.105 * side, 0.035, 0.05)
		am.tube(sp, elbow, 0.064, 0.054, 10)
		am.sphere(elbow, 0.056, 10, 6)
		am.tube(elbow, hp, 0.052, 0.042, 10)
	_add_mesh(parent, am.commit(jacket), "RiderArms")

	# legs: hip -> knee (forward) -> ankle on the peg, knee at about 95 degrees
	var lm: = MeshBuilder.new()
	lm.begin()
	for side in [-1.0, 1.0]:
		var hip_p: = hip + Vector3(0.10 * side, -0.03, 0.01)
		var knee: = Vector3(0.20 * side, hip.y - 0.235, hip.z - 0.30)
		var ankle: = Vector3(0.20 * side, wheel_r * 0.95 + 0.06, hip.z - 0.20)
		lm.tube(hip_p, knee, 0.092, 0.076, 10)
		lm.sphere(knee, 0.076, 10, 6)
		lm.tube(knee, ankle, 0.070, 0.056, 10)
	_add_mesh(parent, lm.commit(jeans), "RiderLegs")

	var bm: = MeshBuilder.new()
	bm.begin()
	for side in [-1.0, 1.0]:
		bm.box(Vector3(0.20 * side, wheel_r * 0.95 + 0.045, hip.z - 0.25), Vector3(0.115, 0.105, 0.245))
	_add_mesh(parent, bm.commit(dark), "RiderBoots")

	var gm: = MeshBuilder.new()
	gm.begin()
	for side in [-1.0, 1.0]:
		gm.box(Vector3(hand_x * side, hand_y, hand_z), Vector3(0.075, 0.085, 0.115))
	_add_mesh(parent, gm.commit(dark), "RiderGloves")

	var hm: = MeshBuilder.new()
	hm.begin()
	hm.sphere(head_c, 0.148, 14, 10, Vector3(1.0, 1.06, 1.1))
	_add_mesh(parent, hm.commit(helmet), "RiderHelmet")

	var vm: = MeshBuilder.new()
	vm.begin()
	vm.sphere(head_c + Vector3(0, 0.0, -0.10), 0.118, 12, 8, Vector3(1.0, 0.72, 0.5))
	_add_mesh(parent, vm.commit(visor), "RiderVisor")

	var nm: = MeshBuilder.new()
	nm.begin()
	nm.tube(head_c + Vector3(0, 0.09, 0.03), shoulder + Vector3(0, 0.03, -0.01), 0.058, 0.070, 8)
	_add_mesh(parent, nm.commit(skin), "RiderNeck")
	return true


func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n as MeshInstance3D
	for c in n.get_children():
		var r: = _find_mesh(c)
		if r:
			return r
	return null


func _acc_transform(n: Node) -> Transform3D:
	var t: = Transform3D.IDENTITY
	var cur: = n
	while cur is Node3D:
		t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


func _slab_mean(verts: Array, pred: Callable) -> Vector3:
	var s: = Vector3.ZERO
	var n: = 0
	for p in verts:
		if pred.call(p):
			s += p
			n += 1
	if n == 0:
		return Vector3.ZERO
	return s / float(n)


# Seven of the eight bike glbs are authored in another frame: the model lies on its side in game, the
# origin sits at the top and stray geometry hangs below the wheels. Instead of hand-fixing seven files,
# read the frame off the bike itself: the wheelbase gives forward, the wheels' thin axis gives lateral,
# the handlebars sitting above the wheels give up. Then stand the model up, drop it on the road and
# reject the file if what is left still does not measure like a bike (that bike is then built from
# parameters instead, so every bike in the game renders something correct).
func _fit_model(inst: Node3D) -> bool :
	var fw: = inst.find_child("Wheel_Front", true, false) as Node3D
	var rw: = inst.find_child("Wheel_Rear", true, false) as Node3D
	var steer: = inst.find_child("Steer", true, false) as Node3D
	if fw == null or rw == null:
		return false
	var bf: = _model_bounds(fw)
	var br: = _model_bounds(rw)
	if bf.size == Vector3.ZERO or br.size == Vector3.ZERO:
		return false
	var f: = (br.get_center() - bf.get_center())
	if f.length() < 0.3:
		return false
	f = f.normalized()
	# the axle is the axis the wheel is thinnest along
	var thin: = 0
	if bf.size.y < bf.size[thin]:
		thin = 1
	if bf.size.z < bf.size[thin]:
		thin = 2
	var a: = Vector3.ZERO
	a[thin] = 1.0
	var wheel_mid: = (bf.get_center() + br.get_center()) * 0.5
	var steer_mid: = _model_bounds(steer).get_center() if steer else wheel_mid + Vector3(0, 0.4, 0)
	# the sign of the axle is free: keep the one that puts the handlebars above the wheels
	var u: = f.cross(a)
	if steer_mid.dot(u) < wheel_mid.dot(u):
		a = -a
		u = f.cross(a)
	if u.length() < 0.3:
		return false
	u = u.normalized()
	var basis: = Basis(a, u, f)
	if basis.determinant() < 0.0:
		return false
	inst.basis = basis.transposed()
	var box: = _model_bounds(inst)
	if box.size == Vector3.ZERO:
		return false
	if box.size.x > 1.35 or box.size.y > 1.95 or box.size.y < 0.75 or box.size.z < 1.55 or box.size.z > 2.9:
		return false
	# sit it on the road and centre the wheelbase
	inst.position -= Vector3(box.get_center().x, box.position.y, box.get_center().z)
	# the wheels are the honest test: once the model is stood up both wheels must sit at the same
	# height, one wheel radius above the road, with the wheelbase running along z. A file whose
	# geometry is scrambled fails here and is built from parameters instead of being shown broken.
	var bf2: = _model_bounds(fw)
	var br2: = _model_bounds(rw)
	if bf2.size == Vector3.ZERO or br2.size == Vector3.ZERO:
		return false
	var wheel_r: = (bf2.size.y + br2.size.y) * 0.25
	if absf(bf2.get_center().y - br2.get_center().y) > 0.10:
		return false
	if absf(bf2.get_center().y - wheel_r) > 0.22 or absf(br2.get_center().y - wheel_r) > 0.22:
		return false
	if absf(bf2.get_center().z - br2.get_center().z) < 1.1:
		return false
	if absf(bf2.get_center().x - br2.get_center().x) > 0.15:
		return false
	print("FIT ", inst.name, " dims=", box.size.snapped(Vector3(0.01, 0.01, 0.01)), " wheels=", bf2.get_center().snapped(Vector3(0.01,0.01,0.01)), br2.get_center().snapped(Vector3(0.01,0.01,0.01)))
	return true


func _model_bounds(root: Node3D) -> AABB:
	var stop: Node = root.get_parent()
	var mn: = Vector3(1e9, 1e9, 1e9)
	var mx: = Vector3(-1e9, -1e9, -1e9)
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mesh: = (n as MeshInstance3D).mesh
			var t: = Transform3D.IDENTITY
			var cur: Node = n
			while cur is Node3D and cur != stop:
				t = (cur as Node3D).transform * t
				cur = cur.get_parent()
			for si in range(mesh.get_surface_count()):
				var arr: = mesh.surface_get_arrays(si)
				for v in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var p: = t * v
					mn = Vector3(min(mn.x, p.x), min(mn.y, p.y), min(mn.z, p.z))
					mx = Vector3(max(mx.x, p.x), max(mx.y, p.y), max(mx.z, p.z))
		for c in n.get_children():
			# the rider is measured separately: in the Z-up files it hangs far below the bike and
			# would drag the whole model's bounds with it
			if String(c.name).begins_with("Rider"):
				continue
			stack.append(c)
	if mn.x > mx.x:
		return AABB()
	return AABB(mn, mx - mn)


func _setup_params() -> void :
	var p: = params
	_front_r = float(p.get("wheel_r", 0.32))
	_rear_r = float(p.get("wheel_r", 0.32)) * 0.98
	_wb = float(p.get("wheelbase", 1.35))
	_seat_h = float(p.get("seat_h", 0.8))
	_tank_w = float(p.get("tank_w", 0.3))
	_tank_h = float(p.get("tank_h", 0.3))
	_fairing = float(p.get("fairing", 0.0))
	_exhaust = float(p.get("exhaust", 0.3))
	_rake = float(p.get("rake", 0.18))
	_bar_y = _seat_h + 0.3
	_bar_z = - _wb * 0.5 + 0.16
	_grip_x = 0.26 + _tank_w * 0.18
	_peg = Vector3(0.2, 0.34, 0.1)


func _build() -> void :
	_setup_params()
	var tank_w: = _tank_w
	var tank_h: = _tank_h
	var fairing: = _fairing
	var exhaust: = _exhaust
	var rake: = _rake

	lean_pivot = Node3D.new()
	lean_pivot.name = "LeanPivot"
	add_child(lean_pivot)

	var body: = Node3D.new()
	body.name = "Body"
	lean_pivot.add_child(body)

	var rear_z: = _wb * 0.5
	var front_z: = - _wb * 0.5
	var pivot_y: = _seat_h * 0.52
	_bar_y = _seat_h + 0.3
	_bar_z = front_z + 0.16
	_grip_x = 0.3 + tank_w * 0.25
	_peg = Vector3(0.2, 0.34, 0.1)


	rear_wheel = Node3D.new()
	rear_wheel.name = "RearWheel"
	rear_wheel.position = Vector3(0, _rear_r, rear_z)
	lean_pivot.add_child(rear_wheel)
	_build_wheel(rear_wheel, _rear_r, true)

	steer_pivot = Node3D.new()
	steer_pivot.name = "SteerPivot"
	steer_pivot.position = Vector3(0, _seat_h + 0.16, front_z + 0.28)
	lean_pivot.add_child(steer_pivot)

	front_wheel = Node3D.new()
	front_wheel.name = "FrontWheel"
	front_wheel.position = Vector3(0, _front_r - (_seat_h + 0.16), -0.28 - rake * 0.4)
	steer_pivot.add_child(front_wheel)
	_build_wheel(front_wheel, _front_r, false)


	var paint_mat: = _make_paint(paint_color)
	_paint_mats.append(paint_mat)
	var plastic: = _mat(Color("#15181d"), 0.0, 0.62)
	var rubber: = _mat(Color("#0c0d10"), 0.0, 0.95)
	var chrome: = _mat(Color("#c8ced8"), 0.95, 0.18)
	var engine: = _mat(Color("#3b414a"), 0.75, 0.42)
	var rim: = _mat(Color("#2b3138"), 0.9, 0.3)
	var seat_mat: = _mat(Color("#1b1e24"), 0.0, 0.85)
	_light_mat = _emissive(Color("#eaf2ff"), 1.4)
	_tail_mat = _emissive(Color("#ff2d2d"), 1.2)
	var glass: = _glass()


	var pm: = MeshBuilder.new()
	pm.begin()

	var tank_base_y: = _seat_h + 0.02
	var tank_z0: = - _wb * 0.16
	var tank_z1: = _wb * 0.1
	var stations: = 6
	for i in range(stations):
		var t: = float(i) / float(stations - 1)
		var z: = lerpf(tank_z0, tank_z1, t)
		var bulge: = sin(PI * clampf(t * 1.05, 0.0, 1.0))
		var rx: = tank_w * 0.5 * (0.55 + 0.45 * bulge)
		var ry: = tank_h * 0.5 * (0.7 + 0.3 * bulge)
		var cy: = tank_base_y + tank_h * 0.42 + 0.03 * bulge
		pm.loft([MeshBuilder.ellipse_ring(Vector3(0, cy, z), rx, ry, 12, 0.35)], false, false)

	pm = MeshBuilder.new()
	pm.begin()
	var rings: Array = []
	for i in range(stations):
		var t: = float(i) / float(stations - 1)
		var z: = lerpf(tank_z0, tank_z1, t)
		var bulge: = sin(PI * clampf(0.15 + t * 0.85, 0.0, 1.0))
		var rx: = tank_w * 0.5 * (0.5 + 0.5 * bulge)
		var ry: = tank_h * 0.5 * (0.65 + 0.35 * bulge)
		var cy: = tank_base_y + tank_h * 0.45 + 0.02 * bulge
		rings.append(MeshBuilder.ellipse_ring(Vector3(0, cy, z), rx, ry, 12, 0.3))
	pm.loft(rings, true, true)


	var tail_rings: Array = []
	for i in range(4):
		var t: = float(i) / 3.0
		var z: = lerpf(tank_z1 + 0.06, rear_z - 0.1, t)
		var w: = lerpf(tank_w * 0.42, tank_w * 0.22, t)
		var h: = lerpf(0.14, 0.09, t)
		var cy: = _seat_h + 0.04 - 0.02 * t
		tail_rings.append(MeshBuilder.ellipse_ring(Vector3(0, cy, z), w, h, 10, 0.4))
	pm.loft(tail_rings, true, true)


	pm.arc_tube(Vector3(0, _front_r, 0), Vector3.RIGHT, _front_r + 0.045, 0.035, 200.0, 340.0, 10, 5)
	var paint_mesh: = pm.commit(paint_mat)
	_add_mesh(body, paint_mesh, "Paint")


	if fairing > 0.25:
		var fm: = MeshBuilder.new()
		fm.begin()
		var nose_z: = front_z + 0.05
		var f_rings: Array = []
		for i in range(5):
			var t: = float(i) / 4.0
			var z: = lerpf(nose_z, tank_z0 + 0.02, t)
			var w: = lerpf(0.1, tank_w * 0.55, t) * (0.6 + 0.4 * fairing)
			var h: = lerpf(0.13, 0.3, t)
			var cy: = lerpf(_seat_h - 0.16, _seat_h + 0.02, t)
			f_rings.append(MeshBuilder.ellipse_ring(Vector3(0, cy, z), w, h, 10, 0.55))
		fm.loft(f_rings, true, false)

		fm.box(Vector3(0, _seat_h - 0.34, - _wb * 0.12), Vector3(tank_w * 0.8, 0.16, 0.55))
		_add_mesh(body, fm.commit(paint_mat), "Fairing")
		var wm: = MeshBuilder.new()
		wm.begin()
		wm.quad_n(
			Vector3(-0.16, _seat_h + 0.14, nose_z + 0.3), 
			Vector3(0.16, _seat_h + 0.14, nose_z + 0.3), 
			Vector3(0.2, _seat_h + 0.3, nose_z + 0.1), 
			Vector3(-0.2, _seat_h + 0.3, nose_z + 0.1), 
			Vector3(0, 1, -0.2), Vector3(0, 1, -0.2), Vector3(0, 1, -0.2), Vector3(0, 1, -0.2))
		_add_mesh(body, wm.commit(glass), "Windscreen")


	var bm: = MeshBuilder.new()
	bm.begin()

	var seat_rings: Array = []
	for i in range(4):
		var t: = float(i) / 3.0
		var z: = lerpf(tank_z1 + 0.02, rear_z - 0.16, t)
		var w: = lerpf(tank_w * 0.4, tank_w * 0.3, t)
		var cy: = _seat_h + 0.02 + 0.015 * sin(PI * t)
		seat_rings.append(MeshBuilder.ellipse_ring(Vector3(0, cy, z), w, 0.055, 10, 0.6))
	bm.loft(seat_rings, true, true)

	bm.box(Vector3(0, pivot_y + 0.06, 0.02), Vector3(0.26, 0.26, 0.4))
	for i in range(4):
		bm.box(Vector3(0, pivot_y - 0.02 + float(i) * 0.055, -0.02), Vector3(0.3, 0.014, 0.34))

	bm.box(Vector3(0.11, pivot_y - 0.05, (rear_z - 0.02) * 0.55), Vector3(0.05, 0.06, rear_z - 0.1))
	bm.box(Vector3(-0.11, pivot_y - 0.05, (rear_z - 0.02) * 0.55), Vector3(0.05, 0.06, rear_z - 0.1))

	bm.box(Vector3(0.13, pivot_y - 0.1, rear_z * 0.5), Vector3(0.02, 0.1, 0.3))

	bm.box(Vector3(_peg.x, _peg.y, _peg.z), Vector3(0.1, 0.03, 0.05))
	bm.box(Vector3( - _peg.x, _peg.y, _peg.z), Vector3(0.1, 0.03, 0.05))

	bm.arc_tube(Vector3(0, _rear_r, 0), Vector3.RIGHT, _rear_r + 0.05, 0.03, 200.0, 330.0, 8, 4)

	bm.box(Vector3(tank_w * 0.42, pivot_y + 0.1, -0.18), Vector3(0.03, 0.2, 0.26))
	bm.box(Vector3( - tank_w * 0.42, pivot_y + 0.1, -0.18), Vector3(0.03, 0.2, 0.26))
	_add_mesh(body, bm.commit(plastic), "Plastic")

	var sm: = MeshBuilder.new()
	sm.begin()
	var smesh: = sm.commit(seat_mat)
	_add_mesh(body, smesh, "Seat")


	var cm: = MeshBuilder.new()
	cm.begin()

	cm.tube(Vector3(0, _seat_h + 0.02, - _wb * 0.14), Vector3(0, pivot_y + 0.16, 0.14), 0.035, 0.03, 8)
	cm.tube(Vector3(0, _seat_h - 0.02, - _wb * 0.26), Vector3(0, pivot_y + 0.02, -0.06), 0.032, 0.028, 8)

	cm.tube(Vector3( - _grip_x, _bar_y, _bar_z), Vector3(_grip_x, _bar_y, _bar_z), 0.022, 0.022, 8)
	cm.tube(Vector3(_grip_x - 0.02, _bar_y, _bar_z), Vector3(_grip_x + 0.06, _bar_y, _bar_z), 0.03, 0.03, 8)
	cm.tube(Vector3( - _grip_x - 0.06, _bar_y, _bar_z), Vector3( - _grip_x + 0.02, _bar_y, _bar_z), 0.03, 0.03, 8)

	cm.tube(Vector3(_grip_x + 0.03, _bar_y, _bar_z), Vector3(_grip_x + 0.1, _bar_y + 0.14, _bar_z + 0.02), 0.012, 0.012, 6)
	cm.tube(Vector3( - _grip_x - 0.03, _bar_y, _bar_z), Vector3( - _grip_x - 0.1, _bar_y + 0.14, _bar_z + 0.02), 0.012, 0.012, 6)
	_add_mesh(body, cm.commit(chrome), "Chrome")

	var mm: = MeshBuilder.new()
	mm.begin()
	mm.sphere(Vector3(_grip_x + 0.1, _bar_y + 0.16, _bar_z + 0.02), 0.05, 8, 6, Vector3(1.0, 0.6, 0.4))
	mm.sphere(Vector3( - _grip_x - 0.1, _bar_y + 0.16, _bar_z + 0.02), 0.05, 8, 6, Vector3(1.0, 0.6, 0.4))
	_add_mesh(body, mm.commit(plastic), "MirrorGlass")


	var fk: = MeshBuilder.new()
	fk.begin()
	var fork_top: = Vector3(0, 0, 0)
	var fork_bottom: = Vector3(0, - (_seat_h + 0.16) + _front_r, -0.28 - rake * 0.4)
	for side in [-1.0, 1.0]:
		var x: float = 0.085 * side
		fk.tube(Vector3(x, fork_top.y, fork_top.z), Vector3(x, fork_bottom.y * 0.45, fork_bottom.z * 0.45), 0.026, 0.026, 8)
		fk.tube(Vector3(x, fork_bottom.y * 0.45, fork_bottom.z * 0.45), Vector3(x, fork_bottom.y, fork_bottom.z), 0.032, 0.032, 8)
	_add_mesh(steer_pivot, fk.commit(chrome), "Forks")

	var hl: = Node3D.new()
	hl.name = "Headlight"
	hl.position = Vector3(0, 0.02, -0.1)
	steer_pivot.add_child(hl)
	var hm: = MeshBuilder.new()
	hm.begin()
	hm.tube(Vector3(0, 0, 0.06), Vector3(0, 0, -0.05), 0.085, 0.095, 14, true)
	_add_mesh(hl, hm.commit(plastic), "HeadlightHousing")
	var hlm: = MeshBuilder.new()
	hlm.begin()
	hlm.disc(Vector3(0, 0, -0.055), Vector3(0, 0, -1), 0.078, 14)
	headlight = Node3D.new()
	hl.add_child(headlight)
	_add_mesh(headlight, hlm.commit(_light_mat), "HeadlightLens")
	headlight_spot = SpotLight3D.new()
	headlight_spot.position = Vector3(0, 0, -0.06)
	headlight_spot.spot_range = 55.0
	headlight_spot.spot_angle = 34.0
	headlight_spot.light_energy = 0.0
	headlight_spot.light_color = Color("#fff3d6")
	headlight_spot.shadow_enabled = false
	headlight.add_child(headlight_spot)


	var tl: = MeshBuilder.new()
	tl.begin()
	tl.box(Vector3(0, _seat_h + 0.02, rear_z - 0.1), Vector3(0.12, 0.05, 0.03))
	taillight = Node3D.new()
	taillight.position = Vector3(0, _seat_h + 0.02, rear_z - 0.09)
	body.add_child(taillight)
	_add_mesh(taillight, tl.commit(_tail_mat), "TailLight")


	var np: = MeshBuilder.new()
	np.begin()
	np.box(Vector3(0, _seat_h - 0.16, rear_z - 0.02), Vector3(0.16, 0.11, 0.012))
	_add_mesh(body, np.commit(_mat(Color("#e8e8e0"), 0.0, 0.7)), "Plate")


	var ex: = MeshBuilder.new()
	ex.begin()
	var ex_start: = Vector3(0.13, pivot_y - 0.06, 0.1)
	var ex_mid: = Vector3(0.17, pivot_y - 0.1, 0.34)
	var ex_end: = Vector3(0.19, _seat_h - 0.24 + 0.1 * exhaust, 0.3 + 0.42 * exhaust)
	ex.tube(ex_start, ex_mid, 0.035, 0.045, 10)
	ex.tube(ex_mid, ex_end, 0.045, 0.055, 10)
	ex.tube(ex_end, ex_end + Vector3(0, 0.02, 0.06), 0.055, 0.048, 10)
	_add_mesh(body, ex.commit(chrome), "Exhaust")


	if sticker != "none":
		_apply_sticker(body, tank_w, tank_h, tank_z0, tank_z1)


	_build_rider(lean_pivot)


func _apply_sticker(body: Node3D, tank_w: float, tank_h: float, z0: float, z1: float) -> void :
	var col: = Color("#f5f5f5")
	if sticker == "stripe":
		col = Color("#f2f2f2")
	elif sticker == "flame":
		col = Color("#ff6a00")
	elif sticker == "number":
		col = Color("#ffd400")
	var m: = MeshBuilder.new()
	m.begin()
	var y: = _seat_h + tank_h * 0.45
	for side in [-1.0, 1.0]:
		var x: float = tank_w * 0.5 * side + 0.004 * side
		var a: = Vector3(x, y - 0.05, z0 + 0.06)
		var b: = Vector3(x, y - 0.05, z1 - 0.02)
		var c: = Vector3(x, y + 0.06, z1 - 0.02)
		var d: = Vector3(x, y + 0.06, z0 + 0.06)
		if side > 0:
			m.quad(a, b, c, d, Vector3.RIGHT)
		else:
			m.quad(b, a, d, c, Vector3.LEFT)
	_add_mesh(body, m.commit(_mat(col, 0.0, 0.4)), "Sticker")


func _build_wheel(parent: Node3D, radius: float, is_rear: bool) -> void :
	var rubber: = _mat(Color("#0c0d10"), 0.0, 0.95)
	var rim_mat: = _mat(Color("#2b3138"), 0.9, 0.3)
	var disc_mat: = _mat(Color("#9aa3ad"), 0.95, 0.35)
	var tyre_r: = 0.055 if radius < 0.34 else 0.062
	var segs: = 20 if radius > 0.33 else 18

	var tm: = MeshBuilder.new()
	tm.begin()
	tm.torus(Vector3.ZERO, Vector3.RIGHT, radius - tyre_r, tyre_r, segs, 9)
	if wheel_style == "knobby":
		for i in range(16):
			var a: = TAU * float(i) / 16.0
			var c: = Vector3(0, sin(a), cos(a)) * (radius - tyre_r * 0.4)
			tm.box(c, Vector3(0.055, 0.035, 0.05), Basis(Vector3.RIGHT, a))
	_add_mesh(parent, tm.commit(rubber), "Tyre")

	var rm: = MeshBuilder.new()
	rm.begin()

	rm.torus(Vector3.ZERO, Vector3.RIGHT, radius - tyre_r * 1.5, 0.018, segs, 6)

	rm.tube(Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0), 0.045, 0.045, 10)
	match wheel_style:
		"spoke":
			for i in range(16):
				var a: = TAU * float(i) / 16.0
				var outer: = Vector3(0, sin(a), cos(a)) * (radius - tyre_r * 1.6)
				var side: = 0.03 if i % 2 == 0 else -0.03
				rm.tube(Vector3(side, 0, 0), outer, 0.007, 0.005, 4)
		"alloy":
			for i in range(5):
				var a: = TAU * float(i) / 5.0
				var outer: = Vector3(0, sin(a), cos(a)) * (radius - tyre_r * 1.6)
				rm.tube(Vector3.ZERO, outer, 0.026, 0.014, 6)
		"forged":
			for i in range(3):
				var a: = TAU * float(i) / 3.0
				var outer: = Vector3(0, sin(a), cos(a)) * (radius - tyre_r * 1.6)
				rm.tube(Vector3.ZERO, outer, 0.034, 0.018, 6)
		_:
			for i in range(12):
				var a: = TAU * float(i) / 12.0
				var outer: = Vector3(0, sin(a), cos(a)) * (radius - tyre_r * 1.6)
				rm.tube(Vector3.ZERO, outer, 0.012, 0.008, 4)
	_add_mesh(parent, rm.commit(rim_mat), "Rim")

	var dm: = MeshBuilder.new()
	dm.begin()
	dm.disc(Vector3(0.045, 0, 0), Vector3.RIGHT, radius * 0.52, 18)
	_add_mesh(parent, dm.commit(disc_mat), "BrakeDisc")


# The rider has to read against the bike, not melt into it: a black bike needs a lighter rider, a bright
# bike a dark one. Colours are linear (that is what albedo_color wants here).
func _rider_palette() -> Dictionary:
	var lum: = paint_color.get_luminance()
	if lum < 0.16:
		return {
			"jacket": Color(0.34, 0.26, 0.17),
			"jeans": Color(0.16, 0.19, 0.26),
			"helmet": Color(0.62, 0.63, 0.66),
			"helmet_accent": Color(0.34, 0.26, 0.17),
		}
	return {
		"jacket": Color(0.030, 0.036, 0.055),
		"jeans": Color(0.075, 0.090, 0.135),
		# the helmet used to be the bike's own paint at metallic 0.35, which made a shiny blue ball
		# where a helmet should be. A helmet is a dark shell; the paint only shows as a stripe.
		"helmet": Color(0.052, 0.060, 0.078),
		"helmet_accent": paint_color.darkened(0.05),
	}


func _rider_variant() -> Dictionary :
	# Three rider looks, chosen by IBS_RIDER_VARIANT (1/2/3). The frame is grey-blue end to end -
	# road, walls, bike, rider - so the jacket is the one place a colour change fixes the whole
	# picture. Each variant also changes the pose, because a silhouette that only differs in colour
	# is the same silhouette.
	var v: = OS.get_environment("IBS_RIDER_VARIANT")
	match v:
		"2":
			# rust: leans further forward, elbows out wide, knees high and out
			return {"jacket": Color(0.42, 0.13, 0.05), "lean": 0.075, "shoulder_h": 0.465,
				"knee_x": 0.262, "knee_y": -0.062, "knee_z": -0.300, "elbow_out": 0.050,
				"shoulder_dx": 0.168, "helmet": Color(0.86, 0.86, 0.88)}
		"3":
			# mustard: upright, knees tight to the tank, elbows tucked in
			return {"jacket": Color(0.55, 0.40, 0.08), "lean": 0.005, "shoulder_h": 0.520,
				"knee_x": 0.240, "knee_y": -0.120, "knee_z": -0.238, "elbow_out": 0.004,
				"shoulder_dx": 0.160, "helmet": Color(0.10, 0.10, 0.12)}
		_:
			# dark teal: the middle pose
			return {"jacket": Color(0.030, 0.150, 0.140), "lean": 0.035, "shoulder_h": 0.500,
				"knee_x": 0.252, "knee_y": -0.095, "knee_z": -0.272, "elbow_out": 0.022,
				"shoulder_dx": 0.165, "helmet": Color(0.52, 0.55, 0.60)}


func _build_rider(parent: Node3D) -> void :


	rider = Node3D.new()
	rider.name = "Rider"
	parent.add_child(rider)

	var pal: = _rider_palette()
	var vr: = _rider_variant()
	var jeans: = _mat(pal["jeans"], 0.0, 0.85)
	var jacket: = _mat(vr["jacket"], 0.05, 0.62)
	var skin: = _mat(Color(0.36, 0.22, 0.145), 0.0, 0.7)
	var helmet: = _mat(vr["helmet"], 0.15, 0.35)
	var accent: = _mat(pal["helmet_accent"], 0.25, 0.30)
	var visor: = _mat(Color(0.055, 0.075, 0.105), 0.6, 0.12)
	var black: = _mat(Color("#15181e").srgb_to_linear(), 0.0, 0.8)

	# The rider is built from the bike's own numbers: hips on the seat, hands on the grips, feet on
	# the pegs. Everything between those anchors is shaped like a person - pinched waist, wider
	# chest, elbows tucked down, knees out past the tank - instead of the one fat capsule lying
	# over the bike that the phone recording showed.
	var lean: float = vr["lean"]
	var hip: = Vector3(0, _seat_h + 0.02, 0.16)
	var waist: = Vector3(0, _seat_h + 0.22, 0.07 - lean * 0.4)
	var chest: = Vector3(0, _seat_h + 0.39 - lean * 0.35, -0.02 - lean * 0.8)
	var shoulder: = Vector3(0, _seat_h + float(vr["shoulder_h"]) - lean * 0.5, -0.05 - lean)
	# The head sits 0.115 m above the shoulder line, not 0.155: a rider's neck is a visible gap
	# between the helmet and the jacket, and without it the head merges into the shoulders and the
	# whole upper body reads as one blob - at 25% scale the gap has to survive.
	var head_c: = Vector3(0, shoulder.y + 0.115, -0.075 - lean * 1.15)

	# torso: four elliptical sections, waist pinched in, chest and shoulders wider
	var tm: = MeshBuilder.new()
	tm.begin()
	tm.loft([
		MeshBuilder.ellipse_ring(hip + Vector3(0, -0.030, 0.015), 0.122, 0.104, 18, 0.0), 
		MeshBuilder.ellipse_ring(waist, 0.110, 0.100, 18, 0.0), 
		MeshBuilder.ellipse_ring(chest, 0.150, 0.132, 18, 0.0), 
		MeshBuilder.ellipse_ring(shoulder, 0.158, 0.124, 18, 0.0), 
	], true, true)
	# shoulder caps stay small: the old 0.105 spheres made the rider wider than the bike
	for side in [-1.0, 1.0]:
		tm.sphere(shoulder + Vector3(float(vr["shoulder_dx"]) * side, -0.012, 0.0), 0.074, 12, 9, Vector3(1.05, 0.95, 0.95))
	_add_mesh(rider, tm.commit(jacket), "Jacket")

	# arms: shoulder -> elbow tucked down and slightly forward -> wrist on the grip
	var am: = MeshBuilder.new()
	am.begin()
	for side in [-1.0, 1.0]:
		var sp: = shoulder + Vector3((float(vr["shoulder_dx"]) + 0.020) * side, -0.070, 0.005)
		var hp: = Vector3(_grip_x * side, _bar_y + 0.015, _bar_z)
		var elbow: = sp.lerp(hp, 0.55) + Vector3(float(vr["elbow_out"]) * side, -0.105, 0.055)
		am.tube(sp, elbow, 0.055, 0.045, 10)
		am.sphere(elbow, 0.045, 10, 6)
		am.tube(elbow, hp, 0.043, 0.036, 10)
	_add_mesh(rider, am.commit(jacket), "Arms")

	# gloves wrap the grips
	var gm: = MeshBuilder.new()
	gm.begin()
	for side in [-1.0, 1.0]:
		gm.box(Vector3(_grip_x * side, _bar_y, _bar_z), Vector3(0.066, 0.082, 0.100))
	_add_mesh(rider, gm.commit(black), "Gloves")

	# legs: hip -> knee out past the tank -> ankle on the peg
	var lm: = MeshBuilder.new()
	lm.begin()
	for side in [-1.0, 1.0]:
		var hip_p: = hip + Vector3(0.090 * side, -0.010, 0.0)
		# knee at hip height, 0.30 m forward and 0.265 m out: the thigh is horizontal, so from behind
		# its outer edge and the knee ball stick out past the torso - that is what reads as "sitting"
		var knee: = Vector3(0.265 * side, hip.y - 0.030, -0.300)
		var ankle: = Vector3(_peg.x * side, _peg.y + 0.035, _peg.z)
		lm.tube(hip_p, knee, 0.088, 0.072, 10)
		lm.sphere(knee, 0.078, 12, 8)
		lm.tube(knee, ankle, 0.062, 0.050, 10)
	_add_mesh(rider, lm.commit(jeans), "Legs")

	var bm: = MeshBuilder.new()
	bm.begin()
	for side in [-1.0, 1.0]:
		bm.box(Vector3(_peg.x * side, _peg.y + 0.005, _peg.z - 0.055), Vector3(0.105, 0.10, 0.235))
	_add_mesh(rider, bm.commit(black), "Boots")

	# helmet: a shell longer front to back, with a chin bar, a visor plate and a small rear spoiler.
	# The old one was a bare metallic sphere, which is why it read as a blue ball.
	var hm: = MeshBuilder.new()
	hm.begin()
	hm.sphere(head_c, 0.115, 18, 12, Vector3(1.0, 1.03, 1.08))
	# chin bar across the front of the shell, and a small spoiler at the back
	hm.tube(head_c + Vector3( - 0.074, - 0.058, - 0.072), head_c + Vector3(0.074, - 0.058, - 0.072), 0.032, 0.032, 8)
	hm.box(head_c + Vector3(0, 0.028, 0.112), Vector3(0.140, 0.038, 0.052), Basis(Vector3.RIGHT, deg_to_rad( - 18.0)))
	_add_mesh(rider, hm.commit(helmet), "Helmet")

	var vm: = MeshBuilder.new()
	vm.begin()
	vm.box(head_c + Vector3(0, 0.005, - 0.098), Vector3(0.152, 0.105, 0.030), Basis(Vector3.RIGHT, deg_to_rad( - 10.0)))
	_add_mesh(rider, vm.commit(visor), "Visor")

	# The neck is a dark collar, not skin: any skin that reached into the helmet opening showed as a
	# warm brown strip through the visor, which is what the phone frame caught. No skin above the
	# collar at all, and the collar top sits inside the shell.
	var nm: = MeshBuilder.new()
	nm.begin()
	nm.tube(head_c + Vector3(0, -0.012, 0.045), shoulder + Vector3(0, 0.005, 0.010), 0.043, 0.052, 10)
	_add_mesh(rider, nm.commit(black), "Collar")


func _add_mesh(parent: Node3D, mesh: Mesh, node_name: String) -> MeshInstance3D:
	if mesh == null:
		return null
	var mi: = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	parent.add_child(mi)
	return mi


func _mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m


func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.3
	return m


func _glass() -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.65, 0.75, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.2
	m.roughness = 0.08
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _paint_rough() -> float:
	var e: = OS.get_environment("IBS_PAINT_ROUGH")
	return float(e) if e != "" else 0.20


func _paint_spec() -> float:
	var e: = OS.get_environment("IBS_PAINT_SPEC")
	return float(e) if e != "" else 0.72


func _make_paint(color: Color) -> StandardMaterial3D:
	# Step B: the bike is the hero of the frame, so it gets the same physically-shaped paint as the
	# traffic cars - a dielectric clear coat (metallic near zero keeps the colour, low roughness and a
	# specular lift give the tight highlight) plus a thin rim so the panels catch an edge.
	var m: = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.12
	# IBS_PAINT_ROUGH / IBS_PAINT_SPEC exist so one build can render the shipped paint and a tuned one
	# in the same command, on a traffic-free frame (IBS_NOTRAFFIC=1). Without that the two frames differ
	# by the traffic that happened to spawn and an A/B proves nothing.
	m.roughness = _paint_rough()
	m.metallic_specular = _paint_spec()
	m.rim_enabled = true
	m.rim = 0.20
	m.rim_tint = 0.55
	return m


func set_paint(color: Color) -> void :
	paint_color = color
	for m in _paint_mats:
		if m:
			m.albedo_color = color
			# the garage repaint used to reset the finish to a different metallic/roughness, so a
			# recoloured bike stopped matching the paint it was built with
			m.metallic = 0.12
			m.roughness = _paint_rough()
			# 0.72, the same lift _make_paint() gives the paint. This line used to set 0.72 and then
			# overwrite it with 0.5 on the next line, so every recoloured bike silently lost the
			# specular lift the finish was designed with (found 30 Dec while starting Step B).
			m.metallic_specular = _paint_spec()


func set_lights(on: bool) -> void :
	if headlight_spot:
		headlight_spot.light_energy = 4.0 if on else 0.0
	if _light_mat:
		_light_mat.emission_energy_multiplier = 1.6 if on else 0.15
	if _tail_mat:
		_tail_mat.emission_energy_multiplier = 1.4 if on else 0.35


func spin_wheels(distance_m: float) -> void :
	if front_wheel:
		front_wheel.rotation.x -= distance_m / maxf(_front_r, 0.1)
	if rear_wheel:
		rear_wheel.rotation.x -= distance_m / maxf(_rear_r, 0.1)


func set_lean(radians: float) -> void :
	if lean_pivot:
		lean_pivot.rotation.z = - radians


func set_pitch(radians: float) -> void :
	if lean_pivot:
		lean_pivot.rotation.x = radians


func set_steer(radians: float) -> void :
	if steer_pivot:
		steer_pivot.rotation.y = radians


func set_rider_visible(v: bool) -> void :
	if rider:
		rider.visible = v
