extends Node
# Oflayn ko'p o'yinchi: Hotspot yoki bitta WiFi tarmoq (internet shart emas).
# Host (xona egasi) o'yinni to'liq hisoblaydi, qolganlar ulanib birga ishlaydi.
# Xonalarni topish: UDP broadcast. Topilmasa - IP ni qo'lda yozish mumkin.

signal peers_changed
signal peer_left(id: int)
signal join_failed(msg: String)
signal joined
signal host_lost

const GAME_PORT := 24565
const DISCOVERY_PORT := 24566
const MAGIC := "SMKT1"
const MAX_PLAYERS := 10

var active := false          # ko'p o'yinchi rejimi yoqilgan
var is_host := false
var in_game := false
var new_game := false        # "Yangi o'yin" bosilgan (saqlanganni o'chiradi)
var player_name := "O'yinchi"
var room_name := ""
var players := {}            # peer_id -> {"name": String, "outfit": int}
var rooms := {}              # ip -> {"name", "host", "count", "t"}
var game = null              # main.gd (o'yin sahnasi) havolasi
var volume := 1.0
var notice := ""

var _send: PacketPeerUDP
var _listen: PacketPeerUDP
var _bt := 0.0
var _browsing := false
var _connecting := false

func _ready() -> void:
	_load_settings()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_conn_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)

# ------------------------------------------------ Sozlamalar
func _load_settings() -> void:
	if not FileAccess.file_exists("user://settings.json"):
		return
	var f := FileAccess.open("user://settings.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_DICTIONARY:
		player_name = str(d.get("name", player_name))
		volume = clampf(float(d.get("vol", 1.0)), 0.0, 1.0)
	apply_volume()

func save_settings() -> void:
	var f := FileAccess.open("user://settings.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"name": player_name, "vol": volume}))
	FB.request_profile_sync()

func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))

# ------------------------------------------------ Yordamchi
func local_ips() -> Array:
	var out: Array = []
	for a in IP.get_local_addresses():
		var s: String = a
		if s.contains(":") or s.begins_with("127.") or s.begins_with("169.254."):
			continue
		if s.split(".").size() != 4:
			continue
		out.append(s)
	# hotspot / WiFi manzillari oldinda tursin
	out.sort_custom(func(x, y): return _ip_rank(x) < _ip_rank(y))
	return out

func _ip_rank(s: String) -> int:
	if s.begins_with("192.168."):
		return 0
	if s.begins_with("172."):
		return 1
	if s.begins_with("10."):
		return 2
	return 3

func my_id() -> int:
	return multiplayer.get_unique_id() if active else 1

func my_outfit() -> int:
	if players.has(my_id()):
		return int(players[my_id()]["outfit"])
	return 0

func my_index() -> int:
	var ids: Array = players.keys()
	ids.sort()
	return maxi(0, ids.find(my_id()))

func _free_outfit() -> int:
	var used: Array = []
	for k in players.keys():
		used.append(int(players[k]["outfit"]))
	for i in range(Data.OUTFITS.size()):
		if not used.has(i):
			return i
	return players.size()

func _unique_name(n: String) -> String:
	var base := n.strip_edges()
	if base == "":
		base = "O'yinchi"
	var cand := base
	var k := 2
	var taken := true
	while taken:
		taken = false
		for id in players.keys():
			if players[id]["name"] == cand:
				taken = true
		if taken:
			cand = "%s %d" % [base, k]
			k += 1
	return cand

# ------------------------------------------------ Xona ochish (host)
func host_room(rname: String) -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(GAME_PORT, MAX_PLAYERS - 1)
	if err != OK:
		return false
	multiplayer.multiplayer_peer = peer
	active = true
	is_host = true
	in_game = false
	room_name = rname.strip_edges() if rname.strip_edges() != "" else (player_name + " xonasi")
	players = {1: {"name": player_name, "outfit": 0}}
	_send = PacketPeerUDP.new()
	_send.set_broadcast_enabled(true)
	_bt = 0.0
	peers_changed.emit()
	return true

# ------------------------------------------------ Xonaga qo'shilish (client)
func join_room(ip: String) -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip.strip_edges(), GAME_PORT)
	if err != OK:
		return false
	multiplayer.multiplayer_peer = peer
	active = true
	is_host = false
	in_game = false
	_connecting = true
	players = {}
	return true

func leave() -> void:
	stop_browse()
	var mp := multiplayer.multiplayer_peer
	if mp != null and not (mp is OfflineMultiplayerPeer):
		mp.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	active = false
	is_host = false
	in_game = false
	_connecting = false
	players = {}
	game = null
	if _send != null:
		_send.close()
		_send = null

# ------------------------------------------------ Xonalarni qidirish
func start_browse() -> void:
	rooms.clear()
	if _listen != null:
		return
	_listen = PacketPeerUDP.new()
	var err := _listen.bind(DISCOVERY_PORT)
	if err != OK:
		_listen = null
		return
	_browsing = true

func stop_browse() -> void:
	_browsing = false
	if _listen != null:
		_listen.close()
		_listen = null

