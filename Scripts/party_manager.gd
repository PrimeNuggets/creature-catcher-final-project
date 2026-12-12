extends Node
signal party_updated(peer_id: int)

const MAX_PARTY_SIZE: int = 4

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
	party.append(data)
	WindowControls.spawn_boss = true
	party_updated.emit(peer_id)
	
	if not WindowControls.single_player and peer_id != multiplayer.get_unique_id():
		sync_party.rpc_id(peer_id, party)
		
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
