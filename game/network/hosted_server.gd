extends SceneTree

const Protocol = preload("res://network/hosted_protocol.gd")
const Combat = preload("res://combat/fighter_combat.gd")
const ARENA = preload("res://arena/arena.tscn")
const MAX_CLIENTS := 24
const MAX_ROOMS := 10
const HELLO_TIMEOUT := 10000
const WAIT_TIMEOUT := 180000
const MATCH_TIMEOUT := 2700000
const CLIENT_TIMEOUT := 20000
const PACKETS_PER_SECOND := 100

class Client:
	var socket := WebSocketPeer.new()
	var room: String
	var seat := -1
	var ack := 0
	var last_input := 0
	var last_seen: int
	var rate_start: int
	var packets := 0
	var idle_cleared := false
	var closing := false

class Room:
	var viewport: SubViewport
	var duel: Node
	var clients: Array[Client] = []
	var finished := false
	var expires: int

class Router extends Node:
	var server := TCPServer.new()
	var clients: Array[Client] = []
	var rooms: Dictionary[String, Room] = {}
	var tick := 0

	func _process(_delta: float) -> void:
		var now := Time.get_ticks_msec()
		while server.is_connection_available():
			var stream := server.take_connection()
			if clients.size() >= MAX_CLIENTS:
				stream.disconnect_from_host()
				continue
			stream.set_no_delay(true)
			var client := Client.new()
			client.last_seen = now
			client.rate_start = now
			client.socket.inbound_buffer_size = Protocol.MAX_QUEUED_BYTES
			client.socket.outbound_buffer_size = Protocol.MAX_QUEUED_BYTES
			client.socket.max_queued_packets = 64
			if client.socket.accept_stream(stream) == OK:
				clients.append(client)
		for client in clients.duplicate():
			client.socket.poll()
			if client.socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
				_remove(client)
				continue
			var deadline := HELLO_TIMEOUT if client.room.is_empty() else CLIENT_TIMEOUT
			if now - client.last_seen >= deadline:
				_remove(client)
				continue
			if client.closing or client.socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
				continue
			if now - client.rate_start >= 1000:
				client.rate_start = now
				client.packets = 0
			while client.socket.get_available_packet_count() > 0 and not client.closing:
				client.packets += 1
				if client.packets > PACKETS_PER_SECOND:
					_reject(client, "Too many messages")
					break
				var packet := Protocol.read(client.socket)
				if not packet.is_empty():
					_handle(client, packet, now)
		for code in rooms.keys():
			var room := rooms[code]
			if now >= room.expires:
				_close_room(code, Protocol.MATCH_FINISHED if room.finished else "Room expired · create another")

	func _physics_process(_delta: float) -> void:
		tick += 1
		for room in rooms.values():
			if room.clients.size() != 2:
				continue
			if room.finished:
				if tick % Protocol.SNAPSHOT_STRIDE == 0:
					_snapshot(room)
				continue
			for client in room.clients:
				if not client.idle_cleared and tick - client.last_input >= 30:
					room.duel.hosted_clear_input(client.seat)
					client.idle_cleared = true
			room.duel.hosted_step()
			if room.duel.hosted_match_finished():
				room.finished = true
				room.expires = Time.get_ticks_msec() + ceili(room.duel.first.combat.rules.match_result_seconds * 1000)
				_snapshot(room)
			elif tick % Protocol.SNAPSHOT_STRIDE == 0:
				_snapshot(room)

	func _handle(client: Client, packet: Array, now: int) -> void:
		if client.room.is_empty():
			_handshake(client, packet, now)
			return
		client.last_seen = now
		var room: Room = rooms.get(client.room)
		if room == null:
			return
		match packet[0]:
			&"input":
				if room.clients.size() != 2 or room.finished or packet.size() != 6 or not packet[1] is int \
						or packet[1] <= client.ack or not packet[2] is Vector2 or not packet[3] is float \
						or not packet[4] is bool or not packet[5] is Array:
					return
				if room.duel.hosted_input(client.seat, packet[2], packet[3], packet[4], packet[5]):
					client.ack = packet[1]
					client.last_input = tick
					client.idle_cleared = false
			&"ping":
				if packet.size() == 2 and packet[1] is int:
					Protocol.send(client.socket, [&"pong", packet[1]])

	func _handshake(client: Client, packet: Array, now: int) -> void:
		if packet.size() != 5 or packet[0] != &"hello" or packet[1] != Protocol.VERSION \
				or not packet[2] is String or not packet[3] is String or not packet[4] is StringName \
				or not Combat.WEAPONS.has(packet[4]):
			_reject(client, "Unsupported client")
			return
		var action: String = packet[2]
		var code: String = packet[3]
		var room: Room
		if action == "create":
			if rooms.size() >= MAX_ROOMS:
				_reject(client, "Server is full · try later")
				return
			if code.is_empty():
				code = "%06d" % randi_range(100000, 999999)
				while rooms.has(code):
					code = "%06d" % randi_range(100000, 999999)
			if not Protocol.valid_code(code) or rooms.has(code):
				_reject(client, "Choose a free six-digit code")
				return
			room = _make_room(code, now)
		elif action == "join":
			room = rooms.get(code)
			if not Protocol.valid_code(code) or room == null or room.clients.size() != 1:
				_reject(client, "Room unavailable · check the code")
				return
		else:
			_reject(client, "Unsupported request")
			return
		client.room = code
		client.last_seen = now
		client.last_input = tick
		client.seat = room.clients.size()
		room.clients.append(client)
		room.duel.hosted_equip(client.seat, packet[4])
		Protocol.send(client.socket, [&"accepted", client.seat, code])
		if room.clients.size() == 2:
			room.expires = now + MATCH_TIMEOUT
			room.duel.hosted_reset()
			for member in room.clients:
				Protocol.send(member.socket, [&"ready"])
			_snapshot(room)

	func _make_room(code: String, now: int) -> Room:
		var room := Room.new()
		room.expires = now + WAIT_TIMEOUT
		var view := SubViewport.new()
		view.size = Vector2i(2, 2)
		view.own_world_3d = true
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		room.viewport = view
		var arena := ARENA.instantiate()
		arena.server_only = true
		arena.get_node("LockHUD").free()
		arena.get_node("Effects").free()
		arena.get_node("Player").local_control = false
		arena.get_node("Dummy").local_control = false
		room.duel = arena.get_node("Session")
		room.duel.dedicated_authority = true
		room.duel.visual.connect(_effect.bind(code))
		view.add_child(arena)
		add_child(view)
		arena.get_node("Player").set_process(false)
		arena.get_node("Dummy").set_process(false)
		rooms[code] = room
		return room

	func _snapshot(room: Room) -> void:
		var duel := room.duel
		var a: Array = duel.first.snapshot()
		var b: Array = duel.second.snapshot()
		for client in room.clients:
			if client.socket.get_ready_state() != WebSocketPeer.STATE_OPEN \
					or client.socket.get_current_outbound_buffered_amount() > Protocol.MAX_QUEUED_BYTES / 2:
				continue
			Protocol.send(client.socket, [&"state", tick, client.ack, a, b, duel.score, duel.round_status])

	func _effect(kind: StringName, point: Vector3, direction: Vector3, power: int, seat: int, tier: int, code: String) -> void:
		var room: Room = rooms.get(code)
		if room == null or room.clients.size() != 2:
			return
		var gear: Array = room.duel.effect_loadout(seat)
		for client in room.clients:
			if client.socket.get_ready_state() == WebSocketPeer.STATE_OPEN \
					and client.socket.get_current_outbound_buffered_amount() <= Protocol.MAX_QUEUED_BYTES / 2:
				Protocol.send(client.socket, [&"effect", kind, point, direction, power, seat, tier, gear])

	func _reject(client: Client, note: String) -> void:
		client.closing = true
		client.last_seen = Time.get_ticks_msec()
		Protocol.send(client.socket, [&"error", note])
		client.socket.close(1000, note)

	func _remove(client: Client) -> void:
		var code := client.room
		clients.erase(client)
		client.socket.close()
		if not code.is_empty():
			var room: Room = rooms.get(code)
			if room != null:
				_close_room(code, Protocol.MATCH_FINISHED if room.finished else "Opponent left · practice")

	func _close_room(code: String, note: String) -> void:
		var room: Room = rooms.get(code)
		if room == null:
			return
		rooms.erase(code)
		for member in room.clients:
			member.room = ""
			if clients.has(member) and member.socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
				_reject(member, note)
		room.viewport.queue_free()

func _initialize() -> void:
	call_deferred("_start")

func _start() -> void:
	var port := Protocol.PORT
	if OS.has_environment("PORT") and OS.get_environment("PORT").is_valid_int():
		port = OS.get_environment("PORT").to_int()
	var router := Router.new()
	var error := router.server.listen(port, "127.0.0.1")
	if error != OK:
		push_error("Could not listen on port %d (%d)" % [port, error])
		quit(1)
		return
	Engine.max_fps = 60
	router.process_physics_priority = 100
	root.add_child(router)
	print("Stonecourt WebSocket authority listening on ", port)
