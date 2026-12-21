extends Node

# Default game port
var DEFAULT_PORT : int = 10567

# Max number of players
const MAX_PEERS = 12

# Name for my player
var player_name = "The Warrior"

# Names for remote players in id:name format
var players = {}

# Signals to let lobby GUI know what's going on
signal player_list_changed()
signal connection_failed()
signal connection_succeeded()
signal game_ended()
signal game_error(what)

# Callback from SceneTree
func _player_connected(id):
	# This is not used in this demo, because _connected_ok is called for clients
	# on success and will do the job.
	pass

# Callback from SceneTree
func _player_disconnected(id):
	if (multiplayer.is_server()):
		if (has_node("/root/level_3d")): # Game is in progress
			emit_signal("game_error", "Player " + players.get(id, "Guest") + " disconnected")
			end_game()
		else: # Game is not in progress
			# If we are the server, send to the new dude all the already registered players
			unregister_player(id)
			for p_id in players:
				# Erase in the server
				rpc_id(p_id, "unregister_player", id)

# Callback from SceneTree, only for clients (not server)
func _connected_ok():
	# Registration of a client beings here, tell everyone that we are here
	rpc_id(1, "register_player", multiplayer.get_unique_id(), player_name)
	emit_signal("connection_succeeded")

# Callback from SceneTree, only for clients (not server)
func _server_disconnected():
	emit_signal("game_error", "Server disconnected")
	end_game()

# Callback from SceneTree, only for clients (not server)
func _connected_fail():
	multiplayer.set_multiplayer_peer(null) # Remove peer
	emit_signal("connection_failed")

# Lobby management functions

@rpc("any_peer", "reliable") func register_player(id, new_player_name):
	var sender := multiplayer.get_remote_sender_id()
	if multiplayer.is_server():
		if id != sender or players.has(id):
			return
		# If we are the server, let everyone know about the new player
		rpc_id(id, "register_player", 1, player_name) # Send myself to new dude
		for p_id in players: # Then, for each remote player
			rpc_id(id, "register_player", p_id, players[p_id]) # Send player to new dude
			rpc_id(p_id, "register_player", id, new_player_name) # Send new dude to player

	elif sender != 1:
		return

	players[id] = new_player_name
	emit_signal("player_list_changed")

@rpc("authority", "reliable") func unregister_player(id):
	players.erase(id)
	emit_signal("player_list_changed")

@rpc("authority", "reliable") func pre_start_game(spawn_points):
	# Change scene
	var level_3d = load("res://scenes/level_3d.tscn").instantiate()
	get_tree().get_root().add_child(level_3d)

	get_tree().get_root().get_node("lobby").hide()

	var player_scene = load("res://scenes/Player3d.tscn")

	for p_id in spawn_points:
		var spawn_pos = level_3d.get_node("spawn_points/" + str(spawn_points[p_id])).get_position()
		var player = player_scene.instantiate()

		player.set_name(str(p_id)) # Use unique ID as node name
		player.set_position(spawn_pos)
		player.set_multiplayer_authority(p_id) #set unique id as master

		if (p_id == multiplayer.get_unique_id()):
			# If node for this peer id, set name
			player.set_player_name(player_name)
		else:
			# Otherwise set name from peer
			player.set_player_name(players[p_id])

		level_3d.get_node("players").add_child(player)

	# Set up score
	level_3d.get_node("score").add_player(multiplayer.get_unique_id(), player_name)
	for pn in players:
		level_3d.get_node("score").add_player(pn, players[pn])

	if (not multiplayer.is_server()):
		# Tell server we are ready to start
		rpc_id(1, "ready_to_start", multiplayer.get_unique_id())
	elif players.size() == 0:
		post_start_game()

@rpc("authority", "reliable") func post_start_game():
	get_tree().set_pause(false) # Unpause and unleash the game!

var players_ready = []

@rpc("any_peer", "reliable") func ready_to_start(id):
	if not multiplayer.is_server() or id != multiplayer.get_remote_sender_id():
		return

	if (not id in players_ready):
		players_ready.append(id)

	if (players_ready.size() == players.size()):
		for p in players:
			rpc_id(p, "post_start_game")
		post_start_game()

func host_game(port, new_player_name):
	player_name = new_player_name
	DEFAULT_PORT = port
	var host = ENetMultiplayerPeer.new()
	if host.create_server(DEFAULT_PORT, MAX_PEERS) != OK:
		game_error.emit("Could not host a game on this port.")
		return
	multiplayer.set_multiplayer_peer(host)

func join_game(port, ip, new_player_name):
	player_name = new_player_name
	DEFAULT_PORT = port
	var host = ENetMultiplayerPeer.new()
	if host.create_client(ip, DEFAULT_PORT) != OK:
		connection_failed.emit()
		return
	multiplayer.set_multiplayer_peer(host)

func get_player_list():
	return players.values()

func get_player_name():
	return player_name

func begin_game():
	assert(multiplayer.is_server())

	# Create a dictionary with peer id and respective spawn points, could be improved by randomizing
	var spawn_points = {}
	spawn_points[1] = 0 # Server in spawn point 0
	var spawn_point_idx = 1
	for p in players:
		spawn_points[p] = spawn_point_idx
		spawn_point_idx += 1
	# Call to pre-start game with the spawn points
	for p in players:
		rpc_id(p, "pre_start_game", spawn_points)

	pre_start_game(spawn_points)

func end_game():
	if (has_node("/root/level_3d")): # Game is in progress
		# End it
		get_node("/root/level_3d").queue_free()

	emit_signal("game_ended")
	players.clear()
	players_ready.clear()
	multiplayer.set_multiplayer_peer(null) # End networking

func _ready():
	multiplayer.connect("peer_connected", Callable(self, "_player_connected"))
	multiplayer.connect("peer_disconnected", Callable(self, "_player_disconnected"))
	multiplayer.connect("connected_to_server", Callable(self, "_connected_ok"))
	multiplayer.connect("connection_failed", Callable(self, "_connected_fail"))
	multiplayer.connect("server_disconnected", Callable(self, "_server_disconnected"))
