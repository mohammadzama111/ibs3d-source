extends Node





signal coins_changed(total: int)
signal settings_changed
signal progress_changed

const SAVE_PATH: = "user://profile.cfg"
const SAVE_VERSION: = 1

const DEFAULT_PROFILE: = {
	"version": SAVE_VERSION, 
	"coins": 1500, 
	"xp": 0, 
	"level": 1, 
	"owned": ["gully_100"], 
	"selected": "gully_100", 
	"paint": {}, 
	"wheels": {}, 
	"sticker": {}, 
	"upgrades": {}, 
	"missions_done": {}, 
	"best": {}, 
	"odometer": 0.0, 
	"tutorial_done": false, 
}

const DEFAULT_SETTINGS: = {
	"quality": 1, 
	"master": 0.9, 
	"music": 0.5, 
	"sfx": 0.9, 
	"button_scale": 1.0, 
	"button_opacity": 0.75, 
	"left_handed": false, 
	"tilt": false, 
	"shake": 0.6, 
	"camera_mode": 0, 
	"steer_mode": 0, 
	"show_fps": false, 
	"effects": true, 
	# Shadows: "auto" measures the first seconds of play and turns them off if the phone cannot
	# hold 25 fps with them on. Entry-level 3 GB phones sit right at that line.
	"shadows": "auto", 
}

var profile: Dictionary = {}
var settings: Dictionary = {}

var _save_dirty: = false
var _autosave_timer: = 0.0


func _ready() -> void :
	_setup_input_map()
	load_all()
	set_process(true)


func _process(delta: float) -> void :
	if _save_dirty:
		_autosave_timer += delta
		if _autosave_timer > 4.0:
			_autosave_timer = 0.0
			_save_dirty = false
			save_all()


func _mark_dirty() -> void :
	_save_dirty = true
	_autosave_timer = 0.0



func _setup_input_map() -> void :
	_add_action("steer_left", [KEY_A, KEY_LEFT])
	_add_action("steer_right", [KEY_D, KEY_RIGHT])
	_add_action("throttle", [KEY_W, KEY_UP])
	_add_action("brake", [KEY_S, KEY_DOWN])
	_add_action("nitro", [KEY_SHIFT])
	_add_action("horn", [KEY_H])
	_add_action("camera_next", [KEY_C])
	_add_action("lights", [KEY_L])
	_add_action("gear_up", [KEY_E])
	_add_action("gear_down", [KEY_Q])
	_add_action("map_toggle", [KEY_M])
	_add_action("pause", [KEY_ESCAPE])
	_add_action("reset_bike", [KEY_R])
	_add_action("engine_toggle", [KEY_I])
	_add_action("handbrake", [KEY_SPACE])


func _add_action(name: String, keys: Array) -> void :
	if not InputMap.has_action(name):
		InputMap.add_action(name)
	for k in keys:
		var ev: = InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(name, ev)



func default_profile() -> Dictionary:
	return DEFAULT_PROFILE.duplicate(true)


func default_settings() -> Dictionary:
	return DEFAULT_SETTINGS.duplicate(true)


func load_all() -> void :
	profile = _read_section("profile", default_profile())
	settings = _read_section("settings", default_settings())
	_validate()


func _read_section(section: String, defaults: Dictionary) -> Dictionary:
	var out: = defaults.duplicate(true)
	var cfg: = ConfigFile.new()
	var err: = cfg.load(SAVE_PATH)
	if err != OK:
		return out
	if not cfg.has_section(section):
		return out
	for key in out.keys():
		if cfg.has_section_key(section, key):
			out[key] = cfg.get_value(section, key)
	return out


