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


func _walk(n: Node) -> void:
	if n is MultiMeshInstance3D:
		var mm: MultiMeshInstance3D = n
		if mm.multimesh and mm.multimesh.mesh:
			_inst_mm += 1
			_inst += mm.multimesh.instance_count
			_tris += _mtris(mm.multimesh.mesh) * mm.multimesh.instance_count
			_dc += 1
			_objs += 1
			if mm.multimesh.mesh.get_surface_count() > 0:
				_mat(mm.multimesh.mesh.surface_get_material(0))
	elif n is MeshInstance3D:
		var mi: MeshInstance3D = n
		if mi.mesh:
			_tris += _mtris(mi.mesh)
			_dc += 1
			_objs += 1
			var mo = mi.material_override
			if mo == null and mi.mesh.get_surface_count() > 0:
				mo = mi.mesh.surface_get_material(0)
			_mat(mo)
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
	var _q: = int(OS.get_environment("IBS_AUDIT_Q")) if OS.get_environment("IBS_AUDIT_Q") != "" else 2
	GameState.set_setting("quality", _q)
	print("STEP quality=%d" % _q)
	var world: Node = load("res://scenes/world.tscn").instantiate()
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
