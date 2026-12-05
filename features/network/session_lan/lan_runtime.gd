class_name LanRuntime
extends Node

signal host_availability_changed(available: bool, port: int, reason: StringName)
signal host_mode_changed(mode: StringName)
signal connection_state_changed(state: StringName, reason: StringName)
signal join_ready(actor_id: StringName, initial_packet: Dictionary)
signal closed(reason: StringName)
signal guest_state_changed(peer_id: int, state: StringName, reason: StringName)
signal state_packet_received(packet: Dictionary)
signal remote_pose(peer_id: int, pose: Transform3D, item_id: StringName)
signal remote_peer_left(peer_id: int)

const DEFAULT_PORT := 24777
const PROTOCOL_VERSION := LanPacketProtocol.PROTOCOL_VERSION
const MAX_PEERS := 8
const MAX_AUTHENTICATED_GUESTS := 1
const HOST_MODE_PRIVATE := &"private"
const HOST_MODE_PUBLIC := &"public"
const HOST_RETRY_INTERVAL := 1.0
const CHANNEL_COUNT := 3
const RELIABLE_CHANNEL := 1
const PRESENCE_CHANNEL := 2
const PRESENCE_HZ := 15.0
const MAX_WIRE_BYTES := 262144
const MAX_WIRE_DEPTH := 24
const MAX_CONTAINER_ITEMS := 4096
const MAX_PRESENCE_PER_SECOND := 24
const MAX_CARRIED_ITEM_ID_LENGTH := 128
const IDENTITY_TOKEN_BYTES := 32
const IDENTITY_PATH := "user://colony_lan_identity.bin"

## A test may override this path to keep its temporary identity away from the
## player's persistent token. Leave empty in the game.
var identity_path_override := ""
var connection_state: StringName = &"disconnected"
var guest_actor_id: StringName = &""
var host_mode: StringName = HOST_MODE_PRIVATE

var _network_peer: ENetMultiplayerPeer
var _bridge: Object
var _is_host := false
var _host_requested := false
var _is_guest_session := false
var _stopping := false
var _initial_join_completed := false
var _join_ready_emitted := false
var _reconnect_attempt := 0
var _reconnect_timer := -1.0
var _join_address := ""
var _join_port := DEFAULT_PORT
var _host_port := DEFAULT_PORT
var _host_retry_timer := -1.0
var _identity_token := PackedByteArray()
var _guest_cache := LanClientState.new()
var _authenticated_peers: Dictionary[int, Dictionary] = {}
var _rate_windows: Dictionary[int, Dictionary] = {}
var _remote_peers: Dictionary[int, bool] = {}
var _presence_timer := 0.0
var _pending_pose := Transform3D.IDENTITY
var _pending_item_id: StringName = &""
var _has_pending_pose := false
var _signal_api: MultiplayerAPI
var _signals_connected := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_connect_multiplayer_signals()


func host(bridge: Object = null, port: int = DEFAULT_PORT) -> Error:
	if _host_requested or _is_host or _is_guest_session:
		return ERR_ALREADY_IN_USE
	if port < 1 or port > 65535:
		return ERR_INVALID_PARAMETER
	if bridge != null and not _bridge_supports_transport(bridge):
		return ERR_INVALID_PARAMETER
	_bridge = bridge
	_host_requested = true
	_stopping = false
	_host_port = port
	_set_host_mode(HOST_MODE_PRIVATE)
	var error := _start_host_listener()
	if error != OK:
		_host_retry_timer = HOST_RETRY_INTERVAL
		host_availability_changed.emit(false, port, &"listener_unavailable")
	return error


func bind_bridge(bridge: Object) -> Error:
	if not _is_host or not _bridge_supports_transport(bridge):
		return ERR_UNCONFIGURED
	_bridge = bridge
	return OK


func join_by_ip(address: String) -> Error:
	var port := int(ProjectSettings.get_setting("chibi/lan/port", DEFAULT_PORT))
	return join(address, port)