func _validate() -> void :


	profile["coins"] = clampi(int(profile.get("coins", 0)), 0, 99999999)
	profile["xp"] = clampi(int(profile.get("xp", 0)), 0, 99999999)
	profile["level"] = clampi(int(profile.get("level", 1)), 1, 99)
	var owned: Array = profile.get("owned", [])
	if not (owned is Array) or owned.is_empty():
		owned = ["gully_100"]
	var clean_owned: Array = []
	for id in owned:
		if BikeDB.has_bike(String(id)) and not clean_owned.has(String(id)):
			clean_owned.append(String(id))
	if not clean_owned.has("gully_100"):
		clean_owned.append("gully_100")
	profile["owned"] = clean_owned
	var sel: = String(profile.get("selected", "gully_100"))
	if not clean_owned.has(sel):
		sel = "gully_100"
	profile["selected"] = sel
	if not (profile.get("paint", {}) is Dictionary):
		profile["paint"] = {}
	if not (profile.get("upgrades", {}) is Dictionary):
		profile["upgrades"] = {}
	if not (profile.get("missions_done", {}) is Dictionary):
		profile["missions_done"] = {}
	# the browser build starts on Low: a web tab has no dedicated GPU budget and the engine runs
	# single-threaded there. A saved setting still wins, so a player who picked High keeps High.
	var quality_default: = 0 if OS.has_feature("web") else 1
	if not settings.has("quality"):
		settings["quality"] = quality_default
	settings["quality"] = clampi(int(settings.get("quality", quality_default)), 0, QualityPresets.count() - 1)
	for k in ["master", "music", "sfx"]:
		settings[k] = clampf(float(settings.get(k, 0.8)), 0.0, 1.0)
	settings["button_scale"] = clampf(float(settings.get("button_scale", 1.0)), 0.7, 1.6)
	settings["button_opacity"] = clampf(float(settings.get("button_opacity", 0.75)), 0.25, 1.0)
	settings["shake"] = clampf(float(settings.get("shake", 0.6)), 0.0, 1.0)
	settings["camera_mode"] = clampi(int(settings.get("camera_mode", 0)), 0, 7)
	settings["steer_mode"] = clampi(int(settings.get("steer_mode", 0)), 0, 2)


func save_all() -> void :
	var cfg: = ConfigFile.new()
	for k in profile.keys():
		cfg.set_value("profile", k, profile[k])
	for k in settings.keys():
		cfg.set_value("settings", k, settings[k])
	var err: = cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("Could not save profile: %s" % err)


func reset_progress() -> void :
	profile = default_profile()
	save_all()
	coins_changed.emit(int(profile["coins"]))
	progress_changed.emit()



func coins() -> int:
	return int(profile.get("coins", 0))


func add_coins(amount: int) -> void :
	profile["coins"] = clampi(coins() + amount, 0, 99999999)
	_mark_dirty()
	coins_changed.emit(coins())


func spend(amount: int) -> bool:
	if amount <= 0:
		return true
	if coins() < amount:
		return false
	profile["coins"] = coins() - amount
	_mark_dirty()
	coins_changed.emit(coins())
	return true


func add_xp(amount: int) -> void :
	profile["xp"] = int(profile.get("xp", 0)) + maxi(0, amount)
	var new_level: = 1 + int(profile["xp"]) / 400
	if new_level > int(profile.get("level", 1)):
		profile["level"] = mini(99, new_level)
	_mark_dirty()
	progress_changed.emit()


func level() -> int:
	return int(profile.get("level", 1))


func add_distance(meters: float) -> void :
	profile["odometer"] = float(profile.get("odometer", 0.0)) + maxf(0.0, meters)
	_mark_dirty()


func odometer() -> float:
	return float(profile.get("odometer", 0.0))



func owns(id: String) -> bool:
	return (profile.get("owned", []) as Array).has(id)


func selected_bike_id() -> String:
	return String(profile.get("selected", "gully_100"))


func selected_bike() -> Dictionary:
	return BikeDB.get_bike(selected_bike_id())


func set_selected(id: String) -> bool:
	if not owns(id):
		return false
	profile["selected"] = id
	_mark_dirty()
	progress_changed.emit()
	return true


