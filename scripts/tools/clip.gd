extends Node
## Drives the touch controls directly (the HUD copies them onto the bike each
## frame) and lets the movie writer record the ride.

var world: Node
var touch: Node
var max_kmh: float = 0.0

func _ready() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	await _wait(90)
	touch = world.hud.touch
	touch.throttle = 1.0
	await _ride(100)
	touch.steer = 0.22
	await _ride(35)
	touch.steer = -0.18
	await _ride(35)
	touch.steer = 0.0
	await _ride(50)
	if world.get("cam"):
		world.cam.set_mode(2)
	await _ride(50)
	touch.throttle = 0.0
	touch.brake = 1.0
	await _ride(50)
	print("CLIP max_kmh=", max_kmh)
	get_tree().quit()

func _ride(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame
		max_kmh = maxf(max_kmh, world.bike.speed_mps * 3.6)

func _wait(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame
