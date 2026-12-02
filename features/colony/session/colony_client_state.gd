class_name ColonyClientState
extends RefCounted

## Versioned view cache. A transport can serialize packets with Godot Variants
## with object decoding disabled. State contains stable IDs, math types and data.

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
	if packet.get("version", 0) != ColonyCommandHost.PROTOCOL_VERSION 			or not packet_epoch is int or packet_epoch < 1 			or not packet_revision is int or packet_revision < 0 			or not data is Dictionary:
		return false
	if packet_epoch < epoch or (packet_epoch == epoch and packet_revision < revision):
		return false
	match packet.get("kind"):
		&"snapshot":
			if not data.has_all(["tick", "cells", "player"]):
				return false
			_state = data.duplicate(true)
			epoch = packet_epoch
			revision = packet_revision
			needs_snapshot = false
			return true
		&"patch":
			if packet_epoch == epoch and packet_revision == revision:
				return false
			if needs_snapshot or packet_epoch != epoch or packet.get("base_revision", -1) != revision 					or packet_revision != revision + 1:
				needs_snapshot = true
				return false
			for section: String in ["tick", "cells", "player", "lookout_traveller_stage", "lookout_bench"]:
				if data.has(section):
					var value: Variant = data[section]
					_state[section] = value.duplicate(true) if value is Dictionary else value
			revision = packet_revision
			return true
	return false
