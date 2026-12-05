class_name LanClientState
extends RefCounted

## Holds the most recent authenticated presence handshake.

var epoch := 0
var revision := -1
var needs_snapshot := true
var _state: Dictionary = {}


func snapshot() -> Dictionary:
	return _state.duplicate(true)


func apply(packet: Dictionary) -> bool:
	var packet_epoch: Variant = packet.get("epoch")
	var packet_revision: Variant = packet.get("revision")
	var data: Variant = packet.get("state")
	if packet.get("version", 0) != LanPacketProtocol.PROTOCOL_VERSION \
			or not packet_epoch is int or packet_epoch < 1 \
			or not packet_revision is int or packet_revision < 0 \
			or packet.get("kind") != &"snapshot" or not data is Dictionary \
			or not data.get("player", {}) is Dictionary:
		return false
	if packet_epoch < epoch or (packet_epoch == epoch and packet_revision < revision):
		return false
	epoch = packet_epoch
	revision = packet_revision
	_state = data.duplicate(true)
	needs_snapshot = false
	return true
