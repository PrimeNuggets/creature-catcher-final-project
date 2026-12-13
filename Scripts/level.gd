extends Node2D

#@onready var donut: PackedScene = load("res://level2/donut.tscn")

var player_ids: Dictionary = {}
var next_player_id: int = 1

var boss_fight_starting: bool = false

var music = {
	"boss": load("res://Audio/BGM/john_evil-evil-boss-theme-431859.mp3"),
	"normal": load("res://Audio/BGM/spencer_yk-little-slimex27s-adventure-151007.mp3"),
}
	
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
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
	$Boss.show()
	$Boss/CollisionShape2D.set_deferred("disabled", false)
	$Boss.set_physics_process(multiplayer.is_server())
	$MusicPlayer2D.stream = music.boss
	$MusicPlayer2D.play()
