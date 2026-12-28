class_name WorldLayout
extends RefCounted





const WORLD_HALF: = 1600.0
const CITY_HALF: = 420.0
const MOUNTAIN_START_Z: = -950.0
const SPAWN: = Vector3(0, 0.6, 40)
const SPAWN_YAW: = 0.0

const ZONE_CITY: = "city"
const ZONE_VILLAGE: = "village"
const ZONE_HIGHWAY: = "highway"
const ZONE_MOUNTAIN: = "mountain"
const ZONE_INDUSTRIAL: = "industrial"


static func mountain_height(x: float, z: float) -> float:
	if z > MOUNTAIN_START_Z:
		return 0.0
	var t: = clampf((MOUNTAIN_START_Z - z) / 1150.0, 0.0, 1.0)
	var s: = t * t * (3.0 - 2.0 * t)
	var base: = 245.0 * s
	var ridge: = 30.0 * sin(x * 0.0055) * s
	var bump: = 14.0 * sin(x * 0.019 + z * 0.013) * s
	# two finer octaves: without them the ghat is one smooth ramp and reads as a flat plane at eye level
	var fold: = 6.5 * sin(x * 0.031 + z * 0.024) * sin(z * 0.037 - x * 0.019) * s
	var grain: = 1.6 * sin(x * 0.089 - z * 0.071) * s
	return maxf(0.0, base + ridge + bump + fold + grain)


static func zone_at(pos: Vector3) -> String:
	if pos.z < MOUNTAIN_START_Z:
		return ZONE_MOUNTAIN
	if pos.x > 560.0 and pos.z > 0.0 and pos.z < 470.0:
		return ZONE_INDUSTRIAL
	if pos.x < -520.0 and pos.z > 120.0:
		return ZONE_VILLAGE
	if absf(pos.x) < 90.0 and pos.z > 420.0:
		return ZONE_HIGHWAY
	return ZONE_CITY