func join(address: String, port: int = DEFAULT_PORT) -> Error:
	if _host_requested or _is_host:
		return ERR_ALREADY_IN_USE
	if _is_guest_session and connection_state not in [&"failed", &"disconnected"]:
		return ERR_ALREADY_IN_USE
	var clean_address := address.strip_edges()
	if clean_address.is_empty() or not _is_ip_literal(clean_address) \
			or port < 1 or port > 65535:
		_is_guest_session = true
		_set_connection_state(&"failed", &"invalid_address")
		return ERR_INVALID_PARAMETER
	_join_address = clean_address
	_join_port = port
	_is_guest_session = true
	_stopping = false
	_initial_join_completed = false
	_join_ready_emitted = false
	_reconnect_attempt = 0
	guest_actor_id = &""
	_guest_cache = LanClientState.new()
	return _start_guest_connection(false)


func stop() -> void:
	if _stopping:
		return
	_stopping = true
	_reconnect_timer = -1.0
	_host_retry_timer = -1.0
	var was_host := _host_requested or _is_host
	var was_guest := _is_guest_session
	if was_host:
		var peer_ids: Array = _authenticated_peers.keys()
		for peer_id: int in peer_ids:
			_drop_authenticated_peer(peer_id, &"host_closed", true)
		host_availability_changed.emit(false, _host_port, &"closed")
	if _network_peer != null:
		_network_peer.close()
	_network_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_bridge = null
	_is_host = false
	_host_requested = false
	_is_guest_session = false
	_initial_join_completed = false
	_join_ready_emitted = false
	guest_actor_id = &""
	_identity_token.clear()
	_authenticated_peers.clear()
	_rate_windows.clear()
	_remote_peers.clear()
	_guest_cache = LanClientState.new()
	_set_host_mode(HOST_MODE_PRIVATE)
	_set_connection_state(&"disconnected", &"stopped")
	if was_host or was_guest:
		closed.emit(&"stopped")
	_stopping = false


func is_host() -> bool:
	return _is_host


func set_host_mode(mode: StringName) -> bool:
	if not _host_requested or _is_guest_session or mode not in [HOST_MODE_PRIVATE, HOST_MODE_PUBLIC]:
		return false
	if host_mode == mode:
		return true
	_set_host_mode(mode)
	if mode == HOST_MODE_PRIVATE:
		for peer_id: int in _authenticated_peers.keys():
			_drop_authenticated_peer(peer_id, &"host_private", true)
	return true


func _set_host_mode(mode: StringName) -> void:
	if host_mode == mode:
		return
	host_mode = mode
	host_mode_changed.emit(mode)


func is_guest() -> bool:
	return _is_guest_session


## Returns the full latest state accepted by the guest cache.
func guest_snapshot() -> Dictionary:
	return _guest_cache.snapshot()


## Guest snapshot contains authenticated presence identity and appearance data.
func send_pose(pose: Transform3D, item_id: StringName = &"") -> void:
	if not _is_host and not _is_guest_session:
		return
	var carried_item := _sanitize_carried_item(item_id)
	if not pose.is_finite() or (not item_id.is_empty() and carried_item.is_empty()):
		return
	_pending_pose = _normalized_pose(pose)
	_pending_item_id = carried_item
	_has_pending_pose = true


func _process(delta: float) -> void:
	if _host_requested and not _is_host:
		_host_retry_timer -= delta
		if _host_retry_timer <= 0.0:
			var host_error := _start_host_listener()
			if host_error != OK:
				_host_retry_timer = HOST_RETRY_INTERVAL
	if _host_requested and not _is_host:
		return
	if _is_host:
		_presence_timer += delta
		if _has_pending_pose and _presence_timer >= 1.0 / PRESENCE_HZ:
			_presence_timer = 0.0
			_has_pending_pose = false
			_broadcast_presence(1, _pending_pose, _pending_item_id, 0)
	elif _is_guest_session:
		_presence_timer += delta
		if _has_pending_pose and _presence_timer >= 1.0 / PRESENCE_HZ \
				and connection_state == &"connected":
			_presence_timer = 0.0
			_has_pending_pose = false
			_rpc_send_pose.rpc_id(1, _pending_pose, _pending_item_id)
	if _reconnect_timer >= 0.0:
		_reconnect_timer -= delta
		if _reconnect_timer <= 0.0:
			_reconnect_timer = -1.0
			_start_guest_connection(true)


