extends Node

const Protocol = preload("res://network/hosted_protocol.gd")
const CONNECT_TIMEOUT_MS := 8000

signal accepted(seat: int, code: String)
signal waiting_for_friend
signal match_ready
signal match_lost(note: String)
signal snapshot(packet: Array)
signal effect(packet: Array)

var latency_ms := 0
var _socket: WebSocketPeer
var _request: Array
var _deadline := 0
var _ping_at := 0
var _sent_join := false

func active() -> bool:
	return _socket != null

func open(endpoint: String, action: String, code: String, weapon: StringName) -> Error:
	if active() or not Protocol.supports_endpoint(endpoint):
		return ERR_INVALID_PARAMETER
	var socket := WebSocketPeer.new()
	socket.inbound_buffer_size = Protocol.MAX_QUEUED_BYTES
	socket.outbound_buffer_size = Protocol.MAX_QUEUED_BYTES
	socket.max_queued_packets = 64
	var error := socket.connect_to_url(endpoint)
	if error != OK:
		return error
	_socket = socket
	_request = [&"hello", Protocol.VERSION, action, code, weapon]
	_deadline = Time.get_ticks_msec() + CONNECT_TIMEOUT_MS
	_ping_at = 0
	_sent_join = false
	latency_ms = 0
	return OK

func _process(_delta: float) -> void:
	if not active():
		return
	_socket.poll()
	while active() and _socket.get_available_packet_count() > 0:
		_handle(Protocol.read(_socket))
	if not active():
		return
	var now := Time.get_ticks_msec()
	if _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		if not _sent_join:
			Protocol.send(_socket, _request)
			_sent_join = true
		if now >= _ping_at:
			_ping_at = now + 1000
			Protocol.send(_socket, [&"ping", now])
	elif _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		var reason := _socket.get_close_reason()
		close("Connection lost · practice" if reason.is_empty() else reason, false)
	if active() and _deadline > 0 and now > _deadline:
		close("Server timed out · practice")

func _handle(packet: Array) -> void:
	if packet.is_empty():
		return
	match packet[0]:
		&"accepted":
			if packet.size() == 3 and packet[1] in [0, 1] and packet[2] is String:
				_deadline = 0
				accepted.emit(packet[1], packet[2])
				waiting_for_friend.emit()
		&"ready":
			match_ready.emit()
		&"error":
			if packet.size() == 2 and packet[1] is String:
				close(packet[1])
		&"state":
			if packet.size() == 7 and packet[1] is int and packet[2] is int and packet[3] is Array \
					and packet[4] is Array and packet[3].size() >= 5 and packet[4].size() >= 5 \
					and packet[5] is Vector2i and packet[6] is String:
				snapshot.emit(packet)
		&"effect":
			if packet.size() == 8:
				effect.emit(packet)
		&"pong":
			if packet.size() == 2 and packet[1] is int:
				latency_ms = maxi(0, Time.get_ticks_msec() - packet[1])

func send_input(sequence: int, levels: Array, edges: Array) -> void:
	if not active() or _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	if edges.is_empty() and _socket.get_current_outbound_buffered_amount() > Protocol.MAX_QUEUED_BYTES / 2:
		return
	Protocol.send(_socket, [&"input", sequence, levels[0], levels[1], levels[2], edges])

func close(note := "Returned to practice", send_close := true) -> void:
	if not active():
		return
	if send_close:
		_socket.close()
	_socket = null
	match_lost.emit(note)
