extends Node2D

@export var stats = {
	"hp": 10,
	"attack": 5,
	"speed": 5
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

func change_state(state: States):
	previous_state = current_state
	current_state = state


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
