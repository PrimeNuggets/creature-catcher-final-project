extends MultiplayerSpawner

const SLIME_SCRIPT = preload("res://Scripts/slime.gd")

@export var slime_textures: Array[Texture2D] = []
@export var slime_cap: int = 10

@onready var grass_level: TileMapLayer = get_node_or_null("../GrassLevel") as TileMapLayer
@onready var slimes: Node2D = $"../Slimes"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	spawn_function = _create_slime
	slimes.child_exiting_tree.connect(_on_slime_exiting)
	
func _on_slime_exiting(slime: Node) -> void:
	if multiplayer.is_server() and slime.is_in_group("slimes"):
		spawn_initial_slimes.call_deferred()
	
	if (grass_level == null):
		grass_level = $"../Background"


func spawn_initial_slimes() -> void:
	print("Slime spawn called. Host: ", multiplayer.is_server())
	print("Textures: ", slime_textures.size(), " | Painted cells: ", grass_level.get_used_cells().size())
	
	if not multiplayer.is_server() or slime_textures.is_empty():
		return
	
	var cells := grass_level.get_used_cells()
	cells.shuffle()
	
	var play_screen_rect := slimes.get_viewport_rect()
	var to_screen := slimes.get_global_transform_with_canvas()
	
	for cell in cells:
		if slimes.get_child_count() >= slime_cap:
			break
		
		var tile_center := grass_level.map_to_local(cell)
		var spawn_pos := slimes.to_local(grass_level.to_global(tile_center))
		
		var texture_index := randi_range(0, slime_textures.size() - 1)
		var texture_size := slime_textures[texture_index].get_size()
		var slime_spawn_rect := Rect2(spawn_pos - texture_size / 2, texture_size)
		
		if not play_screen_rect.encloses(to_screen * slime_spawn_rect):
			continue
		
		spawn({
			"position": spawn_pos,
			"texture_index": texture_index,
			"shiny": randi_range(1,64) == 1,
		})

#Initial Spawning
func _create_slime(data: Variant) -> Node:
	var slime := Area2D.new()
	slime.set_script(SLIME_SCRIPT)
	slime.position = data["position"]
	
	var slimeSprite := Sprite2D.new()
	slimeSprite.name = "Sprite2D"
	#Determine shiny here
	slime.shiny = bool(data.get("shiny", false))
	if (slime.shiny): print("Shiny Slime Spawned")
	slimeSprite.texture = slime_textures[data["texture_index"]]
	match (data["texture_index"]):
		0:
			slime.variant = "red"
			if (slime.shiny): slimeSprite.texture = load("res://Graphics/Slime2_shiny.png")
			slime.stats.hp = 5
			slime.stats.attack = 4
			slime.stats.speed = 4
			slime.catch_rate = 12
		1:
			slime.variant = "blue"
			if (slime.shiny): slimeSprite.texture = load("res://Graphics/Slime3_shiny.png")
	if (slime.shiny):
		slime.stats.attack *= 2
		slime.stats.speed += 5
	slime.add_child(slimeSprite)
	
	slime.collision_layer = 0
	slime.set_collision_layer_value(2, true)
	slime.collision_mask = 0
	slime.add_to_group("slimes")
	
	var circle := CircleShape2D.new()
	var slime_size := slimeSprite.get_rect().size
	circle.radius = minf(slime_size.x, slime_size.y) * 0.4
	
	if (data.has("base_stats")):
		slime.stats = data.base_stats.duplicate(true)
	slime.currentHP = int(data.get("hp", slime.stats.hp))
	slime.unique_id = int(data.get("unique_id", 0))
	slime.owner_type = str(data.get("owner_type", "wild"))
	slime.owner_peer_id = int(data.get("owner_peer_id", 0))
	
	var hurtbox := CollisionShape2D.new()
	hurtbox.shape = circle
	slime.add_child(hurtbox)
	
	var sync := MultiplayerSynchronizer.new()
	sync.name = "MovementSynchro"
	
	var config := SceneReplicationConfig.new()
	
	var position_path := NodePath(".:position")
	config.add_property(position_path)
	config.property_set_spawn(position_path, true)
	config.property_set_replication_mode(
		position_path,
		SceneReplicationConfig.REPLICATION_MODE_ALWAYS
	)
	
	var state_path := NodePath(".:current_state")
	config.add_property(state_path)
	config.property_set_spawn(state_path, true)
	config.property_set_replication_mode(
		state_path,
		SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE
	)
	
	var variant_path := NodePath(".:variant")
	config.add_property(variant_path)
	config.property_set_spawn(variant_path, true)
	config.property_set_replication_mode(
		variant_path,
		SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE
	)
	
	var hp_path := NodePath(".:currentHP")
	config.add_property(hp_path)
	config.property_set_spawn(hp_path, true)
	config.property_set_replication_mode(
		hp_path,
		SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE
	)
	
	var shiny_path := NodePath(".:shiny")
	config.add_property(shiny_path)
	config.property_set_spawn(shiny_path, true)
	config.property_set_replication_mode(
		shiny_path,
		SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE
	)
	
	sync.replication_config = config
	slime.add_child(sync)
	
	return slime

#func summon_slime()
