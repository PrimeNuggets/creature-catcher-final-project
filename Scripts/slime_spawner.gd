extends MultiplayerSpawner

const SLIME_SCRIPT = preload("res://Scripts/slime.gd")

@export var slime_textures: Array[Texture2D] = []
@export var slime_cap: int = 10

@onready var grass_level: TileMapLayer = $"../GrassLevel"
@onready var slimes: Node2D = $"../Slimes"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	spawn_function = _create_slime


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
			"texture_index": texture_index
		})

func _create_slime(data: Variant) -> Node:
	var slime := Area2D.new()
	slime.set_script(SLIME_SCRIPT)
	slime.position = data["position"]
	
	var slimeSprite := Sprite2D.new()
	slimeSprite.name = "Sprite2D"
	slimeSprite.texture = slime_textures[data["texture_index"]]
	slime.add_child(slimeSprite)
	
	slime.collision_layer = 0
	slime.set_collision_layer_value(2, true)
	slime.collision_mask = 0
	slime.add_to_group("slimes")
	
	var circle := CircleShape2D.new()
	var slime_size := slimeSprite.get_rect().size
	circle.radius = minf(slime_size.x, slime_size.y) * 0.4
	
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
	
	var hp_path := NodePath(".:currentHP")
	config.add_property(hp_path)
	config.property_set_spawn(hp_path, true)
	config.property_set_replication_mode(
		hp_path,
		SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE
	)
	
	sync.replication_config = config
	slime.add_child(sync)
	
	return slime
