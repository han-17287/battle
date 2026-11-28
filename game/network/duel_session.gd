extends Node

const Player = preload("res://player/player.gd")
const Combat = preload("res://combat/fighter_combat.gd")
const HostedClient = preload("res://network/hosted_client.gd")
const HostedProtocol = preload("res://network/hosted_protocol.gd")
const State = Combat.State
const Command = Combat.Command
const PORT_BASE := 20000
const PORT_SPAN := 40000
const NETWORK_STRIDE := 2
const INPUT_TIMEOUT_TICKS := 30

signal visual(kind: StringName, point: Vector3, direction: Vector3, power: int, fighter: int, tier: int)
signal returning_to_home
@onready var first: Player = $"../Player"
@onready var second: Player = $"../Dummy"

@export var preview_mode := false
@export var dedicated_authority := false
var hosted_endpoint: String
var hosted_client: HostedClient

var local: Player
var _presentation_loadout: Array = []
var guest := false
var host := false
var connected := false
var practice_enemy := false
var status := "Practice"
var room := ""
var score := Vector2i.ZERO
var round_status := ""
var _next_round := 0
var latest_host_tick := 0
var server_ack := 0
var sent_input := 0
var _clock := 0
var _remote_id := 0
var _guest_weapon: StringName = &"sword"
var _practice_rival: StringName = &"sword"
var _last_client_tick := 0
var _practice_clock := 0
var _spawn_a: Vector3
var _spawn_b: Vector3
var _home_at := 0
var _web_window: JavaScriptObject
var _web_resume: JavaScriptObject

func _ready() -> void:
	process_physics_priority = 100
	_spawn_a = first.position
	_spawn_b = second.position
	local = first
	first.combat.opponent = second
	second.combat.opponent = first
	first.combat.effect.connect(_relay_effect.bind(0))
	second.combat.effect.connect(_relay_effect.bind(1))
	_reset()
	if preview_mode:
		first.simulated = false
		second.simulated = false
		first.set_physics_process(false)
		second.set_physics_process(false)
		first.set_process(false)
		second.set_process(false)
		set_physics_process(false)
		return
	if dedicated_authority:
		first.simulated = false
		second.simulated = false
		set_physics_process(false)
		return
	if OS.has_feature("web"):
		status = "Web sparring"
		practice_enemy = true
		_web_window = JavaScriptBridge.get_interface("window")
		_web_resume = JavaScriptBridge.create_callback(_resume_from_web_home)
		_web_window.addEventListener("stonecourt:resume", _web_resume)
	var args := _arguments()
	hosted_endpoint = args.get("hosted", ProjectSettings.get_setting("stonecourt/hosted_server", ""))
	if uses_hosted():
		hosted_client = HostedClient.new()
		add_child(hosted_client)
		hosted_client.accepted.connect(_hosted_accepted)
		hosted_client.waiting_for_friend.connect(func(): status = "Room %s · waiting for friend" % room)
		hosted_client.match_ready.connect(func():
			connected = true
			status = "Room %s · online" % room)
		hosted_client.match_lost.connect(_hosted_disconnected)
		hosted_client.snapshot.connect(_hosted_snapshot)
		hosted_client.effect.connect(_hosted_effect)
	if not get_tree().has_meta("presentation_lab_launched"):
		var lab := ""
		if args.has("vfx-lab"):
			lab = "res://effects/lab/vfx_lab.tscn"
		elif args.has("character-lab"):
			lab = "res://characters/lab/character_lab.tscn"
		if not lab.is_empty():
			get_tree().set_meta("presentation_lab_launched", true)
			get_tree().call_deferred("change_scene_to_file", lab)
			return
	first.combat.equip(StringName(args.get("weapon", "sword")))
	second.combat.equip(StringName(args.get("rival-weapon", "sword")))
	_practice_rival = second.combat.weapon.id
	if OS.has_feature("web"):
		for fighter: Player in [first, second]:
			fighter.combat.tier = fighter.combat.rules.max_weapon_tier()
	elif args.has("tier"):
		_set_loadout(int(args["tier"]), StringName(args.get("enchant", "none")))
	if args.has("trace"):
		first.combat.trace = true
		second.combat.trace = true
	if args.has("host"):
		start_host(args["host"], String(args.get("bind", "127.0.0.1")))
	elif args.has("join"):
		start_guest(args["join"], String(args.get("ip", "127.0.0.1")))

