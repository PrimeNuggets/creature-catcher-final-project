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

var follow_offset: Vector2 = Vector2.ZERO
var owner_body: CharacterBody2D

@export var follow_speed: float = 250.0
@export var follow_threshold: float = 3.0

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

@export var currentHP: float = 0:
	set(value):
		var previousHP := currentHP
		currentHP = value
		
		if is_node_ready():
			if currentHP <= 0:
				health_bar.hide()
				health_timer.stop()
			elif currentHP < previousHP:
				show_health_bar()

@export var catch_rate: int = 50 #% at full hp

var chase_target: Node2D
@export var attack_range: float = 20.0
@export var chase_speed_multiplier: float = 2.0

@export var attack_cooldown: float = 1.0
var attack_time_left: float = 0.0

@export var wandering_distance: float = 64.0
@export var travel_pixels_per_speed: float = 16.0

@onready var sprite: Sprite2D = $Sprite2D

@onready var world_border := get_tree().get_first_node_in_group("game_level").get_node("World_Border")

@onready var top_wall: CollisionShape2D = world_border.get_node("TopWall")
@onready var bottom_wall: CollisionShape2D = world_border.get_node("BottomWall")
@onready var left_wall: CollisionShape2D = world_border.get_node("LeftWall")
@onready var right_wall: CollisionShape2D = world_border.get_node("RightWall")

var health_bar: ProgressBar
var health_timer: Timer

var target: Vector2
var idle_time_left: float

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	health_bar_create()
	set_physics_process(multiplayer.is_server() && !(variant == "boss" && !visible))
	currentHP = int(stats.hp)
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


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	
	attack_time_left = maxf(attack_time_left - delta, 0.0)
	
	if is_tamed():
		if current_state in [States.CHASE, States.ATTACK]:
			companion_combat(delta)
		else:
			follow_owner(delta)
		return
	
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
			
			if chase_target.is_queued_for_deletion():
				stop_chasing()
				return
			
			var target_entity: Node
			var targeting_player := chase_target is CharacterBody2D
			
			if targeting_player:
				target_entity = chase_target.get_parent()
			elif chase_target.is_in_group("companions"):
				target_entity = chase_target
			else:
				stop_chasing()
				return
			
			if float (target_entity.get("currentHP")) <= 0:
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
				
				if targeting_player:
					alert_companions(chase_target)
					target_entity.call("take_damage", int(stats["attack"]))
				else:
					target_entity.call("take_damage", int(stats["attack"]), self)
			
func pick_wander_target() -> Vector2:
	var offset := Vector2(
		randf_range(-wandering_distance, wandering_distance),
		randf_range(-wandering_distance, wandering_distance)
	)
	return keep_on_screen(position + offset)
	
func keep_on_screen(destination: Vector2) -> Vector2:
	var slimes := get_parent() as Node2D
	var half_size := sprite.get_rect().size / 2.0
	
	var left := left_wall.global_position.x + left_wall.shape.get_rect().size.x / 2.0
	var right := right_wall.global_position.x - right_wall.shape.get_rect().size.x / 2.0
	var top := top_wall.global_position.y + top_wall.shape.get_rect().size.y / 2.0
	var bottom := bottom_wall.global_position.y - bottom_wall.shape.get_rect().size.y / 2.0

	var minimum := slimes.to_local(Vector2(left, top))
	var maximum := slimes.to_local(Vector2(right, bottom))
	
	return destination.clamp(
		minimum + half_size,
		maximum - half_size
	)

func take_damage(amount: int, attacker: Node2D) -> void:
	if not multiplayer.is_server() or is_queued_for_deletion():
		return
	
	currentHP = maxf(currentHP - amount, 0)
	print("Slime ", name, " took ", amount, " damage. HP: ", currentHP)
	
	play_hit_sfx.rpc()
	if currentHP == 0:
		if variant == "boss":
			determine_winner(attacker)
		
		change_slime_state(States.DEAD)
		return
	
	if not is_tamed() and attacker is CharacterBody2D:
		alert_companions(attacker)
	
	start_chasing(attacker)

func start_chasing(attacker: Node2D):
	chase_target = attacker
	change_slime_state(States.CHASE)
	
func stop_chasing() -> void:
	chase_target = null
	idle_time_left = randf_range(0.5, 1.5)
	change_slime_state(States.IDLE)

@rpc("authority", "call_local", "reliable")
func play_hit_sfx():
	var sound = $HurtSFX as AudioStreamPlayer2D
	var sound_pos = sound.global_position
	sound.reparent(get_tree().current_scene)
	sound.global_position = sound_pos
	sound.finished.connect(sound.queue_free)
	sound.play()
	
	var next_sound = AudioStreamPlayer2D.new()
	next_sound.name = "HurtSFX"
	next_sound.stream = sound.stream
	next_sound.volume_db = sound.volume_db
	add_child(next_sound)

