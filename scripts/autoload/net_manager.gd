extends Node
## NetMan — شبكة محلية (LAN / Hotspot): ENet خادم مرجعي + اكتشاف تلقائي UDP + IP يدوي.

signal host_found(ip: String, info: Dictionary)
signal player_joined(id: int, name: String)
signal player_left(id: int)
signal lobby_updated(players: Array)
signal connection_failed(reason: String)
signal match_started(config: Dictionary)
signal ping_updated(ping_ms: int, loss_pct: float)

const GAME_PORT := 34071
const DISCOVERY_PORT := 34072
const DISCOVERY_MAGIC := "STORMSIEGE_LAN_V1"
const MAX_PLAYERS := 8

var is_host := false
var in_lobby := false
var local_name := "لاعب"
var players: Array = []          # [{id, name, team}]
var _udp_server := PacketPeerUDP.new()
var _udp_client := PacketPeerUDP.new()
var _discovering := false
var _broadcast_timer := 0.0
var _sent_packets := 0
var _recv_packets := 0
var _ping_timer := 0.0

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): connection_failed.emit("تعذر الوصول للمضيف"))
	multiplayer.server_disconnected.connect(_on_server_gone)

# ---------- المضيف ----------
func host_game(port := GAME_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	is_host = true
	in_lobby = true
	players = [{"id": 1, "name": local_name, "team": "alpha"}]
	lobby_updated.emit(players)
	_start_broadcast()
	return OK

func _start_broadcast() -> void:
	_udp_client = PacketPeerUDP.new()
	_udp_client.set_broadcast_enabled(true)
	_udp_client.set_dest_address("255.255.255.255", DISCOVERY_PORT)

func _process(delta: float) -> void:
	if is_host and in_lobby:
		_broadcast_timer -= delta
		if _broadcast_timer <= 0.0:
			_broadcast_timer = 1.0
			var info := {"name": local_name, "players": players.size(), "max": MAX_PLAYERS}
			_udp_client.put_packet((DISCOVERY_MAGIC + "|" + JSON.stringify(info)).to_utf8_buffer())
	if _discovering:
		while _udp_server.get_available_packet_count() > 0:
			var pkt := _udp_server.get_packet().get_string_from_utf8()
			if pkt.begins_with(DISCOVERY_MAGIC):
				var info = JSON.parse_string(pkt.get_slice("|", 1))
				var ip := _udp_server.get_packet_ip()
				host_found.emit(ip, info if typeof(info) == TYPE_DICTIONARY else {})
	# قياس ping
	if in_lobby and multiplayer.multiplayer_peer:
		_ping_timer -= delta
		if _ping_timer <= 0.0:
			_ping_timer = 1.0
			_update_ping()

func _update_ping() -> void:
	if is_host:
		ping_updated.emit(0, 0.0)
		return
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer and peer.get_peers().size() > 0:
		var p: ENetPacketPeer = peer.get_peers()[0]
		var rtt: float = p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
		ping_updated.emit(int(rtt), _loss_pct())

func _loss_pct() -> float:
	if _sent_packets <= 0:
		return 0.0
	return clampf(100.0 * (1.0 - float(_recv_packets) / float(_sent_packets)), 0.0, 100.0)

# ---------- الانضمام ----------
func start_discovery() -> void:
	_udp_server = PacketPeerUDP.new()
	_udp_server.bind(DISCOVERY_PORT)
	_discovering = true

func stop_discovery() -> void:
	_discovering = false
	_udp_server.close()

func join_game(ip: String, port := GAME_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	is_host = false
	stop_discovery()
	return OK

func leave() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	is_host = false
	in_lobby = false
	players.clear()
	stop_discovery()

func _on_connected() -> void:
	in_lobby = true
	_rpc_register.rpc_id(1, local_name)

func _on_server_gone() -> void:
	leave()
	connection_failed.emit("انقطع الاتصال بالمضيف")

@rpc("any_peer", "reliable")
func _rpc_register(pname: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	var team := "alpha" if players.size() % 2 == 0 else "bravo"
	players.append({"id": id, "name": pname, "team": team})
	player_joined.emit(id, pname)
	_rpc_lobby_sync.rpc(players)
	lobby_updated.emit(players)

@rpc("authority", "reliable")
func _rpc_lobby_sync(list: Array) -> void:
	players = list
	lobby_updated.emit(players)

func _on_peer_connected(id: int) -> void:
	pass

func _on_peer_disconnected(id: int) -> void:
	for i in players.size():
		if players[i].id == id:
			players.remove_at(i)
			break
	player_left.emit(id)
	if is_host:
		_rpc_lobby_sync.rpc(players)
	lobby_updated.emit(players)

func host_start_match(config: Dictionary) -> void:
	if not is_host:
		return
	_rpc_start_match.rpc(config)
	match_started.emit(config)

@rpc("authority", "reliable")
func _rpc_start_match(config: Dictionary) -> void:
	match_started.emit(config)

func my_id() -> int:
	if multiplayer.multiplayer_peer == null:
		return 1
	return multiplayer.get_unique_id()

func is_server() -> bool:
	return not multiplayer.multiplayer_peer or multiplayer.is_server()