func _start_host_listener() -> Error:
	if not _host_requested or _is_host:
		return OK
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip("*")
	var error := peer.create_server(_host_port, MAX_PEERS, CHANNEL_COUNT)
	if error != OK:
		peer.close()
		return error
	_network_peer = peer
	_is_host = true
	_host_retry_timer = -1.0
	_connect_multiplayer_signals()
	multiplayer.multiplayer_peer = peer
	_set_connection_state(&"connected", &"listening")
	host_availability_changed.emit(true, _host_port, &"listening")
	return OK


func _connect_multiplayer_signals() -> void:
	var api := multiplayer
	if _signals_connected and _signal_api == api:
		return
	if _signal_api != null and is_instance_valid(_signal_api):
		_disconnect_multiplayer_signals(_signal_api)
	_signal_api = api
	if not api.peer_connected.is_connected(_on_peer_connected):
		api.peer_connected.connect(_on_peer_connected)
	if not api.peer_disconnected.is_connected(_on_peer_disconnected):
		api.peer_disconnected.connect(_on_peer_disconnected)
	if not api.connected_to_server.is_connected(_on_connected_to_server):
		api.connected_to_server.connect(_on_connected_to_server)
	if not api.connection_failed.is_connected(_on_connection_failed):
		api.connection_failed.connect(_on_connection_failed)
	if not api.server_disconnected.is_connected(_on_server_disconnected):
		api.server_disconnected.connect(_on_server_disconnected)
	_signals_connected = true


func _disconnect_multiplayer_signals(api: MultiplayerAPI) -> void:
	if api.peer_connected.is_connected(_on_peer_connected):
		api.peer_connected.disconnect(_on_peer_connected)
	if api.peer_disconnected.is_connected(_on_peer_disconnected):
		api.peer_disconnected.disconnect(_on_peer_disconnected)
	if api.connected_to_server.is_connected(_on_connected_to_server):
		api.connected_to_server.disconnect(_on_connected_to_server)
	if api.connection_failed.is_connected(_on_connection_failed):
		api.connection_failed.disconnect(_on_connection_failed)
	if api.server_disconnected.is_connected(_on_server_disconnected):
		api.server_disconnected.disconnect(_on_server_disconnected)


func _start_guest_connection(reconnecting: bool) -> Error:
	if not _is_guest_session or _join_address.is_empty():
		return ERR_UNCONFIGURED
	_identity_token = _load_or_create_identity_token()
	if _identity_token.size() != IDENTITY_TOKEN_BYTES:
		_set_connection_state(&"failed", &"identity_unavailable")
		return ERR_CANT_CREATE
	if _network_peer != null:
		_network_peer.close()
		_network_peer = null
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(_join_address, _join_port, CHANNEL_COUNT)
	if error != OK:
		if reconnecting or _initial_join_completed:
			_schedule_reconnect(&"host_unavailable")
		else:
			_set_connection_state(&"failed", &"host_unavailable")
		return error
	_network_peer = peer
	_connect_multiplayer_signals()
	multiplayer.multiplayer_peer = peer
	_set_connection_state(&"connecting" if not reconnecting else &"reconnecting",
		&"connecting")
	return OK


func _on_connected_to_server() -> void:
	if not _is_guest_session:
		return
	_reconnect_timer = -1.0
	_set_connection_state(&"authenticating", &"authenticating")
	_rpc_authenticate.rpc_id(1, _identity_token, PROTOCOL_VERSION)


func _on_connection_failed() -> void:
	if not _is_guest_session or _stopping:
		return
	if _initial_join_completed:
		_schedule_reconnect(&"host_unavailable")
	else:
		_clear_peer_to_offline()
		_set_connection_state(&"failed", &"host_unavailable")


