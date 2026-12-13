extends Node

var single_player: bool
var spawn_boss: bool = false

func _ready() -> void:
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func _on_server_disconnected() -> void:
	return_to_menu.call_deferred()

func return_to_menu() -> void:
	multiplayer.multiplayer_peer = null
	spawn_boss = false
	single_player = false
	PartyManager.parties.clear()
	PartyManager.next_creature_id = 1
	get_tree().change_scene_to_file("res://Scenes/intro.tscn")

func _process(delta: float) -> void:
	if (Input.is_action_just_pressed("Quit")):
		get_tree().quit()
	if (Input.is_action_just_pressed("Fullscreen")):
		if (DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
