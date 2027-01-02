extends Node
## Read-only audit for the 9 graphics steps. Prints one STEP line per fact: triangle counts,
## draw-call estimates, instancing, particles, sky, reflections and material features.
## godot --path . scenes/stepaudit.tscn

var _tris: = 0
var _dc: = 0
var _objs: = 0
var _inst: = 0
var _inst_mm: = 0
var _parts: = 0
var _part_amount: = 0
var _probes: = 0
var _emit_mat: = 0
var _metal_mat: = 0
var _tex_mat: = 0
var _tri_mat: = 0
var _plain_mat: = 0
# IBS_PLAINDBG=1 (2 Jan): the plain-material count is the lever that opens step 2 (texture) and
# step 5 (PBR) at once, so it has to be a list of what they ARE - node path, triangles and albedo -
# and not just a number. Sorted by triangles, because that is what covers pixels.
var _plain_list: Array = []
var _plain_dbg: bool = false
var _world: Node = null


func _mtris(m: Mesh) -> int:
	var n: = 0
	for s in range(m.get_surface_count()):
		var arr: Array = m.surface_get_arrays(s)
		var idx = arr[Mesh.ARRAY_INDEX]
		var vtx = arr[Mesh.ARRAY_VERTEX]
		if idx != null:
			n += int(idx.size() / 3)
		elif vtx != null:
			n += int(vtx.size() / 3)
	return n


func _mat(m) -> void:
	var sm: StandardMaterial3D = null
	if m is StandardMaterial3D:
		sm = m
	elif m is ShaderMaterial:
		return
	if sm == null:
		return
	_objs += 0
	if sm.emission_enabled:
		_emit_mat += 1
	if sm.metallic > 0.0:
		_metal_mat += 1
	if sm.albedo_texture != null:
		_tex_mat += 1
	if sm.uv1_triplanar:
		_tri_mat += 1
	if sm.albedo_texture == null and not sm.emission_enabled and sm.metallic == 0.0:
		_plain_mat += 1


func _note_plain(m, tris: int, path: String) -> void:
	if not _plain_dbg:
		return
	if not (m is StandardMaterial3D):
		return
	var sm2: StandardMaterial3D = m
	if sm2.albedo_texture != null or sm2.emission_enabled or sm2.metallic > 0.0:
		return
	_plain_list.append([tris, path, sm2.albedo_color.to_html(false)])


func _walk(n: Node) -> void:
	if n is MultiMeshInstance3D:
		var mm: MultiMeshInstance3D = n
		if mm.multimesh and mm.multimesh.mesh:
			_inst_mm += 1
			_inst += mm.multimesh.instance_count
			var mmt: int = _mtris(mm.multimesh.mesh)
			_tris += mmt * mm.multimesh.instance_count
			_dc += 1
			_objs += 1
			if mm.multimesh.mesh.get_surface_count() > 0:
				var mmm = mm.multimesh.mesh.surface_get_material(0)
				_mat(mmm)
				_note_plain(mmm, mmt * mm.multimesh.instance_count, String(_world.get_path_to(n)) if _world else String(n.name))
	elif n is MeshInstance3D:
		var mi: MeshInstance3D = n
		if mi.mesh:
			var mt: int = _mtris(mi.mesh)
			_tris += mt
			_dc += 1
			_objs += 1
			var mo = mi.material_override
			if mo == null and mi.mesh.get_surface_count() > 0:
				mo = mi.mesh.surface_get_material(0)
			_mat(mo)
			_note_plain(mo, mt, String(_world.get_path_to(n)) if _world else String(n.name))
	elif n is GPUParticles3D:
		var gp: GPUParticles3D = n
		_parts += 1
		_part_amount += gp.amount
	elif n is CPUParticles3D:
		_parts += 1
		_part_amount += (n as CPUParticles3D).amount
	elif n is ReflectionProbe:
		_probes += 1
	for c in n.get_children():
		_walk(c)


func _ready() -> void:
	_plain_dbg = OS.get_environment("IBS_PLAINDBG") == "1"
	var _q: = int(OS.get_environment("IBS_AUDIT_Q")) if OS.get_environment("IBS_AUDIT_Q") != "" else 2
	GameState.set_setting("quality", _q)
	print("STEP quality=%d" % _q)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	_world = world
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 900:
		guard += 1
		await get_tree().process_frame
	for i in range(6):
		await get_tree().process_frame
	_walk(world)
	print("STEP tris=%d dc=%d objects=%d" % [_tris, _dc, _objs])
	print("STEP instancing multimesh_nodes=%d instances=%d" % [_inst_mm, _inst])
	print("STEP particles emitters=%d amount=%d" % [_parts, _part_amount])
	print("STEP reflections probes=%d" % _probes)
	print("STEP materials emissive=%d metallic=%d textured=%d triplanar=%d plain=%d" % [_emit_mat, _metal_mat, _tex_mat, _tri_mat, _plain_mat])
	var bike: Node = world.get("bike")
	if bike and bike.get("model"):
		var bt: = 0
		for n in (bike.model as Node).find_children("*", "MeshInstance3D", true, false):
			var mi2: MeshInstance3D = n
			if mi2.mesh and mi2.visible:
				bt += _mtris(mi2.mesh)
		print("STEP bike_tris=%d" % bt)
	if _plain_dbg:
		_plain_list.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
		print("STEPPLAIN total=%d" % _plain_list.size())
		for k in range(mini(25, _plain_list.size())):
			var e: Array = _plain_list[k]
			print("STEPPLAIN tris=%d col=#%s %s" % [int(e[0]), String(e[2]), String(e[1])])
	var we: = world.find_children("*", "WorldEnvironment", true, false)
	if we.size() > 0:
		var env: Environment = (we[0] as WorldEnvironment).environment
		if env:
			var sky_txt: = "none"
			if env.sky:
				var smat = env.sky.sky_material
				sky_txt = smat.get_class() if smat else "sky_no_material"
				if smat is PanoramaSkyMaterial and (smat as PanoramaSkyMaterial).panorama:
					sky_txt += " panorama=" + (smat as PanoramaSkyMaterial).panorama.resource_path
			print("STEP sky=%s ambient=%.3f fog=%s fog_density=%.4f" % [sky_txt, env.ambient_light_energy, env.fog_enabled, env.fog_density])
	get_tree().quit()
