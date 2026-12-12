extends CanvasLayer

@onready var inventory_slots: GridContainer = $InventoryPanel/MarginContainer/GridContainer

var slime_icons: Array[TextureRect] = []
var cooldown_labels: Array[Label] = []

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
		
		var cooldown_label := Label.new()
		cooldown_label.horizontal_alignment  = HORIZONTAL_ALIGNMENT_CENTER
		cooldown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cooldown_label.add_theme_font_size_override("font_size", 24)
		cooldown_label.add_theme_color_override("font_color", Color.WHITE)
		cooldown_label.add_theme_color_override("font_outline_color", Color.BLACK)
		cooldown_label.add_theme_constant_override("outline_size", 5)
		cooldown_label.hide()
		
		slot.add_child(cooldown_label)
		cooldown_labels.append(cooldown_label)
		
func update_inventory(peer_id: int) -> void:
	if peer_id != multiplayer.get_unique_id():
		return
		
	var party := PartyManager.get_party(peer_id)
	
	for i in range(slime_icons.size()):
		var icon := slime_icons[i]
		var label := cooldown_labels[i]
		
		icon.texture = null
		icon.modulate = Color.WHITE
		label.hide()
		
		if i >= party.size():
			continue
			
		var creature: Dictionary = party[i]
		var texture_path: String = creature.get("texture_path", "")
		
		if not texture_path.is_empty():
			icon.texture = load(texture_path)
		
		if creature.get("recovering", false):
			icon.modulate = Color(0.3, 0.3, 0.3)
			label.text = str(creature.get("cooldown_remaining", 0))
			label.show()
		elif creature.get("summoned", false):
			icon.modulate = Color(0.5, 1.0, 0.5)
		else:
			icon.modulate = Color.WHITE