static func roads() -> Array:
	var out: Array = []


	for x in [-360.0, -240.0, -120.0, 0.0, 120.0, 240.0, 360.0]:
		var pts: = PackedVector3Array()
		var z: = -420.0
		while z <= 420.0:
			pts.append(Vector3(x, 0.02, z))
			z += 60.0
		out.append({"name": "City St %d" % int(x), "points": pts, "width": 14.0, 
			"surface": "asphalt", "closed": false, "kind": "city"})
	for z2 in [-360.0, -240.0, -120.0, 0.0, 120.0, 240.0, 360.0]:
		var pts2: = PackedVector3Array()
		var x2: = -420.0
		while x2 <= 420.0:
			pts2.append(Vector3(x2, 0.02, z2))
			x2 += 60.0
		out.append({"name": "City Ave %d" % int(z2), "points": pts2, "width": 14.0, 
			"surface": "asphalt", "closed": false, "kind": "city"})


	var ring: = PackedVector3Array()
	var corners: = [Vector3(-420, 0.02, -420), Vector3(420, 0.02, -420), 
		Vector3(420, 0.02, 420), Vector3(-420, 0.02, 420)]
	for i in range(4):
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var steps: = 14
		for s in range(steps):
			ring.append(a.lerp(b, float(s) / float(steps)))
	ring.append(corners[0])
	out.append({"name": "Ring Road", "points": ring, "width": 18.0, 
		"surface": "asphalt", "closed": true, "kind": "ring"})


	var fly: = PackedVector3Array()
	for x in [-460.0, -320.0, -160.0, 0.0, 160.0, 320.0, 460.0]:
		var y: = 8.0
		if absf(x) > 380.0:
			y = lerpf(0.05, 8.0, clampf((460.0 - absf(x)) / 80.0, 0.0, 1.0))
		fly.append(Vector3(x, y, -60.0))
	out.append({"name": "Flyover", "points": fly, "width": 12.0, 
		"surface": "concrete", "closed": false, "kind": "flyover"})


	var vpts: = PackedVector3Array()
	vpts.append(Vector3(-420, 0.02, 140))
	vpts.append(Vector3(-520, 0.02, 170))
	vpts.append(Vector3(-620, 0.02, 215))
	vpts.append(Vector3(-720, 0.02, 255))
	vpts.append(Vector3(-820, 0.02, 300))
	out.append({"name": "Village Road", "points": vpts, "width": 9.0, 
		"surface": "concrete", "closed": false, "kind": "village"})


	var vl: = PackedVector3Array()
	var lane_pts: = [Vector3(-820, 0.02, 300), Vector3(-760, 0.02, 370), 
		Vector3(-660, 0.02, 392), Vector3(-580, 0.02, 330), 
		Vector3(-620, 0.02, 240), Vector3(-740, 0.02, 215)]
	for p in lane_pts:
		vl.append(p)
	vl.append(lane_pts[0])
	out.append({"name": "Village Lanes", "points": vl, "width": 3.2, 
		"surface": "dirt", "closed": true, "kind": "village"})


	var hw: = PackedVector3Array()
	var z3: = 420.0
	while z3 <= 1420.0:
		hw.append(Vector3(0, 0.02, z3))
		z3 += 80.0
	out.append({"name": "NH-44", "points": hw, "width": 24.0, 
		"surface": "asphalt", "closed": false, "kind": "highway"})


	var hn: = PackedVector3Array()
	var z4: = -420.0
	while z4 >= -980.0:
		hn.append(Vector3(0, 0.02, z4))
		z4 -= 70.0
	out.append({"name": "NH-7", "points": hn, "width": 24.0, 
		"surface": "asphalt", "closed": false, "kind": "highway"})


	var mpts: = PackedVector3Array()
	var raw: = [
		Vector2(0, -980), Vector2(70, -1060), Vector2(190, -1120), 
		Vector2(300, -1190), Vector2(330, -1290), Vector2(240, -1360), 
		Vector2(90, -1400), Vector2(-20, -1470), Vector2(-140, -1530), 
		Vector2(-240, -1600), Vector2(-270, -1700), Vector2(-180, -1790), 
		Vector2(-30, -1840), Vector2(120, -1890), Vector2(230, -1960), 
		Vector2(250, -2060), Vector2(190, -2140), 
	]
	# The points were 70 m apart and only THOSE got a height, so the ribbon ran straight between them
	# while the hill kept rising underneath: mid-segment the road was buried, and from a bike camera
	# you looked at the inside of the mountain. Sample the line every 8 m and take the height at each
	# sample, so the road follows the hill it is cut into.
	for i in range(raw.size() - 1):
		var a: Vector2 = raw[i]
		var b: Vector2 = raw[i + 1]
		var seg: = a.distance_to(b)
		var n: = maxi(1, int(ceil(seg / 8.0)))
		for k in range(n):
			var t: float = float(k) / float(n)
			var x: float = lerpf(a.x, b.x, t)
			var z: float = lerpf(a.y, b.y, t)
			mpts.append(Vector3(x, mountain_height(x, z) + 0.25, z))
	var last: Vector2 = raw[raw.size() - 1]
	mpts.append(Vector3(last.x, mountain_height(last.x, last.y) + 0.25, last.y))
	out.append({"name": "Ghat Road", "points": mpts, "width": 10.0, 
		"surface": "asphalt", "closed": false, "kind": "mountain"})


	var ind: = PackedVector3Array()
	ind.append(Vector3(420, 0.02, 180))
	ind.append(Vector3(520, 0.02, 180))
	ind.append(Vector3(620, 0.02, 190))
	out.append({"name": "Industrial Spur", "points": ind, "width": 13.0, 
		"surface": "asphalt", "closed": false, "kind": "industrial"})
	for x in [620.0, 800.0, 980.0]:
		var ip: = PackedVector3Array()
		for z5 in [60.0, 140.0, 240.0, 340.0, 420.0]:
			ip.append(Vector3(x, 0.02, z5))
		out.append({"name": "Works Rd %d" % int(x), "points": ip, "width": 11.0, 
			"surface": "concrete", "closed": false, "kind": "industrial"})
	for z6 in [60.0, 240.0, 420.0]:
		var ip2: = PackedVector3Array()
		for x3 in [620.0, 720.0, 800.0, 890.0, 980.0]:
			ip2.append(Vector3(x3, 0.02, z6))
		out.append({"name": "Works Cross %d" % int(z6), "points": ip2, "width": 11.0, 
			"surface": "concrete", "closed": false, "kind": "industrial"})

	return out