func _exit_tree() -> void:
	if _web_window != null:
		_web_window.removeEventListener("stonecourt:resume", _web_resume)

func _resume_from_web_home(args: Array) -> void:
	if not args.is_empty():
		select_weapon(StringName(str(args[0].detail)))
	get_tree().paused = false
	local.activate_camera()

func _schedule_web_home() -> void:
	if _web_window != null and _home_at == 0:
		_home_at = _clock + maxi(1, ceili(first.combat.rules.match_result_seconds * Engine.physics_ticks_per_second))

func return_to_web_home() -> void:
	if _web_window == null:
		return
	var finished := hosted_match_finished()
	_home_at = 0
	leave_hosted()
	if guest:
		_leave_guest()
	else:
		_reset_match()
	room = ""
	status = "Web sparring"
	practice_enemy = true
	_practice_clock = 0
	local.ui_open = false
	local._release_mouse()
	returning_to_home.emit()
	get_tree().paused = true
	_web_window.stonecourtReturnHome(String(local.combat.weapon.id), finished)

func _arguments() -> Dictionary:
	var args: Dictionary = {}
	for arg in OS.get_cmdline_user_args():
		var entry := arg.trim_prefix("--").split("=", true, 1)
		args[entry[0]] = entry[1] if entry.size() > 1 else ""
	return args

func _set_loadout(tier: int, enchant: StringName) -> void:
	for fighter: Player in [first, second]:
		fighter.combat.tier = clampi(tier, 0, fighter.combat.rules.max_weapon_tier())
		fighter.combat.enchant = enchant if enchant in [&"light", &"dark"] else &"none"

func select_weapon(id: StringName, rival := false) -> void:
	if host or guest:
		return
	var fighter := second if rival else first
	if fighter.combat.equip(id):
		if rival:
			_practice_rival = id
		_reset()

func _cycle_weapon(rival: bool) -> void:
	var fighter := second if rival else first
	var ids := Combat.WEAPONS.keys()
	select_weapon(ids[(ids.find(fighter.combat.weapon.id) + 1) % ids.size()], rival)

func _valid_code(code: String) -> bool:
	if code.length() != 6:
		return false
	for i in range(code.length()):
		if code.unicode_at(i) < 48 or code.unicode_at(i) > 57:
			return false
	return true

func _port(code: String) -> int:
	return PORT_BASE + int(code) % PORT_SPAN

func uses_hosted() -> bool:
	return OS.has_feature("web") or not hosted_endpoint.is_empty()

func _open_hosted(action: String, code: String, endpoint: String) -> void:
	if hosted_client == null or hosted_client.active():
		return
	_guest_weapon = first.combat.weapon.id
	if endpoint.is_empty():
		status = "Set the multiplayer server URL"
		return
	var error := hosted_client.open(endpoint, action, code, _guest_weapon)
	status = "Connecting to match server…" if error == OK else "Invalid server URL or connection failed"

func leave_hosted() -> void:
	if hosted_client != null:
		hosted_client.close()

func start_host(code: String, address := "127.0.0.1") -> void:
	if uses_hosted():
		_open_hosted("create", code, hosted_endpoint if address == "127.0.0.1" else address)
		return
	if host or guest:
		return
	if not _valid_code(code):
		status = "Enter a six-digit room code"
		return
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(address)
	var error := peer.create_server(_port(code), 1, 3)
	if error != OK:
		status = "Host failed (%s)" % error
		return
	room = code
	host = true
	practice_enemy = false
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_disconnected.connect(_peer_left)
	status = "Host · %s · waiting" % room
	print(status)