func change_slime_state(new_state: States) -> void:
	previous_state = current_state
	current_state = new_state
	on_state_change()

func on_state_change() -> void:
	match(current_state):
		States.DEAD:
			if is_tamed():
				PartyManager.recover_creature(owner_peer_id, unique_id)
			if (variant == "boss"):
				remove.rpc()
			else: queue_free()
			return

@rpc("authority", "call_local", "reliable")
func remove():
	queue_free()

func get_capture_data():
	return {
		"unique_id": unique_id,
		"species": "slime",
		"base_stats": stats.duplicate(true),
		"hp": currentHP, #current hp
		"variant": variant,
		"shiny": shiny,
		"summoned": false,
		"recovering": false,
		"texture_path": sprite.texture.resource_path
	}

func is_tamed() -> bool:
	return owner_type != "wild"

func follow_owner(delta: float) -> void:
	if not is_instance_valid(owner_body):
		return

	var follow_position := owner_body.global_position + follow_offset

	var distance := global_position.distance_to(follow_position)

	if distance > follow_threshold:
		if current_state != States.WALK:
			change_slime_state(States.WALK)

		global_position = global_position.move_toward(
			follow_position,
			follow_speed * delta
		)
	else:
		if current_state != States.IDLE:
			change_slime_state(States.IDLE)

func alert_companions(player_body: Node2D) -> void:
	var player_id := player_body.get_parent().name.to_int()
	
	for companion in get_tree().get_nodes_in_group("companions"):
		if companion.owner_peer_id == player_id:
			if not companion.is_queued_for_deletion():
				companion.start_chasing(self)

func companion_combat(delta: float) -> void:
	if not is_instance_valid(chase_target):
		stop_chasing()
		return
	
	if chase_target.is_queued_for_deletion():
		stop_chasing()
		return
	
	if not chase_target.is_in_group("slimes"):
		stop_chasing()
		return
	
	var distance := global_position.distance_to(
		chase_target.global_position
	)
	
	if distance > attack_range + 0.1:
		if current_state != States.CHASE:
			change_slime_state(States.CHASE)
			
		var step := minf(
			follow_speed * delta,
			distance - attack_range
		)
		
		global_position = global_position.move_toward(
			chase_target.global_position,
			step
		)
		return
	
	if current_state != States.ATTACK:
		change_slime_state(States.ATTACK)
		
	if attack_time_left <= 0.0:
		attack_time_left = attack_cooldown
		chase_target.call("take_damage", int(stats["attack"]), self)
	
func health_bar_create() -> void:
	health_bar = ProgressBar.new()
	health_bar.name = "HealthBar"
	health_bar.show_percentage = false
	health_bar.min_value = 0
	health_bar.max_value = stats.hp
	health_bar.value = currentHP
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_bar.z_index = 10
	
	var background := StyleBoxFlat.new()
	background.bg_color = Color("#292929")
	health_bar.add_theme_stylebox_override("background", background)
	
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#33E633")
	health_bar.add_theme_stylebox_override("fill", fill)
	
	health_bar.custom_minimum_size = Vector2(24, 4)
	health_bar.size = Vector2(24, 4)
	health_bar.position = Vector2(-12, -18)
	
	add_child(health_bar)
	
	var border := ColorRect.new()
	border.name = "Border"
	border.size = Vector2(26, 6)
	border.position = Vector2(-1, -1)
	border.show_behind_parent = true
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	health_bar.add_child(border)
	
	health_timer = Timer.new()
	health_timer.name = "HideTimer"
	health_timer.wait_time = 2.0
	health_timer.one_shot = true

	health_bar.add_child(health_timer)
	health_timer.timeout.connect(health_bar.hide)
	
	health_bar.hide()

func show_health_bar() -> void:
	health_bar.max_value = stats.hp
	health_bar.value = currentHP
	health_bar.show()
	health_timer.start()
	
func determine_winner(attacker: Node2D) -> void:
	var winner_id: int
	
	if attacker is CharacterBody2D:
		winner_id = attacker.get_parent().name.to_int()	
		print("Boss defeated by player: ", winner_id)
	elif attacker.is_in_group("companions"):
		winner_id = attacker.owner_peer_id
		print("Boss defeated by slime belonging to: ", winner_id)
	else:
		return
	
	var level := get_tree().get_first_node_in_group("game_level")
	
	if level != null:
		level.call("declare_winner", winner_id)
