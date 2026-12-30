extends Node
## Two-player LAN on a trusted local network. Discovery is optional. A guest
## sends only commands and receives the host's view for player 1, at 20 Hz.
const Match = preload("res://game/simulation/match.gd")
const Rules = preload("res://game/simulation/skirmish_rules.gd")
const Snapshot = preload("res://game/multiplayer/lan_snapshot.gd")
const C = Match.C
const PROTOCOL := "world-on-edge-lan-3"
const PORT := 37871
const DISCOVERY := 37872
const Commands = preload("res://game/simulation/commands.gd")
const ORDER_LIMIT := 16384
const FRAME_LIMIT := 1048576
const TIMEOUT := 12000
signal started(options: Dictionary)
signal received
signal resolved(command: Dictionary, accepted: bool)
signal disconnected(reason: String)
signal changed
var hosting := false
var sim: Match
var settings := {}
var status := ""
var address := ""
var lobbies := {}
var joined := false
var _tcp := TCPServer.new()
var _peer: StreamPeerTCP
var _stream: PacketPeerStream
var _udp := PacketPeerUDP.new()
var _pending := {}
var _serial := 0
var _heartbeat := 0
var _timeout := 0
var _shot_events := []
var _notices := []
var _replies := []
var _rate_epoch := 0
var _requests := 0
var _final := false
var _guest_nation := 0


func _ready() -> void:
	set_process(false)


static func local_address(ip: String) -> bool:
	if not ip.is_valid_ip_address() or ip.contains(":"):
		return false
	var parts := ip.split(".")
	if parts.size() != 4:
		return false
	var a := int(parts[0])
	var b := int(parts[1])
	return (
		a in [10, 127]
		or (a == 172 and b in range(16, 32))
		or (a == 192 and b == 168)
		or (a == 169 and b == 254)
		or (a == 100 and b in range(64, 128))
	)


static func interfaces() -> PackedStringArray:
	var result := PackedStringArray()
	var virtual := PackedStringArray()
	for item in IP.get_local_interfaces():
		var code := str(item.name).to_lower()
		if code.begins_with("br-") or "docker" in code or "veth" in code:
			continue
		for ip in item.addresses:
			if not local_address(ip) or ip.begins_with("127.") or ip in result or ip in virtual:
				continue
			# Offer a regular home LAN before a tunnel or link-local address.
			if ip.begins_with("100.") or ip.begins_with("169.254."):
				virtual.append(ip)
			else:
				result.append(ip)
	result.append_array(virtual)
	result.append("127.0.0.1")
	return result


func _status(value: String) -> void:
	status = value
	changed.emit()


func scan() -> void:
	if _peer or hosting:
		return
	lobbies.clear()
	_udp.close()
	if _udp.bind(0, "0.0.0.0") != OK:
		_status("Search unavailable. Enter the host address directly.")
		return
	_udp.set_broadcast_enabled(true)
	for ip in ["255.255.255.255", "127.0.0.1"]:
		if _udp.set_dest_address(ip, DISCOVERY) == OK:
			_udp.put_packet(PROTOCOL.to_utf8_buffer())
	set_process(true)
	_status("Choose a nearby game or enter the host address.")


func _discover() -> void:
	if not _udp.is_bound():
		return
	for i in mini(12, _udp.get_available_packet_count()):
		var packet := _udp.get_packet()
		var ip := _udp.get_packet_ip()
		if packet.size() > 96 or not local_address(ip):
			continue
		var query := packet.get_string_from_ascii()
		if hosting:
			if query != PROTOCOL or _peer:
				continue
			if address.begins_with("127.") != ip.begins_with("127."):
				continue
			if _udp.set_dest_address(ip, _udp.get_packet_port()) == OK:
				_udp.put_packet(("%s|%s|%s" % [PROTOCOL, address, settings.map]).to_ascii_buffer())
		else:
			var parts := query.split("|")
			if (
				parts.size() == 3
				and parts[0] == PROTOCOL
				and parts[1] == ip
				and parts[2].is_valid_int()
				and int(parts[2]) in range(C.MAPS.size())
			):
				lobbies[parts[1]] = C.MAPS[int(parts[2])].name
				changed.emit()


func host(options: Dictionary, ip: String) -> bool:
	close()
	if ip not in interfaces() or _tcp.listen(PORT, ip) != OK:
		_status("Could not host on this address. Check port %d." % PORT)
		return false
	hosting = true
	address = ip
	settings = Rules.defaults()
	for key in Rules.KEYS:
		settings[key] = options.get(key, settings[key])
	settings.merge(
		{
			"map": options.map,
			"player": options.player,
			"enemy": options.enemy,
			"swap": options.swap,
			"level": -1
		}
	)
	settings.seats = Match.Roster.rows_for(settings.merged({"seats": options.get("seats", [])}, true))
	settings.seats[0].nation = settings.player
	settings.day_cycle = options.get("day_cycle", false)
	# Direct join remains available when broadcasts are blocked.
	var discovery := _udp.bind(DISCOVERY, "0.0.0.0")
	set_process(true)
	_status("Waiting for a player at " + ip + ("" if discovery == OK else "   /   Direct join only"))
	return true


