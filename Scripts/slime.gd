extends Node2D

@export var stats = {
	"hp": 10,
	"attack": 2,
	"speed": 2
}

var unique_id: int
@export var shiny: bool = false
@export var variant: String

var owner_peer_id: int = 0
var owner_type: String = "wild"

enum States {
	IDLE,
	WALK,
	ATTACK,
	HURT,
	DEAD,
	CHASE
}
@export var current_state: States = States.IDLE
var previous_state: States = States.IDLE

@export var currentHP: float = 0

@export var catch_rate: int = 6 #% at full hp

var chase_target: Node2D
@export var attack_range: float = 20.0
@export var chase_speed_multiplier: float = 2.0

@export var attack_cooldown: float = 1.0
var attack_time_left: float = 0.0

@export var wandering_distance: float = 64.0
@export var travel_pixels_per_speed: float = 16.0

@onready var sprite: Sprite2D = $Sprite2D

var target: Vector2
var idle_time_left: float

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	set_physics_process(multiplayer.is_server())
	idle_time_left = randf_range(0.5, 1.5)
	if (sprite.texture.resource_path == "res://Graphics/Slime2.png"):
		variant = "red"
	elif (sprite.texture.resource_path == "res://Graphics/Slime3.png"):
		variant = "blue"
		
	if is_tamed():
		print("Summoned ", variant, " slime")
		print("Owner ID: ", owner_peer_id)
		print("Creature ID: ", unique_id)
		print("Current HP: ", currentHP)
	currentHP = int(stats.hp)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	if is_tamed():
		return
	
	attack_time_left = maxf(attack_time_left - delta, 0.0)
	
	match current_state:
		States.IDLE:
			idle_time_left -= delta
			if idle_time_left <= 0.0:
				target = pick_wander_target()
				change_slime_state(States.WALK)
		
		States.WALK:
			var move_speed := float(stats["speed"]) * travel_pixels_per_speed
			position = position.move_toward(target, move_speed * delta)
			
			if position.is_equal_approx(target):
				idle_time_left = randf_range(0.5, 1.5)
				change_slime_state(States.IDLE)
				
		States.CHASE, States.ATTACK:
			if not is_instance_valid(chase_target):
				stop_chasing()
				return
				
			var target_player := chase_target.get_parent()
			if int(target_player.get("currentHP")) <= 0:
				stop_chasing()
				return
			
			var slimes := get_parent() as Node2D
			var player_pos := slimes.to_local(chase_target.global_position)
			var distance := position.distance_to(player_pos)
				
			if distance > attack_range + 0.1:
				if current_state != States.CHASE:
					change_slime_state(States.CHASE)
				
				var speed := float(stats["speed"]) * travel_pixels_per_speed
				speed *= chase_speed_multiplier
				var step := minf(speed * delta, distance - attack_range)
				position = keep_on_screen(position.move_toward(player_pos, step))
				return
				
			if current_state != States.ATTACK:
				change_slime_state(States.ATTACK)
			
			if attack_time_left <= 0.0:
				attack_time_left = attack_cooldown
				target_player.call("take_damage", int(stats["attack"]))
			
func pick_wander_target() -> Vector2:
	var offset := Vector2(
		randf_range(-wandering_distance, wandering_distance),
		randf_range(-wandering_distance, wandering_distance)
	)
	return keep_on_screen(position + offset)
	
func keep_on_screen(destination: Vector2) -> Vector2:
	var slimes := get_parent() as Node2D
	var screen_to_local := slimes.get_global_transform_with_canvas().affine_inverse()
	var bounds := screen_to_local * get_viewport_rect()
	var half_size := sprite.get_rect().size / 2.0
	
	return destination.clamp(
		bounds.position + half_size,
		bounds.end - half_size
	)

func take_damage(amount: int, attacker: Node2D) -> void:
	if not multiplayer.is_server() or is_queued_for_deletion():
		return
	
	currentHP = maxf(currentHP - amount, 0)
	print("Slime ", name, " took ", amount, " damage. HP: ", currentHP)
	
	if currentHP == 0:
		change_slime_state(States.DEAD)
		queue_free()
		return
	
	start_chasing(attacker)

func start_chasing(attacker: Node2D):
	chase_target = attacker
	change_slime_state(States.CHASE)
	
func stop_chasing() -> void:
	chase_target = null
	idle_time_left = randf_range(0.5, 1.5)
	change_slime_state(States.IDLE)

func change_slime_state(new_state: States) -> void:
	previous_state = current_state
	current_state = new_state

func get_capture_data():
	return {
		"unique_id": unique_id,
		"species": "slime",
		"base_stats": stats.duplicate(true),
		"hp": currentHP, #current hp
		"variant": variant,
		"shiny": shiny,
		"summoned": false,
		"texture_path": sprite.texture.resource_path
	}

func is_tamed() -> bool:
	return owner_type != "wild"