func _on_server_disconnected() -> void:
	if not _is_guest_session or _stopping:
		return
	_clear_remote_presence()
	_guest_cache = LanClientState.new()
	if connection_state == &"reconnecting" and _reconnect_timer >= 0.0:
		return
	_schedule_reconnect(&"host_closed")


func _on_peer_connected(peer_id: int) -> void:
	if _is_host and peer_id > 1:
		guest_state_changed.emit(peer_id, &"authenticating", &"peer_connected")


func _on_peer_disconnected(peer_id: int) -> void:
	if _is_host and peer_id > 1:
		_drop_authenticated_peer(peer_id, &"disconnected", false)
	elif _is_guest_session and peer_id > 1:
		remote_peer_left.emit(peer_id)


func _schedule_reconnect(reason: StringName) -> void:
	_clear_peer_to_offline()
	_set_connection_state(&"reconnecting", reason)
	_reconnect_attempt += 1
	var delay := minf(0.5 * pow(2.0, float(mini(_reconnect_attempt - 1, 4))), 8.0)
	_reconnect_timer = delay


func _clear_peer_to_offline() -> void:
	if _network_peer != null:
		_network_peer.close()
		_network_peer = null
	if is_inside_tree():
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


@rpc("any_peer", "call_remote", "reliable", RELIABLE_CHANNEL)
func _rpc_authenticate(token: PackedByteArray, version: int) -> void:
	if not _is_host:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if peer_id <= 1 or _authenticated_peers.has(peer_id) \
			or not _consume_rate(peer_id, &"auth", 2):
		return
	if version != PROTOCOL_VERSION:
		_rpc_join_response.rpc_id(peer_id, false, &"version_mismatch", &"", {})
		guest_state_changed.emit(peer_id, &"failed", &"version_mismatch")
		return
	if token.size() != IDENTITY_TOKEN_BYTES:
		_rpc_join_response.rpc_id(peer_id, false, &"authentication_failed", &"", {})
		guest_state_changed.emit(peer_id, &"failed", &"authentication_failed")
		return
	if host_mode == HOST_MODE_PRIVATE:
		_rpc_join_response.rpc_id(peer_id, false, &"host_private", &"", {})
		guest_state_changed.emit(peer_id, &"failed", &"host_private")
		return
	if _authenticated_peers.size() >= MAX_AUTHENTICATED_GUESTS:
		_rpc_join_response.rpc_id(peer_id, false, &"valley_full", &"", {})
		guest_state_changed.emit(peer_id, &"failed", &"valley_full")
		return
	if _bridge == null or not _bridge_supports_transport(_bridge):
		_rpc_join_response.rpc_id(peer_id, false, &"presence_unavailable", &"", {})
		guest_state_changed.emit(peer_id, &"failed", &"world_unavailable")
		return
	var actor_id := _derive_actor_id(token)
	var admission: Variant = _bridge.call("connect_guest", peer_id, actor_id)
	if not admission is Dictionary or not bool(admission.get("ok", false)):
		var reason := StringName(str(admission.get("reason", &"peer_unauthorized"))) \
			if admission is Dictionary else &"peer_unauthorized"
		_rpc_join_response.rpc_id(peer_id, false, reason, &"", {})
		guest_state_changed.emit(peer_id, &"failed", reason)
		return
	var initial: Variant = admission.get("snapshot", {})
	if not initial is Dictionary or not _valid_state_packet(initial) \
			or initial.get("kind") != &"snapshot":
		_bridge.call("disconnect_guest", peer_id)
		_rpc_join_response.rpc_id(peer_id, false, &"snapshot_invalid", &"", {})
		guest_state_changed.emit(peer_id, &"failed", &"snapshot_invalid")
		return
	_authenticated_peers[peer_id] = {
		"actor_id": actor_id,
	}
	_rpc_join_response.rpc_id(peer_id, true, &"", actor_id, initial)
	guest_state_changed.emit(peer_id, &"connected", &"authenticated")