func join(ip: String, nation: int) -> bool:
	if not local_address(ip) or nation not in range(C.NATIONS.size()):
		_status("Enter a local IPv4 address.")
		return false
	close()
	address = ip
	_guest_nation = nation
	_peer = StreamPeerTCP.new()
	if _peer.connect_to_host(ip, PORT) != OK:
		_drop("Unable to connect.")
		return false
	_timeout = Time.get_ticks_msec() + 5000
	set_process(true)
	_status("Connecting to " + ip)
	return true


func _connected() -> void:
	_peer.set_no_delay(true)
	_stream = PacketPeerStream.new()
	_stream.input_buffer_max_size = ORDER_LIMIT if hosting else FRAME_LIMIT
	_stream.output_buffer_max_size = FRAME_LIMIT if hosting else ORDER_LIMIT
	_stream.stream_peer = _peer
	_timeout = Time.get_ticks_msec() + 5000
	if not hosting:
		_send(["join", PROTOCOL, _guest_nation])


func _send(message: Array) -> bool:
	if not _stream:
		return false
	var payload := var_to_bytes(message)
	if hosting:
		if payload.size() > FRAME_LIMIT:
			_drop("Match snapshot exceeds the LAN limit.")
			return false
		var frame := PackedByteArray()
		frame.resize(4)
		frame.encode_u32(0, payload.size())
		frame.append_array(payload.compress(FileAccess.COMPRESSION_ZSTD))
		payload = frame
	elif payload.size() > ORDER_LIMIT:
		return false
	if _stream.put_packet(payload) == OK:
		return true
	_drop("Could not send to the opponent.")
	return false


func _process(_delta: float) -> void:
	_discover()
	if hosting and _tcp.is_connection_available():
		var incoming := _tcp.take_connection()
		if incoming:
			if _peer or not local_address(incoming.get_connected_host()):
				incoming.disconnect_from_host()
			else:
				_peer = incoming
				_connected()
	if not _peer:
		return
	_peer.poll()
	var now := Time.get_ticks_msec()
	if now > _timeout:
		_drop("Connection timed out.")
		return
	if _peer.get_status() == StreamPeerTCP.STATUS_CONNECTING:
		return
	if _peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_drop("Opponent disconnected.")
		return
	if not _stream:
		_connected()
	if not _stream:
		return
	for i in mini(80, _stream.get_available_packet_count()):
		if not _stream:
			return
		var data := _stream.get_packet()
		if data.is_empty() or data.size() > (ORDER_LIMIT if hosting else FRAME_LIMIT):
			_drop("Invalid LAN packet.")
			return
		if not hosting:
			var length := data.decode_u32(0) if data.size() > 4 else 0
			if length < 4 or length > FRAME_LIMIT:
				_drop("Invalid snapshot size.")
				return
			data = data.slice(4).decompress(length, FileAccess.COMPRESSION_ZSTD)
		if data.size() < 4:
			_drop("Invalid LAN packet.")
			return
		# Never use the object-enabled variant decoder on network input.
		var packet = bytes_to_var(data)
		if not packet is Array or not packet or not packet[0] is String:
			_drop("Invalid LAN message.")
			return
		if joined:
			_timeout = now + TIMEOUT
		if packet[0] != "ping":
			if hosting:
				_host_packet(packet, now)
			else:
				_guest_packet(packet)
	if joined and now >= _heartbeat:
		_heartbeat = now + 1500
		_send(["ping"])


func _host_packet(packet: Array, now: int) -> void:
	if not joined:
		if (
			packet.size() != 3
			or packet[0] != "join"
			or not packet[1] is String
			or packet[1] != PROTOCOL
			or not packet[2] is int
			or packet[2] not in range(C.NATIONS.size())
		):
			_drop("Incompatible game version.")
			return
		joined = true
		_timeout = now + TIMEOUT
		settings.enemy = packet[2]
		settings.seats[1].nation = settings.enemy
		_send(["offer", PROTOCOL, settings])
		if _peer:
			_status("Player joined from %s. Start when ready." % _peer.get_connected_host())
		return
	if not sim or sim.winner != -1:
		return
	if now - _rate_epoch >= 1000:
		_rate_epoch = now
		_requests = 0
	_requests += 1
	if (
		_requests > 80
		or packet.size() != 3
		or packet[0] != "command"
		or not packet[1] is int
		or not packet[2] is Dictionary
	):
		_drop("Invalid command stream.")
		return
	var command: Dictionary = packet[2]
	var accepted := _allowed(command) and _apply_command(command)
	_replies.append([packet[1], accepted])
	if sim.winner != -1:
		publish()


