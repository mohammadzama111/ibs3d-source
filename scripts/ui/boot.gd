extends Node



func _ready() -> void :
	if not FileAccess.file_exists("user://profile.cfg"):
		GameState.set_setting("quality", QualityPresets.auto_index())
		GameState.save_all()
	GameState.save_all()
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
