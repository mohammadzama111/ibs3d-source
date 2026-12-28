class_name BikeDB
extends RefCounted





const UPGRADE_STEPS: = 4
const UPGRADE_COST: = 900

const BIKES: Array = [
	{
		"id": "gully_100", "name": "Gully 100", "cls": "Commuter", "price": 0, 
		"top_speed": 92.0, "accel": 34, "brake": 42, "handling": 60, "susp": 30, 
		"power": 7.8, "fuel": 11.0, "weight": 108.0, "gears": 4, "unlock_level": 1, 
		"desc": "The everyday 100cc commuter. Light, cheap, and it never complains.", 
		"colors": ["#1f6feb", "#c62828", "#2e7d32", "#455a64"], 
		"model": {"wheel_r": 0.3, "wheelbase": 1.3, "tank_w": 0.26, "tank_h": 0.28, 
			"seat_h": 0.76, "fairing": 0.0, "exhaust": 0.15, "style": "commuter", 
			"wheel_style": "spoke", "rake": 0.18}
	}, 
	{
		"id": "nagari_160", "name": "Nagari 160", "cls": "Street", "price": 2400, 
		"top_speed": 118.0, "accel": 52, "brake": 55, "handling": 70, "susp": 45, 
		"power": 15.5, "fuel": 12.0, "weight": 138.0, "gears": 5, "unlock_level": 2, 
		"desc": "City street fighter. Quick off the line, easy in traffic.", 
		"colors": ["#0b0f14", "#d81b60", "#00acc1", "#f9a825"], 
		"model": {"wheel_r": 0.31, "wheelbase": 1.34, "tank_w": 0.3, "tank_h": 0.32, 
			"seat_h": 0.79, "fairing": 0.25, "exhaust": 0.35, "style": "street", 
			"wheel_style": "alloy", "rake": 0.16}
	}, 
	{
		"id": "cheetah_200", "name": "Cheetah 200", "cls": "Sport", "price": 5200, 
		"top_speed": 142.0, "accel": 68, "brake": 66, "handling": 76, "susp": 58, 
		"power": 24.0, "fuel": 13.5, "weight": 152.0, "gears": 6, "unlock_level": 4, 
		"desc": "Full-fairing sport bike with a hard top end and sharp steering.", 
		"colors": ["#e53935", "#111318", "#1565c0", "#fdd835"], 
		"model": {"wheel_r": 0.32, "wheelbase": 1.37, "tank_w": 0.32, "tank_h": 0.34, 
			"seat_h": 0.82, "fairing": 0.85, "exhaust": 0.6, "style": "sport", 
			"wheel_style": "alloy", "rake": 0.12}
	}, 
	{
		"id": "vajra_650", "name": "Vajra 650", "cls": "Superbike", "price": 14500, 
		"top_speed": 196.0, "accel": 88, "brake": 82, "handling": 78, "susp": 78, 
		"power": 68.0, "fuel": 15.0, "weight": 196.0, "gears": 6, "unlock_level": 7, 
		"desc": "Inline four superbike. It wants the highway, and it gets it.", 
		"colors": ["#101418", "#ff6d00", "#00e5ff", "#b0bec5"], 
		"model": {"wheel_r": 0.33, "wheelbase": 1.42, "tank_w": 0.34, "tank_h": 0.36, 
			"seat_h": 0.83, "fairing": 1.0, "exhaust": 0.9, "style": "superbike", 
			"wheel_style": "forged", "rake": 0.1}
	}, 
	{
		"id": "sultan_350", "name": "Sultan 350", "cls": "Cruiser", "price": 6400, 
		"top_speed": 128.0, "accel": 46, "brake": 52, "handling": 52, "susp": 60, 
		"power": 20.0, "fuel": 13.0, "weight": 178.0, "gears": 5, "unlock_level": 5, 
		"desc": "Long, low and lazy. Torque you can feel in your chest.", 
		"colors": ["#1b1b1f", "#7b1fa2", "#4e342e", "#00897b"], 
		"model": {"wheel_r": 0.32, "wheelbase": 1.52, "tank_w": 0.32, "tank_h": 0.26, 
			"seat_h": 0.7, "fairing": 0.0, "exhaust": 0.5, "style": "cruiser", 
			"wheel_style": "spoke", "rake": 0.3}
	}, 
	{
		"id": "himalaya_400", "name": "Himalaya 400", "cls": "Adventure", "price": 8800, 
		"top_speed": 138.0, "accel": 50, "brake": 58, "handling": 64, "susp": 88, 
		"power": 28.0, "fuel": 17.0, "weight": 172.0, "gears": 6, "unlock_level": 6, 
		"desc": "Built for the mountain road: long travel, tall seat, big tank.", 
		"colors": ["#263238", "#ff8f00", "#2e7d32", "#eceff1"], 
		"model": {"wheel_r": 0.35, "wheelbase": 1.44, "tank_w": 0.34, "tank_h": 0.36, 
			"seat_h": 0.88, "fairing": 0.35, "exhaust": 0.45, "style": "adventure", 
			"wheel_style": "spoke", "rake": 0.2}
	}, 
	{
		"id": "rajwada_350", "name": "Rajwada 350", "cls": "Classic", "price": 4200, 
		"top_speed": 112.0, "accel": 40, "brake": 48, "handling": 56, "susp": 48, 
		"power": 19.0, "fuel": 13.5, "weight": 166.0, "gears": 5, "unlock_level": 3, 
		"desc": "Retro thump. Round headlamp, chrome fenders, straight bars.", 
		"colors": ["#0d47a1", "#4e342e", "#37474f", "#8d6e63"], 
		"model": {"wheel_r": 0.32, "wheelbase": 1.4, "tank_w": 0.3, "tank_h": 0.3, 
			"seat_h": 0.78, "fairing": 0.0, "exhaust": 0.4, "style": "classic", 
			"wheel_style": "spoke", "rake": 0.22}
	}, 
	{
		"id": "dangal_250", "name": "Dangal 250", "cls": "Off-road", "price": 7300, 
		"top_speed": 124.0, "accel": 62, "brake": 54, "handling": 68, "susp": 95, 
		"power": 26.0, "fuel": 10.0, "weight": 128.0, "gears": 5, "unlock_level": 6, 
		"desc": "Knobbly tyres, huge suspension, no fairing to break. Mud is fine.", 
		"colors": ["#fff8e1", "#e64a19", "#33691e", "#263238"], 
		"model": {"wheel_r": 0.36, "wheelbase": 1.46, "tank_w": 0.3, "tank_h": 0.28, 
			"seat_h": 0.9, "fairing": 0.15, "exhaust": 0.55, "style": "offroad", 
			"wheel_style": "knobby", "rake": 0.24}
	}
]


