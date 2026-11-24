extends Control

#stores the inputted port as a variable
var port: int = 8000

#stores the user's ip as a variable
var ip

#determines whether the player is the host
var host: bool = true

#Instantiates the ENetMultiplayerPeer class
var multi_peer = ENetMultiplayerPeer.new()

#determines if start was pressed
var started: bool = false

#determines if this player connected
var connected: bool = false

#stores how many players connected as an array
var num_players: int

#stores the current player's id
var player_id: int

#occurs on start-up
func _ready() -> void:
	$VBoxContainer/PortInput.text = str(port)
	#connects the add_player function to the peer connected method
	multiplayer.peer_connected.connect(add_player)
	#connects to when the user connects to the target ip
	multiplayer.connected_to_server.connect(_on_server_joined)
	#runs when the user fails to connect to the target ip
	multiplayer.connection_failed.connect(_on_server_failed)

#occurs every tick
func _process(delta: float) -> void:
	if ($VBoxContainer/Back.button_pressed):
		get_tree().change_scene_to_file("res://Scenes/intro.tscn")
	#check how many players are in the server
	num_players = multiplayer.get_peers().size() + 1

#connects to the line edit for port inputs
func _on_port_text_submitted(new_text: String) -> void:
	#disables the activation of the start button
	started = false
	#parses the input as a string
	port = int(new_text)
	$VBoxContainer/Space.text = "\n"
	#confirms that the port is between 0 and 65535
	if (port > 65535 || port < 0):
		print("Error: Port " + str(port) + " out of range.\nAssigning random valid port")
		#shows the user that their initial port failed
		$VBoxContainer/Space.text = "Port " + str(port) + " out of range.\n"
		#sets the port to a valid value
		port = randi_range(0,65535)
		$VBoxContainer/PortInput.text = str(port)
	print(port)

#connects to the button that shows the external ip
func _on_ip_button_pressed() -> void:
	#instantiates the UPNP class
	var upnp = UPNP.new()
	#ensures that the upnp is working as intended
	var res = upnp.discover()
	assert(res == UPNP.UPNP_RESULT_SUCCESS, "UPNP Discover Failed due to %s" % res)
	assert(upnp.get_gateway() && upnp.get_gateway().is_valid_gateway(), "UPNP Invalid Gateway")
	
	#validates the current ip & port
	var portMap = upnp.add_port_mapping(port)
	assert(portMap == UPNP.UPNP_RESULT_SUCCESS, "UPNP Port Map Failed due to %s" % portMap)
	
	#sets the ip variable to the user's external ip
	ip = upnp.query_external_address()
	$VBoxContainer/IP.text = "External IP: " + str(ip)
	#due to being a host related field, the user is determined automatically to being the host
	host = true

#returns the local ip
func _local_ip() -> void:
	#sets the ip to the localhost
	ip = "127.0.0.1"
	$VBoxContainer/IP.text = "Local IP: " + str(ip)

#connects to the line edit for inputting another's ip
func _on_ip_text_submitted(new_text: String) -> void:
	#disables the activation of the start button
	started = false
	#lets the game know that this player will not be the host
	host = false
	#sets the ip variable
	if (new_text.is_empty()):
		_local_ip()
		$VBoxContainer/ServerInput.text = ip
	else:
		ip = new_text

#runs when connected to an ip
func _on_server_joined():
	print("Connected to the target server as player: ", player_id)
	connected = true

#runs when connection to an ip failed
func _on_server_failed():
	print("Connection to the target server failed")
	connected = false

#runs when a player connects
func add_player(peer_id):
	print("Adding new player:\nUnique ID: ", peer_id, "\nPlayer ID: ", player_id)

#connects to the server button
#handles hosting and joining
func _on_server_pressed() -> void:
	#enables the activation of the start button
	started = true
	if (host):
		#creates a server at the input port
		multi_peer.create_server(port)
		multiplayer.multiplayer_peer = multi_peer
		print("Hosting from port: " + str(port))
		player_id = 1
		print("Player ID: ", player_id)
	else:
		#connects the user to the target ip
		print("Connecting to " + ip + ":" + str(port))
		multi_peer.create_client(ip, port)
		multiplayer.multiplayer_peer = multi_peer
		#internally add another player
		num_players += 1
		
		#sets the user's id to current player count
		player_id = num_players
	get_tree().change_scene_to_file("res://Scenes/sandbox.tscn")

#rpc event usable by any player to see who pressed the start button
@rpc("any_peer", "reliable")
func rpc_event(id: int):
	print("Player ", player_id, ": RPC Pressed by Player ", id)

#connects to the start button to run the rpc event
func _on_start_pressed() -> void:
	rpc_event.rpc(player_id)
