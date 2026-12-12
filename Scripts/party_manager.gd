extends Node
signal party_updated(peer_id: int)

const MAX_PARTY_SIZE: int = 4

const regSlime_Cooldown: float = 2.0
const shinySlime_Cooldown: float = 3.0

var parties: Dictionary = {}
var next_creature_id: int = 1

# Called when the node enters the scene tree for the first time.
func add_creature(peer_id: int, creature: Dictionary) -> bool:
	if (!multiplayer.is_server() && !WindowControls.single_player):
		return false
	if (!parties.has(peer_id)):
		parties[peer_id] = []
	var party: Array = parties[peer_id]
	if (party.size() >= MAX_PARTY_SIZE):
		return false
	var data := creature.duplicate(true)
	if (int(data.get("unique_id", 0)) <= 0):
		data.unique_id = next_creature_id
		next_creature_id += 1
	WindowControls.spawn_boss = true
	
	party.append(data)
	notify_party_updated(peer_id)
	return true

func get_party(peer_id: int) -> Array:
	return parties.get(peer_id, []).duplicate(true)

func find_creature(peer_id: int, creature_id: int) -> Dictionary:
	for creature in parties.get(peer_id, []):
		if (creature.unique_id == creature_id):
			return creature
	return {}

@rpc("authority", "call_remote", "reliable")
func sync_party(updated_party: Array) -> void:
	var peer_id := multiplayer.get_unique_id()
	parties[peer_id] = updated_party.duplicate(true)
	party_updated.emit(peer_id)

func recover_creature(peer_id: int, creature_id: int) -> void:
	if not multiplayer.is_server():
		return

	var creature := find_creature(peer_id, creature_id)

	if creature.is_empty():
		return

	if creature.get("recovering", false):
		return

	creature.recovering = true
	creature.summoned = false
	creature.hp = 0

	var cooldown := regSlime_Cooldown

	if creature.shiny:
		cooldown = shinySlime_Cooldown

	var time_left := int(cooldown)

	while time_left > 0:
		creature["cooldown_remaining"] = time_left
		notify_party_updated(peer_id)

		await get_tree().create_timer(1.0).timeout
		time_left -= 1

	creature["cooldown_remaining"] = 0
	creature.hp = creature.base_stats.hp
	creature.recovering = false

	notify_party_updated(peer_id)

func notify_party_updated(peer_id: int) -> void:
	party_updated.emit(peer_id)
	
	if not WindowControls.single_player:
		if peer_id != multiplayer.get_unique_id() and peer_id in multiplayer.get_peers():
			sync_party.rpc_id(peer_id, parties[peer_id])