func start_guest(code: String, address: String) -> void:
	if uses_hosted():
		if _valid_code(code):
			_open_hosted("join", code, address)
		else:
			status = "Enter a six-digit room code"
		return
	if host or guest:
		return
	if not _valid_code(code):
		status = "Enter a six-digit room code"
		return
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, _port(code), 3)
	if error != OK:
		status = "Join failed (%s)" % error
		return
	room = code
	_guest_weapon = first.combat.weapon.id
	guest = true
	first.local_control = false
	second.local_control = true
	first.ui_open = false
	second.ui_open = false
	latest_host_tick = 0
	sent_input = 0
	first.simulated = false
	second.simulated = false
	local = second
	second.yaw.rotation.y = PI
	second.activate_camera()
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(_join)
	multiplayer.connection_failed.connect(_leave_guest)
	multiplayer.server_disconnected.connect(_leave_guest)
	status = "Connecting · %s" % room

func _hosted_accepted(seat: int, code: String) -> void:
	room = code
	guest = true
	first.simulated = false
	second.simulated = false
	first.local_control = seat == 0
	second.local_control = seat == 1
	first.ui_open = false
	second.ui_open = false
	local = first if seat == 0 else second
	local.yaw.rotation.y = 0.0 if seat == 0 else PI
	local.activate_camera()
	latest_host_tick = 0
	sent_input = 0
	server_ack = 0
	score = Vector2i.ZERO
	round_status = ""

func _hosted_disconnected(note: String) -> void:
	if note == HostedProtocol.MATCH_FINISHED and _web_window != null:
		if not hosted_match_finished():
			round_status = note
		_schedule_web_home()
	if _home_at != 0:
		return
	_leave_guest()
	room = ""
	status = note

func _hosted_snapshot(packet: Array) -> void:
	_receive_world(packet[1], packet[2], packet[3], packet[4], packet[5], packet[6])
	if hosted_match_finished():
		_schedule_web_home()

func _hosted_effect(packet: Array) -> void:
	_receive_effect(packet[1], packet[2], packet[3], packet[4], packet[5], packet[6], packet[7])

func _join() -> void:
	_request_room.rpc_id(1, room, _guest_weapon)

@rpc("any_peer", "call_remote", "reliable", 0)
func _request_room(code: String, weapon_id: StringName) -> void:
	if not host:
		return
	var sender := multiplayer.get_remote_sender_id()
	if code != room or _remote_id != 0 or not Combat.WEAPONS.has(weapon_id):
		_room_response.rpc_id(sender, false)
		return
	second.combat.equip(weapon_id)
	_remote_id = sender
	connected = true
	server_ack = 0
	_last_client_tick = _clock
	_reset_match()
	_room_response.rpc_id(sender, true)
	status = "Host · %s · connected" % room
	print(status)

@rpc("authority", "call_remote", "reliable", 0)
func _room_response(allowed: bool) -> void:
	if not guest:
		return
	if not allowed:
		_leave_guest()
		return
	connected = true
	status = "Client · %s · connected" % room
	print(status)

func _peer_left(id: int) -> void:
	if id != _remote_id:
		return
	_remote_id = 0
	connected = false
	status = "Host · %s · opponent left" % room
	server_ack = 0
	second.combat.equip(_practice_rival)
	_reset_match()

func _leave_guest() -> void:
	if not guest:
		return
	guest = false
	connected = false
	multiplayer.multiplayer_peer = null
	first.local_control = true
	first.ui_open = false
	second.local_control = false
	second.ui_open = false
	first.simulated = true
	second.simulated = true
	local = first
	first.combat.equip(_guest_weapon)
	second.combat.equip(_practice_rival)
	first.activate_camera()
	_reset_match()
	status = "Disconnected · practice"

func _physics_process(_delta: float) -> void:
	_clock += 1
	if _home_at != 0:
		if _clock >= _home_at:
			return_to_web_home()
		return
	if Input.is_action_just_pressed(&"trace_combat"):
		local.combat.trace = not local.combat.trace
		if not guest:
			second.combat.trace = local.combat.trace
	if guest:
		var edges := local.drain_edges()
		if connected:
			var hosted := hosted_client != null and hosted_client.active()
			var stride := HostedProtocol.INPUT_STRIDE if hosted else NETWORK_STRIDE
			if not edges.is_empty() or _clock % stride == 0:
				var levels := local.input_levels()
				sent_input += 1
				if hosted:
					hosted_client.send_input(sent_input, levels, edges)
				else:
					_receive_input.rpc_id(1, sent_input, levels[0], levels[1], levels[2], edges)
		return
	if Input.is_action_just_pressed(&"reset_practice") and not local.ui_open:
		_reset_match()
	if not host:
		_update_practice()
	elif connected and _clock - _last_client_tick == INPUT_TIMEOUT_TICKS:
		second.receive_levels(Vector2.ZERO, PI, false, [[Command.CANCEL, Vector2.ZERO, PI, false]])
	first.combat.resolve_hits()
	second.combat.resolve_hits()
	if (host and connected) or (OS.has_feature("web") and practice_enemy):
		_update_round()
	latest_host_tick = _clock
	if connected and _clock % NETWORK_STRIDE == 0:
		_receive_world.rpc_id(_remote_id, _clock, server_ack, first.snapshot(), second.snapshot(), score, round_status)

