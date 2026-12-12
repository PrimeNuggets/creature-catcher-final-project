extends CanvasLayer

@onready var inventory_slots: GridContainer = $InventoryPanel/MarginContainer/GridContainer

var slime_icons: Array[TextureRect] = []

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if not WindowControls.single_player:
		if get_parent().name.to_int() != multiplayer.get_unique_id():
			hide()
			return
			
	create_slots()
	PartyManager.party_updated.connect(update_inventory)
	update_inventory(multiplayer.get_unique_id())


# Called every frame. 'delta' is the elapsed time since the previous frame.
func create_slots() -> void:
	for i in range(PartyManager.MAX_PARTY_SIZE):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(60, 60)
		inventory_slots.add_child(slot)
		
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		slot.add_child(icon)
		
		slime_icons.append(icon)
		
func update_inventory(peer_id: int) -> void:
	if peer_id != multiplayer.get_unique_id():
		return
		
	var party := PartyManager.get_party(peer_id)
	
	for i in range(slime_icons.size()):
		slime_icons[i].texture = null
		
		if i < party.size():
			var texture_path: String = party[i].get("texture_path", "")
			
			if not texture_path.is_empty():
				slime_icons[i].texture = load(texture_path)
