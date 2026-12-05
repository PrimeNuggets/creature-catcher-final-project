extends Node2D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if ($VBoxContainer/Start.button_pressed):
		WindowControls.single_player = true
		get_tree().change_scene_to_file("res://Scenes/grasslevel.tscn")
	if ($VBoxContainer/Start2.button_pressed):
		get_tree().change_scene_to_file("res://Scenes/multiplayer.tscn")
