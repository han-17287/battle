extends RefCounted

const PORT := 10000
const FRAME_LIMIT := 4096
const MAX_QUEUED_BYTES := 32768
const SNAPSHOT_STRIDE := 3
const INPUT_STRIDE := 3
const EDGE_LIMIT := 32
const VERSION := 1
const MATCH_FINISHED := "Match finished"

static func valid_code(code: String) -> bool:
	if code.length() != 6:
		return false
	for index in range(code.length()):
		var digit := code.unicode_at(index)
		if digit < 48 or digit > 57:
			return false
	return true

static func read(socket: WebSocketPeer) -> Array:
	var packet := socket.get_packet()
	if socket.was_string_packet() or packet.size() < 4 or packet.size() > FRAME_LIMIT:
		return []
	var message: Variant = bytes_to_var(packet)
	return message if message is Array else []

static func send(socket: WebSocketPeer, message: Array) -> Error:
	return socket.send(var_to_bytes(message), WebSocketPeer.WRITE_MODE_BINARY)

static func supports_endpoint(endpoint: String) -> bool:
	return endpoint.begins_with("wss://") or endpoint.begins_with("ws://127.0.0.1:") \
		or endpoint.begins_with("ws://localhost:")
