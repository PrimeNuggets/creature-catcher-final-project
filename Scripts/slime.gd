extends Node2D

@export var stats = {
	"hp": 5,
	"attack": 2,
	"speed": 2
}

enum States {
	IDLE,
	WALK,
	ATTACK,
	HURT,
	DEAD
}
var current_state: States = States.IDLE
var previous_state: States = States.IDLE


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