func _update_practice() -> void:
	if not local.ui_open:
		if Input.is_action_just_pressed(&"select_weapon"):
			_cycle_weapon(false)
		if Input.is_action_just_pressed(&"select_dummy_weapon"):
			_cycle_weapon(true)
	if Input.is_action_just_pressed(&"practice_enemy"):
		practice_enemy = not practice_enemy
		_practice_clock = 0
		if not practice_enemy:
			second.receive_levels(Vector2.ZERO, PI, false, [[Command.CANCEL, Vector2.ZERO, PI, false]])
	if not OS.has_feature("web") and Input.is_action_just_pressed(&"practice_tier"):
		_set_loadout((first.combat.tier + 1) % first.combat.rules.tier_damage_gain.size(), first.combat.enchant)
	if Input.is_action_just_pressed(&"practice_enchant"):
		_set_loadout(first.combat.tier, &"dark" if first.combat.enchant == &"light" else &"light")
	if not practice_enemy or second.combat.state == State.DEAD:
		return
	_practice_clock += 1
	var distance := second.global_position.distance_to(first.global_position)
	var approach := Vector2.UP if distance > 1.50 else Vector2.ZERO
	var edges: Array = []
	if _practice_clock % 105 == 65 and distance < 2.7:
		edges.append([Command.ATTACK_DOWN, Vector2.ZERO, PI, true])
	elif _practice_clock % 105 == 68:
		edges.append([Command.ATTACK_UP, Vector2.ZERO, PI, true])
	second.receive_levels(approach, PI, true, edges)

func _update_round() -> void:
	if _next_round > _clock:
		return
	if _next_round != 0:
		_next_round = 0
		round_status = ""
		_reset()
	if not round_status.is_empty():
		return
	var blue_down := first.combat.state == State.DEAD
	var red_down := second.combat.state == State.DEAD
	if not blue_down and not red_down:
		return
	first.combat.finish_round()
	second.combat.finish_round()
	first.simulated = false
	second.simulated = false
	if blue_down and red_down:
		round_status = "Draw"
	elif blue_down:
		score.y += 1
		round_status = "Red takes the round"
	else:
		score.x += 1
		round_status = "Blue takes the round"
	_present_round_result(round_status)
	if hosted_match_finished():
		round_status = "Blue wins the match" if score.x > score.y else "Red wins the match"
		_schedule_web_home()
	else:
		_next_round = _clock + ceili(first.combat.rules.round_pause * Engine.physics_ticks_per_second)

func _present_round_result(label: String) -> void:
	if label.begins_with("Blue"):
		first.show_victory()
	elif label.begins_with("Red"):
		second.show_victory()

func _reset_match() -> void:
	score = Vector2i.ZERO
	round_status = ""
	_next_round = 0
	_reset()

func _reset() -> void:
	first.simulated = not guest
	second.simulated = not guest
	first.reset_at(_spawn_a, Vector3.FORWARD)
	second.reset_at(_spawn_b, Vector3.BACK)
	if not preview_mode:
		first.begin_round_presentation()
		second.begin_round_presentation()

@rpc("any_peer", "call_remote", "reliable", 0)
func _receive_input(sequence: int, move: Vector2, angle: float, locked: bool, edges: Array) -> void:
	if not host or not connected or multiplayer.get_remote_sender_id() != _remote_id:
		return
	if sequence <= server_ack or not _validated_input(second, move, angle, locked, edges):
		return
	_last_client_tick = _clock
	server_ack = sequence

