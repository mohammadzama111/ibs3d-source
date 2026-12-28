extends Node
func _ready() -> void:
	var blocks: = WorldLayout.city_blocks()
	print("DBG15 total ", blocks.size())
	var out: = ""
	for i in range(blocks.size()):
		var r: Rect2 = blocks[i]
		out += "%d:(%.0f,%.0f) " % [i, r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5]
	print("DBG15 ", out)
	get_tree().quit()