func _process(delta: float) -> void:
	if active and is_host and not in_game and _send != null:
		_bt -= delta
		if _bt <= 0.0:
			_bt = 1.0
			_broadcast_room()
	if _listen != null:
		while _listen.get_available_packet_count() > 0:
			var txt := _listen.get_packet().get_string_from_utf8()
			var ip := _listen.get_packet_ip()
			var parts := txt.split("|")
			if parts.size() >= 4 and parts[0] == MAGIC and ip != "":
				rooms[ip] = {"name": parts[1], "host": parts[2], "count": int(parts[3]), "t": Time.get_ticks_msec()}
		var now := Time.get_ticks_msec()
		for k in rooms.keys():
			if now - int(rooms[k]["t"]) > 4000:
				rooms.erase(k)

func _broadcast_room() -> void:
	var msg := ("%s|%s|%s|%d" % [MAGIC, room_name.replace("|", " "), player_name.replace("|", " "), players.size()]).to_utf8_buffer()
	var targets: Array = ["255.255.255.255"]
	for ip in local_ips():
		var p: PackedStringArray = (ip as String).split(".")
		var b := "%s.%s.%s.255" % [p[0], p[1], p[2]]
		if not targets.has(b):
			targets.append(b)
	for t in targets:
		_send.set_dest_address(t, DISCOVERY_PORT)
		_send.put_packet(msg)

# ------------------------------------------------ Ulanish hodisalari
func _on_peer_connected(_id: int) -> void:
	pass

func _on_peer_disconnected(id: int) -> void:
	if is_host:
		players.erase(id)
		peer_left.emit(id)
		_send_players()
		peers_changed.emit()

func _on_connected() -> void:
	_connecting = false
	rpc_id(1, "_srv_hello", player_name)

func _on_conn_failed() -> void:
	_connecting = false
	leave()
	join_failed.emit("Ulanib bo'lmadi. IP manzil va tarmoqni tekshiring.")

func _on_server_gone() -> void:
	var was_in_game := in_game
	leave()
	if was_in_game:
		host_lost.emit()
	else:
		join_failed.emit("Xona egasi chiqib ketdi.")

# ------------------------------------------------ Lobbi RPC
@rpc("any_peer", "reliable")
func _srv_hello(pname: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if in_game or players.size() >= MAX_PLAYERS:
		rpc_id(id, "_cl_reject", "Xona to'la yoki o'yin allaqachon boshlangan.")
		return
	players[id] = {"name": _unique_name(pname), "outfit": _free_outfit()}
	_send_players()
	peers_changed.emit()

func _send_players() -> void:
	if is_host and active:
		rpc("_cl_players", players)

@rpc("authority", "reliable")
func _cl_players(p: Dictionary) -> void:
	players = p
	if not in_game:
		joined.emit()
	peers_changed.emit()

@rpc("authority", "reliable")
func _cl_reject(msg: String) -> void:
	leave()
	join_failed.emit(msg)

func start_game() -> void:
	if not (active and is_host):
		return
	in_game = true
	rpc("_cl_start")

@rpc("authority", "call_local", "reliable")
func _cl_start() -> void:
	in_game = true
	stop_browse()
	get_tree().change_scene_to_file("res://scenes/main.tscn")

# ------------------------------------------------ O'yin RPC (main.gd ga uzatiladi)
@rpc("authority", "unreliable_ordered")
func _cl_snapshot(s: Dictionary) -> void:
	if game != null:
		game.net_apply_snapshot(s)

@rpc("any_peer", "unreliable_ordered")
func _srv_pstate(a: Array) -> void:
	if game != null and multiplayer.is_server():
		game.net_player_state(multiplayer.get_remote_sender_id(), a)

@rpc("any_peer", "reliable")
func _srv_pick(box_id: int) -> void:
	if game != null and multiplayer.is_server():
		game.net_pick(multiplayer.get_remote_sender_id(), box_id)

@rpc("any_peer", "reliable")
func _srv_place(idx: int) -> void:
	if game != null and multiplayer.is_server():
		game.net_place(multiplayer.get_remote_sender_id(), idx)

@rpc("any_peer", "reliable")
func _srv_drop() -> void:
	if game != null and multiplayer.is_server():
		game.net_drop(multiplayer.get_remote_sender_id())

@rpc("any_peer", "reliable")
func _srv_order(p: int, n: int) -> void:
	if game != null and multiplayer.is_server():
		game.net_order(multiplayer.get_remote_sender_id(), p, n)

@rpc("authority", "reliable")
func _cl_xp(n: int) -> void:
	Prog.add_xp(n)

@rpc("any_peer", "reliable")
func _srv_upgrade(i: int) -> void:
	if game != null and multiplayer.is_server():
		game.net_upgrade(multiplayer.get_remote_sender_id(), i)

@rpc("authority", "reliable")
func _cl_toast(msg: String, col: Color, secs: float) -> void:
	if game != null and game.ui != null:
		game.ui.toast(msg, col, secs)
