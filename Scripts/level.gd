extends Node2D

#@onready var donut: PackedScene = load("res://level2/donut.tscn")

var player_ids: Dictionary = {}
var next_player_id: int = 1

var boss_fight_starting: bool = false
var boss_seconds_left: int = -1
var last_boss_seconds: int = -1

var music = {
	"boss": load("res://Audio/BGM/john_evil-evil-boss-theme-431859.mp3"),
	"normal": load("res://Audio/BGM/spencer_yk-little-slimex27s-adventure-151007.mp3"),
}

@onready var win_text: Label = $VictoryUI/VictoryText

var game_won: bool = false
	
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	win_text.hide()
	if (!multiplayer.is_server()):
		return

	multiplayer.peer_connected.connect(add_player)
	multiplayer.peer_disconnected.connect(del_player)

	# Spawn already connected players
	for id in multiplayer.get_peers():
		add_player(id)

	# Spawn the local player unless this is a dedicated server export.
	if not OS.has_feature("dedicated_server"):
		add_player(1)
		
	$SlimeSpawner.spawn_initial_slimes()
	$Sand_Level/SlimeSpawner.spawn_initial_slimes()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if (!multiplayer.is_server()): return
	if (WindowControls.spawn_boss):
		if (!boss_fight_starting):
			$SpawnBoss.start()
			boss_fight_starting = true
	if (!$SpawnBoss.is_stopped()):
		var seconds := ceili($SpawnBoss.time_left)
		
		if (seconds != last_boss_seconds):
			last_boss_seconds = seconds
			update_boss_countdown.rpc(seconds)

@rpc("authority", "call_local", "reliable")
func update_boss_countdown(seconds: int):
	boss_seconds_left = seconds
	
func register_player(peer_id: int) -> int:
	player_ids[peer_id] = next_player_id
	next_player_id += 1
	return player_ids[peer_id]


func _exit_tree():
	if not multiplayer.is_server():
		return
	multiplayer.peer_connected.disconnect(add_player)
	multiplayer.peer_disconnected.disconnect(del_player)


func add_player(id: int):
	var character = preload("res://Prefabs/player.tscn").instantiate()
	# Set player id.
	character.player = id
	character.player_number = register_player(id)
	# Randomize character position.
	character.position = Vector2(randf() * 100.0, randf() * 100.0)
	character.name = str(id)
	$Players.add_child(character, true)


func del_player(id: int):
	if not $Players.has_node(str(id)):
		return
	$Players.get_node(str(id)).queue_free()


func _on_spawn_boss_timeout() -> void:
	if (!WindowControls.spawn_boss): return
	start_boss_fight.rpc()

@rpc("authority", "call_local", "reliable")
func start_boss_fight() -> void:
	boss_seconds_left = 0
	$Boss.show()
	$Boss/CollisionShape2D.set_deferred("disabled", false)
	$Boss.set_physics_process(multiplayer.is_server())
	$MusicPlayer2D.stream = music.boss
	$MusicPlayer2D.play()
	
func declare_winner(player_id: int) -> void:
	if not multiplayer.is_server() or game_won:
		return
	
	var winner_number: int
	
	if player_id == 1:
		winner_number = 1
	else:
		winner_number = 2
	
	print("Winning peer ID: ", player_id)
	print("Winning player: ", winner_number)
	
	if WindowControls.single_player:
		show_victory(winner_number)
	else:
		show_victory.rpc(winner_number)

@rpc("authority", "call_local", "reliable")
func show_victory(player_id: int) -> void:
	game_won = true
	win_text.text = "Player " + str(player_id) + " wins!"
	win_text.show()
