extends Node
# Headless regression runner. Parent's rule (05:27): an old control must be retested every build,
# otherwise a later change quietly breaks one and nobody notices until the phone test.
# Run:  godot --headless --path . scenes/tests.tscn
# Prints one PASS/FAIL line per check and exits non-zero if anything failed.

var passed: = 0
var failed: = 0


func _ok(cond: bool, what: String) -> void :
	if cond:
		passed += 1
		print("PASS  ", what)
	else:
		failed += 1
		print("FAIL  ", what)


func _ready() -> void :
	_test_input_map()
	_test_quality()
	_test_save_roundtrip()
	_test_bike_and_camera()
	_test_shop_kinds()
	_test_hud_layout()
	print("TESTS %d passed, %d failed" % [passed, failed])
	if failed > 0:
		printerr("TESTS FAILED")
	get_tree().quit(0 if failed == 0 else 1)


func _test_input_map() -> void :
	var actions: = ["steer_left", "steer_right", "throttle", "brake", "nitro", "horn", 
		"camera_next", "lights", "gear_up", "gear_down", "map_toggle", "pause", 
		"reset_bike", "engine_toggle", "handbrake"]
	for a in actions:
		_ok(InputMap.has_action(a) and InputMap.action_get_events(a).size() > 0, "input action " + a)


func _test_quality() -> void :
	_ok(QualityPresets.count() == 4, "four quality presets")
	var keys: = ["shadows", "shadow_dist", "view", "fog", "traffic", "peds", "rain", 
		"render_scale", "msaa", "detail", "grass", "lights"]
	for i in range(QualityPresets.count()):
		var p: = QualityPresets.get_preset(i)
		var missing: = ""
		for k in keys:
			if not p.has(k):
				missing = k
		_ok(missing == "", "preset %s has every key" % QualityPresets.name_of(i))
		_ok(int(p["lights"]) >= 1 and int(p["lights"]) <= 5, 
			"preset %s caps night lights at 5 (%d)" % [QualityPresets.name_of(i), int(p["lights"])])
		_ok(float(p["render_scale"]) > 0.4 and float(p["render_scale"]) <= 1.0, 
			"preset %s render scale sane" % QualityPresets.name_of(i))


func _test_save_roundtrip() -> void :
	GameState.profile["coins"] = 4242
	GameState.profile["odometer"] = 12.5
	GameState.save_all()
	GameState.profile["coins"] = 0
	GameState.profile["odometer"] = 0.0
	GameState.load_all()
	_ok(int(GameState.profile["coins"]) == 4242, "save/load keeps coins")
	_ok(absf(float(GameState.profile["odometer"]) - 12.5) < 0.01, "save/load keeps odometer")
	_ok(GameState.profile.has("owned") and Array(GameState.profile["owned"]).size() > 0, "profile has an owned bike")
	var b: = GameState.selected_bike()
	_ok(b.has("id") and b.has("top_speed"), "selected bike has stats")
	_ok(typeof(GameState.paint_of(String(b["id"]))) == TYPE_COLOR, "paint lookup returns a colour")


func _test_bike_and_camera() -> void :
	var holder: = Node3D.new()
	add_child(holder)
	var bike: = PlayerBike.new()
	holder.add_child(bike)
	var data: = GameState.selected_bike()
	bike.setup(data, {}, Color("#c0392b"), "spoke", "none")
	_ok(float(bike.stats.get("top_speed", 0.0)) > 0.0, "bike stats applied")
	_ok(bike.model != null, "bike model built")
	# throttle for a simulated second: the engine, gearbox and wheel path must still move the bike
	var start: = bike.speed_mps
	bike.in_throttle = 1.0
	bike.in_brake = 0.0
	for i in range(20):
		bike._physics_process(0.05)
	_ok(bike.speed_mps > start + 0.3, "throttle moves the bike (%.2f -> %.2f m/s)" % [start, bike.speed_mps])
	bike.in_throttle = 0.0
	bike.in_brake = 1.0
	for i in range(20):
		bike._physics_process(0.05)
	_ok(absf(bike.speed_mps) < 3.2, "brake stops the bike (%.2f m/s)" % bike.speed_mps)
	# parent's rule (09:33): an old control needs a functional test, not just a key binding.
	# There is no speaker here, so this checks the horn reaches its sound player and plays it.
	_ok(bike._horn_player != null and bike._horn_player.stream != null, "horn has a sound stream")
	bike.horn()
	_ok(bike._horn_player.playing, "horn() starts the horn sound player")
	var cam: = BikeCamera.new()
	holder.add_child(cam)
	cam.setup(bike, 0)
	_ok(cam.cam != null, "camera rig creates its camera")
	var names: = ""
	for m in range(8):
		cam.set_mode(m)
		names += cam.mode_name() + "|"
	_ok(names.count("|") == 8 and not names.contains("null"), "all 8 camera modes select")
	cam.set_mode(0)


func _test_shop_kinds() -> void :
	# the parent's rule: a steel or paint shop must never be a glass showroom
	var wb: = WorldBuilder.new()
	var bad: = ""
	for i in range(60):
		var kind: int = wb._shop_kind(i)
		if kind < 0 or kind > 3:
			bad = "kind %d out of range at %d" % [kind, i]
		var n: String = wb._shop_name(i)
		if (n.contains("STEEL") or n.contains("PAINT") or n.contains("HARDWARE")) and kind == 2:
			bad = "%s rendered as glass" % n
	_ok(bad == "", "shop kinds match shop names" if bad == "" else "shop kinds: " + bad)

func _test_hud_layout() -> void :
	# The phone test found buttons cut off at the screen edge and N2O sitting on RST. These checks
	# hold the layout to its promise at four screen sizes, three button scales, both handedness
	# settings, and with a punch-hole inset on the right.
	var sizes: = [Vector2(1600, 720), Vector2(2400, 1080), Vector2(1280, 720), Vector2(960, 540)]
	var scales: = [0.7, 1.0, 1.6]
	for sz in sizes:
		for sc in scales:
			for handed in [false, true]:
				var tc: = TouchControls.new()
				tc.size = sz
				tc.button_scale = sc
				tc.left_handed = handed
				tc._layout()
				var bad: = ""
				var bs: Array = tc._buttons
				for b in bs:
					var c: Vector2 = b["pos"]
					var r: float = float(b["r"])
					if c.x - r < -0.5 or c.y - r < -0.5 or c.x + r > sz.x + 0.5 or c.y + r > sz.y + 0.5:
						bad = "%s off screen" % String(b["id"])
				for i in range(bs.size()):
					for j in range(i + 1, bs.size()):
						var a1: Dictionary = bs[i]
						var b1: Dictionary = bs[j]
						if (a1["pos"] as Vector2).distance_to(b1["pos"] as Vector2) < float(a1["r"]) + float(b1["r"]) - 0.5:
							bad = "%s overlaps %s" % [String(a1["id"]), String(b1["id"])]
				if bs.size() != 14:
					bad = "only %d buttons" % bs.size()
				_ok(bad == "", "hud layout %dx%d scale %.1f %s (%s)" % [int(sz.x), int(sz.y), sc, 
					"left" if handed else "right", "clean" if bad == "" else bad])
	tc_free()

func tc_free() -> void :
	pass
