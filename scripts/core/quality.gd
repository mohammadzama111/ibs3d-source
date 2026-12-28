class_name QualityPresets
extends RefCounted





const PRESETS: Array = [
	{
		"name": "Low", "shadows": false, "shadow_dist": 45.0, "view": 190.0, 
		"fog": true, "fog_density": 0.0034, "traffic": 14, "peds": 14, 
		"rain": 260, "render_scale": 0.7, "msaa": 0, "detail": 0.35, 
		"grass": false, "lights": 4, 
	}, 
	{
		"name": "Medium", "shadows": true, "shadow_dist": 70.0, "view": 260.0, 
		"fog": true, "fog_density": 0.0030, "traffic": 16, "peds": 20, 
		"rain": 420, "render_scale": 0.85, "msaa": 0, "detail": 0.6, 
		"grass": true, "lights": 5, 
	}, 
	{
		"name": "High", "shadows": true, "shadow_dist": 110.0, "view": 340.0, 
		"fog": true, "fog_density": 0.0027, "traffic": 22, "peds": 30, 
		"rain": 620, "render_scale": 1.0, "msaa": 0, "detail": 0.85, 
		"grass": true, "lights": 5, 
	}, 
	{
		"name": "Ultra", "shadows": true, "shadow_dist": 160.0, "view": 420.0, 
		"fog": true, "fog_density": 0.0024, "traffic": 28, "peds": 40, 
		"rain": 800, "render_scale": 1.0, "msaa": 2, "detail": 1.0, 
		"grass": true, "lights": 5, 
	}, 
]


static func count() -> int:
	return PRESETS.size()


static func get_preset(index: int) -> Dictionary:
	return PRESETS[clampi(index, 0, PRESETS.size() - 1)]


static func name_of(index: int) -> String:
	return String(get_preset(index)["name"])





static func auto_index() -> int:
	var cores: = OS.get_processor_count()
	var mem_mb: = 2048
	var info: = OS.get_memory_info()
	if info.has("physical"):
		mem_mb = int(int(info["physical"]) / (1024 * 1024))
	if mem_mb <= 2600 or cores <= 4:
		return 0
	if mem_mb <= 4200:
		return 1
	if mem_mb <= 7000:
		return 2
	return 3
