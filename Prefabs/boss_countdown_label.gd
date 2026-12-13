extends Label


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	var seconds = get_tree().current_scene.boss_seconds_left
	
	if (seconds <= 0):
		$"..".hide()
	else:
		$"..".show()
		text = "Boss in %d:%2d" % [
			seconds / 60,
			seconds % 60
		]
