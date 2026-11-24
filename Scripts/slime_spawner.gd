extends MultiplayerSpawner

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
	
	for cell in cells:
		if slimes.get_child_count() >= slime_cap:
			break
		
		var tile_center := grass_level.map_to_local(cell)
		var world_position := grass_level.to_global(tile_center)
		
		spawn({
			"position": slimes.to_local(world_position),
			"texture_index": randi_range(0, slime_textures.size() - 1)
		})

func _create_slime(data: Variant) -> Node:
	var slime := Area2D.new()
	slime.position = data["position"]
	
	var slimeSprite := Sprite2D.new()
	slimeSprite.texture = slime_textures[data["texture_index"]]
	slime.add_child(slimeSprite)
	
	return slime