func _validated_input(fighter: Player, move: Vector2, angle: float, locked: bool, edges: Array) -> bool:
	if not move.is_finite() or not is_finite(angle) or edges.size() > Player.EDGE_LIMIT:
		return false
	var validated: Array = []
	for edge in edges:
		if not edge is Array or edge.size() != 4:
			return false
		if not edge[0] is int or not edge[1] is Vector2 or not edge[2] is float or not edge[3] is bool:
			return false
		if edge[0] < 0 or edge[0] >= Command.size() or not edge[1].is_finite() or not is_finite(edge[2]):
			return false
		validated.append([edge[0], edge[1].limit_length(), wrapf(edge[2], -PI, PI), edge[3]])
	fighter.receive_levels(move.limit_length(), wrapf(angle, -PI, PI), locked, validated)
	return true

func hosted_input(seat: int, move: Vector2, angle: float, locked: bool, edges: Array) -> bool:
	return _validated_input(first if seat == 0 else second, move, angle, locked, edges)

func hosted_equip(seat: int, id: StringName) -> void:
	var fighter := first if seat == 0 else second
	fighter.combat.equip(id)
	fighter.combat.tier = fighter.combat.rules.max_weapon_tier()

func hosted_match_finished() -> bool:
	return maxi(score.x, score.y) >= first.combat.rules.wins_required

func hosted_reset() -> void:
	_reset_match()
	hosted_clear_input(0)
	hosted_clear_input(1)

func hosted_clear_input(seat: int) -> void:
	var fighter := first if seat == 0 else second
	var angle := 0.0 if seat == 0 else PI
	fighter.receive_levels(Vector2.ZERO, angle, false, [[Command.CANCEL, Vector2.ZERO, angle, false]])

func hosted_step() -> void:
	_clock += 1
	first.combat.resolve_hits()
	second.combat.resolve_hits()
	_update_round()

# Snapshots carry authoritative position, facing, state, damage results, attack phase,
# gear, consumed input sequence, armor state and cooldowns. The client does not decrement cooldown.
@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _receive_world(tick: int, ack: int, a: Array, b: Array, round_score: Vector2i, round_label: String) -> void:
	if not guest or not connected or tick <= latest_host_tick:
		return
	latest_host_tick = tick
	server_ack = ack
	score = round_score
	if round_label != round_status:
		if round_label.is_empty():
			first.begin_round_presentation()
			second.begin_round_presentation()
		else:
			_present_round_result(round_label)
	round_status = round_label
	first.observe(a)
	second.observe(b)

func _relay_effect(kind: StringName, point: Vector3, direction: Vector3, power: int, fighter: int) -> void:
	var fight := first.combat if fighter == 0 else second.combat
	var gear := [fight.weapon.id, fight.enchant]
	if host and connected and (kind != &"parry_denied" or fighter == 1):
		_receive_effect.rpc_id(_remote_id, kind, point, direction, power, fighter, fight.tier, gear)
	_emit_visual(kind, point, direction, power, fighter, fight.tier, gear)

@rpc("authority", "call_remote", "reliable", 2)
func _receive_effect(kind: StringName, point: Vector3, direction: Vector3, power: int, fighter: int, tier: int, gear: Array) -> void:
	if guest and connected:
		_emit_visual(kind, point, direction, power, fighter, tier, gear)

func _emit_visual(kind: StringName, point: Vector3, direction: Vector3, power: int, fighter: int, tier: int, gear: Array) -> void:
	_presentation_loadout = [fighter, gear]
	visual.emit(kind, point, direction, power, fighter, tier)
	_presentation_loadout.clear()

func effect_loadout(fighter: int) -> Array:
	if not _presentation_loadout.is_empty() and _presentation_loadout[0] == fighter:
		return _presentation_loadout[1]
	var fight := first.combat if fighter == 0 else second.combat
	return [fight.weapon.id, fight.enchant]

func ping_ms() -> int:
	if not connected:
		return 0
	if hosted_client != null and hosted_client.active():
		return hosted_client.latency_ms
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var transport := peer.get_peer(1 if guest else _remote_id)
	return int(transport.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if transport != null else 0
