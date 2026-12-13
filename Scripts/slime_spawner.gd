extends MultiplayerSpawner

const SLIME_SCRIPT = preload("res://Scripts/slime.gd")

@export var slime_textures: Array[Texture2D] = []
@export var slime_cap: int = 20

@onready var grass_level: TileMapLayer = get_node_or_null("../Background") as TileMapLayer
@onready var slimes: Node2D = $"../Slimes"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	spawn_function = _create_slime
	slimes.child_exiting_tree.connect(_on_slime_exiting)
	
func _on_slime_exiting(slime: Node) -> void:
	if slime.is_in_group("slimes") and slime.owner_type == "wild":
		spawn_initial_slimes.call_deferred()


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
		if get_wild_slime_count() >= slime_cap:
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

func summon_slime(peer_id: int, slot: int) -> void:
	if not multiplayer.is_server():
		return

	var party = PartyManager.get_party(peer_id)

	if slot < 0 or slot >= party.size():
		return

	var creature: Dictionary = party[slot]
	if creature.get("recovering", false):
		print("Slime ", creature.unique_id, " is still recovering!")
		return

	# Prevent duplicate summons.
	for slime in slimes.get_children():
		if slime.owner_peer_id == peer_id and slime.unique_id == creature.unique_id:
			print("Slime ", creature.unique_id, " is already summoned!")
			return

	var player_node := get_node_or_null("../Players/" + str(peer_id))
	if player_node == null or player_node.currentHP <= 0:
		return

	var player_body := player_node.get_node("CharacterBody2D") as CharacterBody2D

	var spawn_offsets := [
		Vector2(-40, 0),
		Vector2(40, 0),
		Vector2(0, -40),
		Vector2(0, 40)
	]

	var spawn_pos := slimes.to_local(player_body.global_position)
	spawn_pos += spawn_offsets[slot]

	print("Player position: ", player_body.global_position)
	print("Slime position: ", slimes.to_global(spawn_pos))

	var texture_index: int

	match creature.variant:
		"red":
			texture_index = 0
		"blue":
			texture_index = 1
		_:
			return

	var summoned_slime := spawn({
		"position": spawn_pos,
		"texture_index": texture_index,
		"unique_id": creature.unique_id,
		"base_stats": creature.base_stats,
		"hp": creature.base_stats.hp,
		"shiny": creature.shiny,
		"owner_type": "tamed",
		"owner_peer_id": peer_id,
		"follow_offset": spawn_offsets[slot]
	})

	if summoned_slime != null:
		summoned_slime.set("owner_body", player_body)
		
		var stored_slime := PartyManager.find_creature(peer_id, creature.unique_id)
		
		if not stored_slime.is_empty():
			stored_slime.summoned = true
			PartyManager.notify_party_updated(peer_id)

		for companion in get_tree().get_nodes_in_group("companions"):
			print("Owner: ", companion.owner_peer_id,
				" | ID: ", companion.unique_id,
				" | Type: ", companion.owner_type)
	else:
		print("Failed to spawn... skill issue.")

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
			slime.catch_rate = 70
		1:
			slime.variant = "blue"
			if (slime.shiny): slimeSprite.texture = load("res://Graphics/Slime3_shiny.png")
	if (slime.shiny):
		slime.stats.attack *= 1.5 #Nerfed from 2x
		slime.stats.speed += 3 #Nerfed from +5
		slime.catch_rate /= 2
	slime.add_child(slimeSprite)
	
	slime.collision_layer = 0
	slime.collision_mask = 0
	
	if data.get("owner_type", "wild") == "wild":
		slime.set_collision_layer_value(2, true)
		slime.add_to_group("slimes")
	else:
		slime.set_collision_layer_value(3, true)
		slime.add_to_group("companions")
	
	var circle := CircleShape2D.new()
	var slime_size := slimeSprite.get_rect().size
	circle.radius = minf(slime_size.x, slime_size.y) * 0.4
	
	if (data.has("base_stats")):
		slime.stats = data.base_stats.duplicate(true)
	slime.currentHP = int(data.get("hp", slime.stats.hp))
	slime.unique_id = int(data.get("unique_id", 0))
	slime.owner_type = str(data.get("owner_type", "wild"))
	slime.owner_peer_id = int(data.get("owner_peer_id", 0))
	slime.follow_offset = data.get("follow_offset", Vector2.ZERO)
	
	var hurtbox := CollisionShape2D.new()
	hurtbox.shape = circle
	slime.add_child(hurtbox)
	
	var hit_sfx := AudioStreamPlayer2D.new()
	hit_sfx.name = "HurtSFX"
	hit_sfx.stream = preload("res://Audio/SFX/universfield-slime-impact-352473.mp3")
	hit_sfx.volume_db = 5.0
	slime.add_child(hit_sfx)
	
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
	
func get_wild_slime_count() -> int:
	var count: int = 0
		
	for slime in slimes.get_children():
		if slime.owner_type == "wild":
			count += 1
				
	return count