@rpc("authority", "call_remote", "reliable", RELIABLE_CHANNEL)
func _rpc_join_response(ok: bool, reason: StringName, actor_id: StringName,
		initial_packet: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1 or not _is_guest_session:
		return
	if not ok:
		_clear_peer_to_offline()
		if _initial_join_completed:
			if _reconnectable_reason(reason):
				_schedule_reconnect(reason)
			else:
				_set_connection_state(&"failed", reason)
		else:
			_set_connection_state(&"failed", reason)
		return
	_set_connection_state(&"synchronizing", &"snapshot_received")
	var expected_actor_id := _derive_actor_id(_identity_token)
	if actor_id != expected_actor_id or not _valid_state_packet(initial_packet) \
			or initial_packet.get("kind") != &"snapshot":
		_clear_peer_to_offline()
		_set_connection_state(&"failed", &"snapshot_invalid")
		return
	var cache := LanClientState.new()
	if not cache.apply(initial_packet):
		_clear_peer_to_offline()
		_set_connection_state(&"failed", &"snapshot_invalid")
		return
	guest_actor_id = actor_id
	_guest_cache = cache
	_emit_state_packet(initial_packet)
	_initial_join_completed = true
	_reconnect_attempt = 0
	_set_connection_state(&"connected", &"ready")
	if not _join_ready_emitted:
		_join_ready_emitted = true
		join_ready.emit(guest_actor_id, initial_packet.duplicate(true))


@rpc("any_peer", "call_remote", "unreliable_ordered", PRESENCE_CHANNEL)
func _rpc_send_pose(pose: Transform3D, claimed_item_id: StringName) -> void:
	if not _is_host:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _authenticated_peers.has(peer_id) or not pose.is_finite() \
			or not _consume_rate(peer_id, &"presence", MAX_PRESENCE_PER_SECOND):
		return
	if not claimed_item_id.is_empty() and _sanitize_carried_item(claimed_item_id).is_empty():
		return
	var accepted := pose
	if _bridge != null and _bridge.has_method("update_guest_pose"):
		var bridge_pose: Variant = _bridge.call("update_guest_pose", peer_id, pose)
		if bridge_pose is Transform3D and bridge_pose.is_finite():
			accepted = _normalized_pose(bridge_pose)
	else:
		return
	var carried_item := _sanitize_carried_item(claimed_item_id)
	_remote_peers[peer_id] = true
	remote_pose.emit(peer_id, accepted, carried_item)
	_broadcast_presence(peer_id, accepted, carried_item, peer_id)


@rpc("authority", "call_remote", "unreliable_ordered", PRESENCE_CHANNEL)
func _rpc_presence(peer_id: int, pose: Transform3D, item_id: StringName) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if not pose.is_finite():
		return
	var carried_item := _sanitize_carried_item(item_id)
	if not item_id.is_empty() and carried_item.is_empty():
		return
	if _is_guest_session:
		if sender_id != 1 or peer_id <= 0:
			return
		_remote_peers[peer_id] = true
		remote_pose.emit(peer_id, _normalized_pose(pose), carried_item)
	elif _is_host:
		if sender_id != 1 or peer_id <= 0 or peer_id == 1:
			return
		if not _authenticated_peers.has(peer_id):
			return
		_remote_peers[peer_id] = true
		remote_pose.emit(peer_id, _normalized_pose(pose), carried_item)


@rpc("authority", "call_remote", "reliable", RELIABLE_CHANNEL)
func _rpc_peer_left(peer_id: int) -> void:
	if multiplayer.get_remote_sender_id() != 1 or not _is_guest_session or peer_id <= 0:
		return
	_remote_peers.erase(peer_id)
	remote_peer_left.emit(peer_id)


@rpc("authority", "call_remote", "reliable", RELIABLE_CHANNEL)
func _rpc_host_closing(reason: StringName) -> void:
	if multiplayer.get_remote_sender_id() != 1 or not _is_guest_session:
		return
	if reason == &"host_private":
		_reconnect_timer = -1.0
		_clear_peer_to_offline()
		_set_connection_state(&"failed", reason)
		return
	_schedule_reconnect(reason)


func _broadcast_presence(peer_id: int, pose: Transform3D, item_id: StringName,
		except_peer_id: int) -> void:
	if _is_host:
		for target_peer_id: int in _authenticated_peers.keys():
			if target_peer_id != except_peer_id:
				_rpc_presence.rpc_id(target_peer_id, peer_id, pose, item_id)


func _drop_authenticated_peer(peer_id: int, reason: StringName, notify_peer: bool) -> void:
	var admitted: Dictionary = _authenticated_peers.get(peer_id, {})
	if admitted.is_empty():
		return
	if notify_peer and _network_peer != null:
		_rpc_host_closing.rpc_id(peer_id, reason)
	_authenticated_peers.erase(peer_id)
	_rate_windows.erase(peer_id)
	if _bridge != null and _bridge.has_method("disconnect_guest"):
		_bridge.call("disconnect_guest", peer_id)
	guest_state_changed.emit(peer_id, &"disconnected", reason)
	_remote_peers.erase(peer_id)
	remote_peer_left.emit(peer_id)
	for target_peer_id: int in _authenticated_peers.keys():
		_rpc_peer_left.rpc_id(target_peer_id, peer_id)
	if notify_peer and multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		var network_peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		var enet_peer := network_peer.get_peer(peer_id)
		if enet_peer != null and enet_peer.is_active():
			enet_peer.peer_disconnect_later()


func _reconnectable_reason(reason: StringName) -> bool:
	return reason in [&"host_unavailable", &"host_closed", &"disconnected", &"host_private", &"valley_full"]


func _clear_remote_presence() -> void:
	for peer_id: int in _remote_peers.keys():
		remote_peer_left.emit(peer_id)
	_remote_peers.clear()


func _emit_state_packet(packet: Dictionary) -> void:
	state_packet_received.emit(packet.duplicate(true))


func _consume_rate(peer_id: int, bucket: StringName, limit: int) -> bool:
	var now := Time.get_ticks_msec()
	var peer_window: Dictionary = _rate_windows.get(peer_id, {})
	var samples: Array = peer_window.get(bucket, [])
	while not samples.is_empty() and now - int(samples[0]) >= 1000:
		samples.pop_front()
	if samples.size() >= limit:
		peer_window[bucket] = samples
		_rate_windows[peer_id] = peer_window
		return false
	samples.append(now)
	peer_window[bucket] = samples
	_rate_windows[peer_id] = peer_window
	return true


func _valid_state_packet(packet: Dictionary) -> bool:
	var epoch: Variant = packet.get("epoch")
	var revision: Variant = packet.get("revision")
	var state: Variant = packet.get("state")
	return packet.get("version", 0) == PROTOCOL_VERSION \
		and epoch is int and epoch >= 1 \
		and revision is int and revision >= 0 \
		and packet.get("kind") == &"snapshot" \
		and state is Dictionary and _wire_value_valid(packet)


func _wire_value_valid(value: Variant) -> bool:
	var budget := [MAX_WIRE_BYTES]
	if not _wire_value_valid_recursive(value, budget, 0):
		return false
	return var_to_bytes(value).size() <= MAX_WIRE_BYTES


func _wire_value_valid_recursive(value: Variant, budget: Array, depth: int) -> bool:
	if depth > MAX_WIRE_DEPTH or budget[0] < 0:
		return false
	budget[0] -= 8
	if value is Dictionary:
		if value.size() > MAX_CONTAINER_ITEMS:
			return false
		for key: Variant in value:
			if not _wire_value_valid_recursive(key, budget, depth + 1) \
					or not _wire_value_valid_recursive(value[key], budget, depth + 1):
				return false
		return budget[0] >= 0
	if value is Array:
		if value.size() > MAX_CONTAINER_ITEMS:
			return false
		for item: Variant in value:
			if not _wire_value_valid_recursive(item, budget, depth + 1):
				return false
		return budget[0] >= 0
	if value is String or value is StringName:
		budget[0] -= String(value).length() * 4
		return String(value).length() <= 4096 and budget[0] >= 0
	if value is PackedByteArray:
		budget[0] -= value.size()
		return value.size() <= MAX_WIRE_BYTES and budget[0] >= 0
	if typeof(value) in [TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID]:
		return false
	if typeof(value) in [TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY,
			TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY,
			TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_VECTOR2_ARRAY,
			TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_COLOR_ARRAY]:
		var packed_size: int = value.size()
		if packed_size > MAX_CONTAINER_ITEMS:
			return false
		budget[0] -= packed_size * 32
	return budget[0] >= 0


func _load_or_create_identity_token() -> PackedByteArray:
	var path := identity_path_override if not identity_path_override.is_empty() else IDENTITY_PATH
	if FileAccess.file_exists(path):
		var input := FileAccess.open(path, FileAccess.READ)
		if input != null:
			var token := input.get_buffer(IDENTITY_TOKEN_BYTES)
			var extra := input.get_buffer(1)
			input.close()
			if token.size() == IDENTITY_TOKEN_BYTES and extra.is_empty():
				return token
	var token := Crypto.new().generate_random_bytes(IDENTITY_TOKEN_BYTES)
	if token.size() != IDENTITY_TOKEN_BYTES:
		return PackedByteArray()
	var output := FileAccess.open(path, FileAccess.WRITE)
	if output == null:
		return PackedByteArray()
	output.store_buffer(token)
	output.flush()
	output.close()
	return token


func _derive_actor_id(token: PackedByteArray) -> StringName:
	if token.size() != IDENTITY_TOKEN_BYTES:
		return &""
	var hashing := HashingContext.new()
	if hashing.start(HashingContext.HASH_SHA256) != OK or hashing.update(token) != OK:
		return &""
	return StringName("guest:" + hashing.finish().hex_encode())


func _normalized_pose(pose: Transform3D) -> Transform3D:
	if not pose.is_finite():
		return Transform3D.IDENTITY
	var yaw := pose.basis.orthonormalized().get_euler().y
	if not is_finite(yaw):
		return Transform3D(Basis.IDENTITY, pose.origin)
	return Transform3D(Basis(Vector3.UP, yaw), pose.origin)


func _sanitize_carried_item(item_id: StringName) -> StringName:
	var text := String(item_id)
	if text.is_empty():
		return &""
	if text.length() > MAX_CARRIED_ITEM_ID_LENGTH:
		return &""
	for index in text.length():
		var codepoint := text.unicode_at(index)
		if codepoint < 33 or codepoint > 126:
			return &""
	return item_id


func _is_ip_literal(address: String) -> bool:
	if ":" not in address:
		var octets := address.split(".", true)
		if octets.size() != 4:
			return false
		for octet: String in octets:
			if octet.is_empty() or octet.length() > 3:
				return false
			for index in octet.length():
				var codepoint := octet.unicode_at(index)
				if codepoint < 48 or codepoint > 57:
					return false
			if int(octet) > 255:
				return false
		return true
	if address.count("::") > 1 or "%" in address:
		return false
	var compressed := "::" in address
	if (address.begins_with(":") and not address.begins_with("::")) \
			or (address.ends_with(":") and not address.ends_with("::")):
		return false
	var normalized := address.replace("::", ":") if compressed else address
	var groups := normalized.split(":", false)
	if (compressed and groups.size() >= 8) or (not compressed and groups.size() != 8):
		return false
	for group: String in groups:
		if group.is_empty() or group.length() > 4:
			return false
		for index in group.length():
			var codepoint := group.to_lower().unicode_at(index)
			if not ((codepoint >= 48 and codepoint <= 57) or (codepoint >= 97 and codepoint <= 102)):
				return false
	return compressed or groups.size() == 8


func _bridge_supports_transport(bridge: Object) -> bool:
	if not is_instance_valid(bridge):
		return false
	for method_name: StringName in [&"connect_guest", &"disconnect_guest",
			&"update_guest_pose", &"snapshot_for_guest"]:
		if not bridge.has_method(method_name):
			return false
	return true


func _set_connection_state(state: StringName, reason: StringName) -> void:
	if connection_state == state:
		connection_state_changed.emit(state, reason)
		return
	connection_state = state
	connection_state_changed.emit(state, reason)