static func all_bikes() -> Array:
	return BIKES


static func get_bike(id: String) -> Dictionary:
	for b in BIKES:
		if String(b["id"]) == id:
			return b
	return BIKES[0]


static func has_bike(id: String) -> bool:
	for b in BIKES:
		if String(b["id"]) == id:
			return true
	return false




static func tuned_stats(bike: Dictionary, upgrades: Dictionary) -> Dictionary:
	var st: = {
		"top_speed": float(bike["top_speed"]), 
		"accel": float(bike["accel"]), 
		"brake": float(bike["brake"]), 
		"handling": float(bike["handling"]), 
		"susp": float(bike["susp"]), 
		"power": float(bike["power"]), 
		"fuel": float(bike["fuel"]), 
		"weight": float(bike["weight"]), 
		"gears": int(bike["gears"]), 
	}
	var eng: = int(upgrades.get("engine", 0))
	var exh: = int(upgrades.get("exhaust", 0))
	var sus: = int(upgrades.get("suspension", 0))
	var tyr: = int(upgrades.get("tyres", 0))
	st["top_speed"] = st["top_speed"] * (1.0 + 0.045 * eng + 0.025 * exh)
	st["accel"] = min(100.0, st["accel"] + 6.0 * eng + 3.0 * exh)
	st["power"] = st["power"] * (1.0 + 0.06 * eng + 0.04 * exh)
	st["handling"] = min(100.0, st["handling"] + 4.0 * tyr)
	st["brake"] = min(100.0, st["brake"] + 4.0 * tyr)
	st["susp"] = min(100.0, st["susp"] + 5.0 * sus)
	st["weight"] = st["weight"] - 2.0 * eng - 1.5 * exh
	return st


static func upgrade_cost(level: int) -> int:
	return UPGRADE_COST * (level + 1)