func buy_bike(id: String) -> bool:
	if owns(id):
		return true
	var bike: = BikeDB.get_bike(id)
	if not BikeDB.has_bike(id):
		return false
	var price: = int(bike["price"])
	if level() < int(bike["unlock_level"]):
		return false
	if not spend(price):
		return false
	var owned: Array = profile.get("owned", [])
	owned.append(id)
	profile["owned"] = owned
	_mark_dirty()
	progress_changed.emit()
	return true


func paint_of(id: String) -> Color:
	var p: Dictionary = profile.get("paint", {})
	var hex: = String(p.get(id, ""))
	if hex == "":
		var cols: Array = BikeDB.get_bike(id).get("colors", ["#1f6feb"])
		hex = String(cols[0])
	return Color(hex)


func set_paint(id: String, color: Color) -> void :
	var p: Dictionary = profile.get("paint", {})
	p[id] = color.to_html(false)
	profile["paint"] = p
	_mark_dirty()


func wheels_of(id: String) -> String:
	var w: Dictionary = profile.get("wheels", {})
	return String(w.get(id, String(BikeDB.get_bike(id)["model"].get("wheel_style", "alloy"))))


func set_wheels(id: String, style: String) -> void :
	var w: Dictionary = profile.get("wheels", {})
	w[id] = style
	profile["wheels"] = w
	_mark_dirty()


func sticker_of(id: String) -> String:
	var s: Dictionary = profile.get("sticker", {})
	return String(s.get(id, "none"))


func set_sticker(id: String, style: String) -> void :
	var s: Dictionary = profile.get("sticker", {})
	s[id] = style
	profile["sticker"] = s
	_mark_dirty()


func upgrades_of(id: String) -> Dictionary:
	var u: Dictionary = profile.get("upgrades", {})
	var d: Dictionary = u.get(id, {})
	return {
		"engine": int(d.get("engine", 0)), 
		"exhaust": int(d.get("exhaust", 0)), 
		"suspension": int(d.get("suspension", 0)), 
		"tyres": int(d.get("tyres", 0)), 
	}


func buy_upgrade(id: String, kind: String) -> bool:
	var up: = upgrades_of(id)
	var lvl: = int(up.get(kind, 0))
	if lvl >= BikeDB.UPGRADE_STEPS - 1:
		return false
	var cost: = BikeDB.upgrade_cost(lvl)
	if not spend(cost):
		return false
	up[kind] = lvl + 1
	var u: Dictionary = profile.get("upgrades", {})
	u[id] = up
	profile["upgrades"] = u
	_mark_dirty()
	progress_changed.emit()
	return true


func tuned_stats(id: String) -> Dictionary:
	return BikeDB.tuned_stats(BikeDB.get_bike(id), upgrades_of(id))



func mission_done(id: String) -> bool:
	return (profile.get("missions_done", {}) as Dictionary).has(id)


func mission_best(id: String) -> float:
	return float((profile.get("best", {}) as Dictionary).get(id, 0.0))


func record_mission(id: String, time_s: float, reward: int, xp: int) -> void :
	var done: Dictionary = profile.get("missions_done", {})
	done[id] = true
	profile["missions_done"] = done
	var best: Dictionary = profile.get("best", {})
	var prev: = float(best.get(id, 0.0))
	if prev <= 0.0 or (time_s > 0.0 and time_s < prev):
		best[id] = time_s
	profile["best"] = best
	add_coins(reward)
	add_xp(xp)
	_mark_dirty()
	progress_changed.emit()



func get_setting(key: String):
	return settings.get(key, DEFAULT_SETTINGS.get(key))


func set_setting(key: String, value) -> void :
	settings[key] = value
	_mark_dirty()
	settings_changed.emit()


func quality_preset() -> Dictionary:
	return QualityPresets.get_preset(int(get_setting("quality")))
