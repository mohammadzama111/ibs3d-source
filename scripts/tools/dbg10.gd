extends Node

# Checks the headlight follows the clock at night, and that a manual toggle wins over the clock.
var world: Node
var bike: Node

func _ready() -> void :
	world = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	for i in range(70):
		await get_tree().physics_frame
	bike = world.bike
	world.clock.hours = 21.0
	for i in range(40):
		await get_tree().physics_frame
	print("21:00 -> energy=%.2f lights_on=%s manual=%s" % [bike.model.headlight_spot.light_energy, str(bike.lights_on), str(bike.lights_manual)])

	bike.set_lights(false, true)
	for i in range(90):
		await get_tree().physics_frame
	print("rider turned them off -> energy=%.2f lights_on=%s manual=%s" % [bike.model.headlight_spot.light_energy, str(bike.lights_on), str(bike.lights_manual)])

	world.clock.hours = 12.0
	for i in range(40):
		await get_tree().physics_frame
	print("noon -> energy=%.2f lights_on=%s" % [bike.model.headlight_spot.light_energy, str(bike.lights_on)])
	get_tree().quit()
