extends Node2D

@export var stats = {
	"hp": 10,
	"attack": 5,
	"speed": 250
}

enum States {
	IDLE,
	WALK,
	ATTACK,
	CATCH,
	HURT,
	DEAD
}
var current_state: States = States.IDLE
var previous_state: States = States.IDLE
var facing: int
var vFacing: int

var player
var player_number

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	var moving = {
		"x": Input.is_action_pressed("Left") || Input.is_action_pressed("Right"),
		"y": Input.is_action_pressed("Up") || Input.is_action_pressed("Down")
	}
	var attacking = false
	var catching = false
	if (vFacing == -1):
		$CharacterBody2D/AnimatedSprite2D.play("up")
	if (vFacing == 1):
		$CharacterBody2D/AnimatedSprite2D.play("down")
	if (facing == -1):
		$CharacterBody2D/AnimatedSprite2D.play("left")
	if (facing == 1):
		$CharacterBody2D/AnimatedSprite2D.play("right")
	match (current_state):
		States.IDLE:
			$CharacterBody2D.velocity.x = 0
			$CharacterBody2D.velocity.y = 0
			$CharacterBody2D/AnimatedSprite2D.frame = 0
			$CharacterBody2D/AnimatedSprite2D.speed_scale = 0
			if (attacking):
				change_state(States.ATTACK)
			if (moving.x || moving.y):
				change_state(States.WALK)
		States.WALK:
			move()
			if (attacking):
				change_state(States.ATTACK)
			if (!moving.x && !moving.y):
				change_state(States.IDLE)
		States.ATTACK:
			attack()
		States.CATCH:
			catch()

func _physics_process(delta: float) -> void:
	$CharacterBody2D.move_and_slide()
		
func move():
	var direction = Vector2(
		Input.get_axis("Left", "Right"),
		Input.get_axis("Up", "Down")
	)
	if direction.x != 0:
		facing = int(sign(direction.x))
	else:
		facing = 0
	if direction.y != 0:
		vFacing = int(sign(direction.y))
	else:
		vFacing = 0
	$CharacterBody2D/AnimatedSprite2D.speed_scale = 1

	$CharacterBody2D.velocity = direction.normalized() * stats.speed
	
func attack():
	pass
	
func catch():
	pass
	
func change_state(state: States):
	previous_state = current_state
	current_state = state