static func city_blocks() -> Array:
	var blocks: Array = []
	var coords: = [-360.0, -240.0, -120.0, 0.0, 120.0, 240.0, 360.0]
	for i in range(coords.size() - 1):
		for j in range(coords.size() - 1):
			var x0: float = coords[i] + 9.0
			var x1: float = coords[i + 1] - 9.0
			var z0: float = coords[j] + 9.0
			var z1: float = coords[j + 1] - 9.0
			blocks.append(Rect2(Vector2(x0, z0), Vector2(x1 - x0, z1 - z0)))
	return blocks


static func industrial_blocks() -> Array:
	var blocks: Array = []
	for x in [620.0, 800.0]:
		for z in [60.0, 240.0]:
			blocks.append(Rect2(Vector2(x + 7.0, z + 7.0), Vector2(160.0, 160.0)))
	return blocks


static func zones() -> Array:
	return [
		{"id": ZONE_CITY, "name": "Shahpur City", "rect": Rect2(-430, -430, 860, 860), 
			"color": Color("#ff8a1e")}, 
		{"id": ZONE_VILLAGE, "name": "Rampur Village", "rect": Rect2(-960, 150, 470, 320), 
			"color": Color("#37d67a")}, 
		{"id": ZONE_HIGHWAY, "name": "NH-44 Highway", "rect": Rect2(-40, 420, 80, 1000), 
			"color": Color("#4aa3ff")}, 
		{"id": ZONE_MOUNTAIN, "name": "Ghat Mountains", "rect": Rect2(-720, -2200, 1450, 1250), 
			"color": Color("#b388ff")}, 
		{"id": ZONE_INDUSTRIAL, "name": "Industrial Estate", "rect": Rect2(560, 40, 470, 400), 
			"color": Color("#ffd166")}, 
	]


static func pois() -> Array:
	return [
		{"name": "Garage", "pos": Vector3(0, 0, 90), "icon": "garage", "color": Color("#ff8a1e")}, 
		{"name": "Fuel Pump NH-44", "pos": Vector3(0, 0, 980), "icon": "fuel", "color": Color("#37d67a")}, 
		{"name": "Fuel Pump Works", "pos": Vector3(700, 0, 240), "icon": "fuel", "color": Color("#37d67a")}, 
		{"name": "Toll Plaza", "pos": Vector3(0, 0, 700), "icon": "toll", "color": Color("#4aa3ff")}, 
		{"name": "Bus Stand", "pos": Vector3(120, 0, -120), "icon": "bus", "color": Color("#4aa3ff")}, 
		{"name": "Village Temple", "pos": Vector3(-800, 0, 430), "icon": "temple", "color": Color("#ffd166")}, 
		{"name": "Factory", "pos": Vector3(900, 0, 380), "icon": "factory", "color": Color("#ffd166")}, 
		{"name": "Ghat Viewpoint", "pos": Vector3(190, 0, -2140), "icon": "view", "color": Color("#b388ff")}, 
		{"name": "Market Chowk", "pos": Vector3(0, 0, 0), "icon": "market", "color": Color("#ff8a1e")}, 
	]




