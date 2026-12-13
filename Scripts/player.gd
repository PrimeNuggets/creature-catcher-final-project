extends Node2D

@export var stats = {
	"hp": 20,
	"attack": 2,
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

@export var player: int
@export var player_number: int

@export var currentHP: int = 0:
	set(value):
		var previousHP := currentHP
		currentHP = value
		
		if is_node_ready():
			update_player_hp()
			
			if currentHP < previousHP and currentHP > 0:
				show_health_bar()

const slashDistance := 20.0
const slashDuration := 0.15

var attack_direction := Vector2.DOWN
var slash_in_progress := false
@onready var slash_fx: Sprite2D = $CharacterBody2D/AttackEffect
@onready var slash_hitbox: ShapeCast2D = $CharacterBody2D/AttackEffect/SlashHitbox
var slash_check_pending := false
@onready var sprite: AnimatedSprite2D = $CharacterBody2D/AnimatedSprite2D

@onready var party = PartyManager.get_party(name.to_int())

@export var respawn_delay: float = 10.0

@onready var body: CharacterBody2D = $CharacterBody2D
@onready var normal_collision_layer: int = body.collision_layer
@onready var normal_collision_mask: int = body.collision_mask

var player_spawnpoint: Vector2

@onready var health_bar: ProgressBar = $CharacterBody2D/HealthBar
@onready var health_timer: Timer = $CharacterBody2D/HealthBar/HideTimer

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if multiplayer.is_server():
		player_spawnpoint = body.global_position
	currentHP = int(stats["hp"])
	$"CharacterBody2D/RespawnText".hide()
	var sync := $InputSynchronizer
	print ("Player ", name, " | Synchronizer authority: ", sync.get_multiplayer_authority())
	update_player_hp()
	if (multiplayer.get_unique_id() == player):
		$CharacterBody2D/Camera2D.make_current()
	else:
		$CharacterBody2D/Camera2D.enabled = false
	
	health_bar.max_value = stats["hp"]
	health_bar.value = currentHP
	health_bar.hide()
	health_timer.timeout.connect(health_bar.hide)
	$CharacterBody2D/Camera2D/BossTimer.visible = (player == multiplayer.get_unique_id())

func update_player_hp() -> void:
	if currentHP == 0:
		change_state(States.DEAD)
		health_bar.hide()
		health_timer.stop()
	elif current_state == States.DEAD:
		body.collision_layer = normal_collision_layer
		body.collision_mask = normal_collision_mask
		$"CharacterBody2D/RespawnText".hide()
		sprite.show()
		change_state(States.IDLE)
		
func show_health_bar() -> void:
	health_bar.max_value = stats["hp"]
	health_bar.value = currentHP
	health_bar.show()
	health_timer.start()
		
@rpc("authority", "call_local", "reliable")
func return_to_spawn(spawn_position: Vector2) -> void:
	body.velocity = Vector2.ZERO
	body.global_position = spawn_position

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	summon_slime()
	
	if not multiplayer.is_server() and not WindowControls.single_player:
		if name.to_int() == multiplayer.get_unique_id():
			if Input.is_action_just_pressed("Attack"):
				request_attack.rpc_id(1)
			if Input.is_action_just_pressed("Catch"):
				request_catch.rpc_id(1)
		return
	
	if current_state == States.DEAD:
		return
	
	var direction: Vector2 = $InputSynchronizer.direction
	var moving: bool = direction != Vector2.ZERO
	var attacking = false
	var catching = false
	
	if str(name).to_int() == multiplayer.get_unique_id():
		attacking = Input.is_action_just_pressed("Attack")
		catching = Input.is_action_just_pressed("Catch")
	
	if (vFacing == -1):
		sprite.play("up")
	if (vFacing == 1):
		sprite.play("down")
	if (facing == -1):
		sprite.play("left")
	if (facing == 1):
		sprite.play("right")
	match (current_state):
		States.IDLE:
			$CharacterBody2D.velocity.x = 0
			$CharacterBody2D.velocity.y = 0
			sprite.frame = 0
			sprite.speed_scale = 0
			if (catching):
				change_state(States.CATCH)
			elif (attacking):
				change_state(States.ATTACK)
			elif (moving):
				change_state(States.WALK)
		States.WALK:
			move(direction)
			if (catching):
				change_state(States.CATCH)
			elif (attacking):
				change_state(States.ATTACK)
			elif (!moving):
				change_state(States.IDLE)

func _enter_tree() -> void:
	$InputSynchronizer.set_multiplayer_authority(name.to_int())
	$MultiplayerSynchronizer.set_multiplayer_authority(1)

func _physics_process(delta: float) -> void:
	if current_state == States.DEAD:
		return
	if (!multiplayer.is_server() && !WindowControls.single_player):
		return
	$CharacterBody2D.move_and_slide()
	
	if slash_check_pending:
		slash_check_pending = false
		slash_hitbox.force_shapecast_update()
		
		for i in range(slash_hitbox.get_collision_count()):
			var slime := slash_hitbox.get_collider(i) as Area2D
			if slime != null and slime.is_in_group("slimes"):
				slime.call("take_damage", int(stats["attack"]), $CharacterBody2D)
		
func move(direction: Vector2):
	if direction.y != 0:
		vFacing = int(sign(direction.y))
		attack_direction = Vector2(0, vFacing)
	else:
		vFacing = 0
		
	if direction.x != 0:
		facing = int(sign(direction.x))
		attack_direction = Vector2(facing, 0)
	else:
		facing = 0
		
	sprite.speed_scale = 1

	$CharacterBody2D.velocity = direction.normalized() * stats.speed
	
func attack() -> void:
	if slash_in_progress:
		return
	
	slash_in_progress = true
	$CharacterBody2D.velocity = Vector2.ZERO
	
	show_slash(attack_direction)
	receive_slash.rpc(attack_direction)
	
	await get_tree().create_timer(slashDuration).timeout
	slash_in_progress = false
	
	if current_state == States.ATTACK:
		change_state(States.IDLE)

@rpc("authority", "call_remote", "reliable")
func receive_slash(direction: Vector2) -> void:
	show_slash(direction)
	
func show_slash(direction: Vector2) -> void:
	$CharacterBody2D/AttackSFX.play()
	slash_fx.position = direction * slashDistance
	slash_fx.rotation = direction.angle()
	slash_fx.show()
	
	if multiplayer.is_server():
		slash_check_pending = true
	
	await get_tree().create_timer(slashDuration).timeout
	slash_fx.hide()

@rpc("any_peer", "call_remote", "reliable")
func request_attack() -> void:
	if currentHP > 0 and current_state in [States.IDLE, States.WALK]:
		change_state(States.ATTACK)
	
func take_damage(amount: int) -> void:
	if (not multiplayer.is_server() or currentHP <= 0):
		return
	
	currentHP = maxi(currentHP - amount, 0)
	print("Player ", name, " took ", amount, " damage. HP: ", currentHP)
	
	play_sfx.rpc("hurt")
	if currentHP > 0:
		return
	
	var time_left := respawn_delay
	
	while time_left > 0.0:
		print("Player ", name, " will respawn in ", ceili(time_left), "s")
		$"CharacterBody2D/RespawnText".text = "Respawning in " + str(ceili(time_left)) + "s"
		var wait_time := minf(1.0, time_left)
		await get_tree().create_timer(wait_time).timeout
		time_left -= wait_time
	
	return_to_spawn.rpc(player_spawnpoint)
	currentHP = int(stats["hp"])
	print("Player ", name, " has respawned")

func catch():
	if currentHP <= 0:
		return
	play_sfx.rpc("catch")
	var catch_pivot = $CharacterBody2D/Node2D
	var catch_ray = $CharacterBody2D/Node2D/CatchCast
	catch_pivot.rotation = attack_direction.angle() + PI / 2.0
	catch_ray.rotation = 0.0
	catch_ray.target_position = Vector2(0, -48)
	catch_ray.force_raycast_update()
	
	$CharacterBody2D/AnimationPlayer.play("catch")
	var id = name.to_int()
	party = PartyManager.get_party(id)
	if ($CharacterBody2D/Node2D/CatchCast.is_colliding()):
		var hit = $CharacterBody2D/Node2D/CatchCast.get_collider()
		if (party.size() < PartyManager.MAX_PARTY_SIZE):
			var partyOriginSize = party.size()
			
			#Chance calc here; aggro on fail
			var targetHPercent: float = clampf(float(hit.currentHP) / float(hit.stats.hp), 0.0, 1.0)
			var catch_chance := lerpf(hit.catch_rate, 85.0, 1.0 - targetHPercent)
			#3% chance @ full hp to capture
			var success = (
				hit.owner_type == "wild" &&
				hit.variant != "boss" && 
				hit.currentHP > 0 &&
				randf() < catch_chance / 100.0
			)
			if (success):
				capture_creature(id, hit.get_capture_data())
			else:
				print("Capture Failed\n", hit.variant, " slime was aggro'd")
				hit.start_chasing($CharacterBody2D)
			if (partyOriginSize < party.size()): hit.queue_free()

@rpc("authority", "call_local", "reliable")
func play_sfx(snd: String):
	match(snd):
		"catch":
			$CharacterBody2D/CatchSFX.play()
		"hurt":
			$CharacterBody2D/HurtSFX.play()
		"success":
			$CharacterBody2D/SuccessSFX.play()

func capture_creature(id: int, creature: Dictionary):
	if PartyManager.add_creature(id, creature):
		play_sfx.rpc("success")
		print("Capture Success\n", "Caught a ", creature.variant, " slime")
		party = PartyManager.get_party(id)

@rpc("any_peer", "call_remote", "reliable")
func request_catch() -> void:
	if currentHP > 0 and current_state in [States.IDLE, States.WALK]:
		change_state(States.CATCH)

func change_state(state: States):
	previous_state = current_state
	current_state = state
	on_change_state()

func on_change_state() -> void:
	match(current_state):
		States.ATTACK:
			body.velocity = Vector2.ZERO
			attack()
		States.CATCH:
			body.velocity = Vector2.ZERO
			catch()
		States.DEAD:
			body.velocity = Vector2.ZERO
			body.collision_layer = 0
			body.collision_mask = 0
			slash_check_pending = false
			slash_fx.hide()
			$"CharacterBody2D/RespawnText".show()
			sprite.hide()

func _on_animation_player_animation_finished(anim_name: StringName) -> void:
	if (anim_name == "catch"):
		change_state(States.IDLE)
		
func summon_slime() -> void:
	if name.to_int() != multiplayer.get_unique_id():
		return
	
	for i in range(PartyManager.MAX_PARTY_SIZE):
		if Input.is_action_just_pressed("SummonSlot" + str(i + 1)):
			print("Summoning slime...", i + 1)
			
			if multiplayer.is_server():
				request_summon(i)
			else:
				request_summon.rpc_id(1, i)
				
@rpc("any_peer", "call_remote", "reliable")
func request_summon(slot: int) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	
	if sender_id == 0:
		sender_id = multiplayer.get_unique_id()
	
	if sender_id != name.to_int():
		return
	
	if currentHP <= 0:
		return
		
	var spawner := get_node("../../SlimeSpawner")
	spawner.summon_slime(sender_id, slot)
		