static func _allowed(command: Dictionary) -> bool:
	if command.is_empty() or command.size() > 16:
		return false
	for key in command:
		if not key is String or key.length() > 32:
			return false
		var item = command[key]
		if item is Array:
			if item.size() > (Commands.GROUP_LIMIT if key == "ids" else 512):
				return false
			for part in item:
				if not (part is int or part is Vector2i):
					return false
		elif item is String:
			if item.length() > 64:
				return false
		elif not (item is int or item is bool or item is Vector2i):
			return false
	return true


func _apply_command(command: Dictionary) -> bool:
	return Commands.apply(sim, 1, command)


func _guest_packet(packet: Array) -> void:
	if not joined:
		if (
			packet.size() != 3
			or packet[0] != "offer"
			or not packet[1] is String
			or packet[1] != PROTOCOL
			or not packet[2] is Dictionary
			or not _valid_settings(packet[2])
		):
			_drop("Incompatible game settings.")
			return
		settings = packet[2]
		joined = true
		_status("Connected. Waiting for the host to start.")
		return
	if (
		packet.size() != 2
		or packet[0] not in ["start", "frame"]
		or not packet[1] is Array
		or packet[1].size() != 15
	):
		_drop("Invalid match data.")
		return
	var first: bool = packet[0] == "start"
	if first != (sim == null):
		_drop("Unexpected match state.")
		return
	if first:
		settings = settings.duplicate()
		settings.enemy = settings.player
		settings.player = _guest_nation
		settings.swap = not settings.swap
		var host_row: Dictionary = settings.seats[0]
		settings.seats[0] = settings.seats[1]
		settings.seats[1] = host_row
		_open()
	Snapshot.restore(sim, packet[1])
	if first:
		started.emit(settings.duplicate())
	received.emit()
	for reply in packet[1][13]:
		if _pending.has(reply[0]):
			var command: Dictionary = _pending[reply[0]]
			_pending.erase(reply[0])
			resolved.emit(command, reply[1])


func _valid_settings(value: Dictionary) -> bool:
	if value.size() != Rules.KEYS.size() + 7 or not value.get("level") is int:
		return false
	for key in ["player", "enemy", "map"]:
		var limit := C.MAPS.size() if key == "map" else C.NATIONS.size()
		if not value.get(key) is int or value[key] not in range(limit):
			return false
	for i in Rules.KEYS.size():
		var key: String = Rules.KEYS[i]
		if not value.get(key) is int or value[key] not in range(Rules.OPTIONS[i].size()):
			return false
	if not value.get("day_cycle") is bool or not Match.Roster.valid(value.get("seats"), value.map):
		return false
	if value.seats[0].nation != value.player or value.seats[1].nation != value.enemy:
		return false
	return value.get("swap") is bool and value.get("level") == -1 and value.enemy == _guest_nation


func _open() -> void:
	if hosting:
		settings.seed = randi()
	sim = Match.new(settings.map, settings.player, settings.enemy, -1, settings.swap, settings)
	_udp.close()
	_tcp.stop()


func begin() -> void:
	if not hosting or not joined or sim:
		return
	_open()
	sim.add_bots(2)
	sim.side_notice.connect(_notice)
	sim.side_hit.connect(_hit)
	if _send(["start", Snapshot.capture(sim, [], [], [])]):
		started.emit(settings.duplicate())


func _notice(_side: int, sound: String, caption: String, point: Vector2) -> void:
	_notices.append([sound, caption, point])


func _hit(source: Match.E, target: Vector2, victim: Match.E) -> void:
	_shot_events.append(Snapshot.shot(source, target, victim))


func submit(command: Dictionary) -> bool:
	if hosting or not joined or not sim or sim.winner != -1 or not _allowed(command):
		return false
	_serial += 1
	if not _send(["command", _serial, command]):
		return false
	_pending[_serial] = command.duplicate(true)
	return true


func publish() -> void:
	if not hosting or not sim or not joined or _final:
		return
	_final = sim.winner != -1
	_send(["frame", Snapshot.capture(sim, _shot_events, _notices, _replies)])
	_shot_events.clear()
	_notices.clear()
	_replies.clear()


func _drop(reason: String) -> void:
	var active := sim
	close()
	if active and active.winner == -1:
		active.winner = 0
		disconnected.emit(reason)
	_status(reason)


func close() -> void:
	set_process(false)
	if _peer:
		_peer.disconnect_from_host()
	_peer = null
	_stream = null
	_tcp.stop()
	_udp.close()
	sim = null
	joined = false
	hosting = false
	_final = false
	settings.clear()
	address = ""
	lobbies.clear()
	_pending.clear()
	_shot_events.clear()
	_notices.clear()
	_replies.clear()
	_requests = 0
	_status("")


func _exit_tree() -> void:
	close()