static func missions() -> Array:
	return [
		{
			"id": "m_delivery_city", "type": "delivery", "name": "Morning Delivery", 
			"desc": "Pick up the parcel at Market Chowk and drop it across town before the shop opens.", 
			"start": Vector3(0, 0, 0), "pickup": Vector3(240, 0, -240), 
			"waypoints": [Vector3(-240, 0, 240)], "time": 150.0, "reward": 350, "xp": 90, 
			"zone": ZONE_CITY, 
		}, 
		{
			"id": "m_ring_race", "type": "checkpoint_race", "name": "Ring Road Sprint", 
			"desc": "Six checkpoints around the ring road. Keep the throttle pinned.", 
			"start": Vector3(-420, 0, -300), "pickup": Vector3.ZERO, 
			"waypoints": [Vector3(-420, 0, 300), Vector3(0, 0, 420), Vector3(420, 0, 300), 
				Vector3(420, 0, -300), Vector3(0, 0, -420), Vector3(-420, 0, -420)], 
			"time": 110.0, "reward": 500, "xp": 130, "zone": ZONE_CITY, 
		}, 
		{
			"id": "m_village_run", "type": "time_trial", "name": "Village Run", 
			"desc": "Ride out to Rampur, round the temple and be back at the garage in time.", 
			"start": Vector3(0, 0, 90), "pickup": Vector3.ZERO, 
			"waypoints": [Vector3(-620, 0, 215), Vector3(-760, 0, 370), Vector3(-660, 0, 392)], 
			"time": 220.0, "reward": 600, "xp": 160, "zone": ZONE_VILLAGE, 
		}, 
		{
			"id": "m_highway_dash", "type": "distance", "name": "Highway Dash", 
			"desc": "Three kilometres down NH-44 with the needle buried.", 
			"start": Vector3(0, 0, 460), "pickup": Vector3.ZERO, 
			"waypoints": [Vector3(0, 0, 1380)], "time": 130.0, "reward": 700, "xp": 180, 
			"zone": ZONE_HIGHWAY, "distance": 900.0, 
		}, 
		{
			"id": "m_ghat_climb", "type": "time_trial", "name": "Ghat Climb", 
			"desc": "From the mountain foot to the viewpoint. The switchbacks are the test.", 
			"start": Vector3(0, 0, -960), "pickup": Vector3.ZERO, 
			"waypoints": [Vector3(330, 0, -1290), Vector3(-270, 0, -1700), Vector3(190, 0, -2140)], 
			"time": 260.0, "reward": 900, "xp": 240, "zone": ZONE_MOUNTAIN, 
		}, 
		{
			"id": "m_parking", "type": "parking", "name": "Garage Parking", 
			"desc": "Stop inside the marked bay at the garage, wheels straight, under 25 km/h.", 
			"start": Vector3(0, 0, 90), "pickup": Vector3.ZERO, 
			"waypoints": [Vector3(30, 0, 140)], "time": 70.0, "reward": 300, "xp": 80, 
			"zone": ZONE_CITY, 
		}, 
		{
			"id": "m_explore", "type": "explore", "name": "Explore Bharat", 
			"desc": "Visit the market, the village temple, the toll plaza, the factory and the viewpoint.", 
			"start": Vector3(0, 0, 0), "pickup": Vector3.ZERO, 
			"waypoints": [Vector3(120, 0, -120), Vector3(-760, 0, 370), Vector3(0, 0, 700), 
				Vector3(890, 0, 420), Vector3(190, 0, -2140)], 
			"time": 0.0, "reward": 800, "xp": 220, "zone": ZONE_CITY, 
		}, 
		{
			"id": "m_precision", "type": "precision", "name": "Precision Ride", 
			"desc": "Thread the cone corridor at the industrial estate without clipping a cone.", 
			"start": Vector3(640, 0, 240), "pickup": Vector3.ZERO, 
			"waypoints": [Vector3(980, 0, 240)], "time": 90.0, "reward": 550, "xp": 150, 
			"zone": ZONE_INDUSTRIAL, 
		}, 
	]


static func fuel_pumps() -> Array:
	return [
		{"pos": Vector3(-14, 0, 980), "radius": 9.0}, 
		{"pos": Vector3(686, 0, 240), "radius": 9.0}, 
	]


static func landmarks() -> Array:
	return [
		Vector3(0, 0, 0), Vector3(-800, 0, 430), Vector3(0, 0, 700), 
		Vector3(900, 0, 380), Vector3(190, 0, -2140), 
	]




static func road_circuit(road: Dictionary) -> PackedVector3Array:
	var pts: PackedVector3Array = road["points"]
	var width: float = float(road["width"])
	var off: = width * 0.25
	var loop: = PackedVector3Array()
	var n: = pts.size()
	if n < 2:
		return loop

	for i in range(n):
		var dir: = Vector3.FORWARD
		if i < n - 1:
			dir = (pts[i + 1] - pts[i])
		else:
			dir = (pts[i] - pts[i - 1])
		dir.y = 0.0
		if dir.length() < 0.001:
			continue
		dir = dir.normalized()
		var left: = Vector3( - dir.z, 0.0, dir.x)
		loop.append(pts[i] + left * off)

	for i in range(n - 1, -1, -1):
		var dir2: = Vector3.FORWARD
		if i > 0:
			dir2 = (pts[i - 1] - pts[i])
		else:
			dir2 = (pts[i] - pts[i + 1])
		dir2.y = 0.0
		if dir2.length() < 0.001:
			continue
		dir2 = dir2.normalized()
		var left2: = Vector3( - dir2.z, 0.0, dir2.x)
		loop.append(pts[i] + left2 * off)
	return loop
