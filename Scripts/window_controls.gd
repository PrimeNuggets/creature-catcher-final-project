extends Node

var single_player: bool
var spawn_boss: bool = false

func _process(delta: float) -> void:
	if (Input.is_action_just_pressed("Quit")):
		get_tree().quit()
	if (Input.is_action_just_pressed("Fullscreen")):
		if (DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
