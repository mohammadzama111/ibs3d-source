extends SceneTree
func _init() -> void:
	for id in ["gully_100", "cheetah_200", "sultan_350", "vajra_650", "nagari_160", "dangal_250", "himalaya_400", "rajwada_350"]:
		print("-- ", id)
		var b = BikeModel.create(BikeDB.get_bike(id), Color("#1f6feb"), "alloy")
		b.free()
	quit()
