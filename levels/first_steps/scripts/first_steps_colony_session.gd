class_name FirstStepsColonySession
extends Node

## Connects First Steps' loaded colony records to its streamed scene instances.

const LOCAL_PLAYER_ID := &"local_player"
const PickupItem := preload("res://features/items/scripts/pickup_item.gd")
const LanWorldBridge := preload("res://features/colony/session/colony_lan_world_bridge.gd")
const SUPPLY_BIN: ColonyPlaceableDefinition = preload("res://features/colony/placeables/supply_bin.tres")
const TRAIL_BENCH: ColonyPlaceableDefinition = preload("res://features/colony/placeables/trail_bench.tres")
const BRANCH_WOOD := &"material.branch_wood"
const RIVER_PEBBLE := &"material.river_pebble"
const VIEW_CONTAINER := "PlayerPlacements"
const CLEARING_CELL := Vector2i.ZERO
const LOOKOUT_CELL := Vector2i(0, -1)
const WORKER_ID := &"fern"
const WORKER_HOME := Vector3(38.0, 6.22, 17.6)
const WORKER_PATCH := Vector3(34.0, 5.54, 20.5)

var world: ColonyWorld
var _streamer: WorldChunkStreamer
var _rules: FirstStepsPlacementRules
var _views: Dictionary[StringName, ColonyPlacementView] = {}
var _placement_preview: ColonyPlacementPreview
var _gather_controls: FirstStepsGatherControls
var _lookout_controls: FirstStepsLookoutTravellerControls
var _worker_view: FairyGatherWorkerView
var _lookout_bench: FirstStepsLookoutBenchView
var _lookout_traveller: LookoutTravellerView
var _local_hud: TouchControlsHUD
var _local_runner: ParkourController
var _source_views: Dictionary[StringName, PickupItem] = {}
var _chunk_source_ids: Dictionary[Vector2i, Array] = {}
var _resident_source_cells: Array[Vector2i] = []
var _last_worker_record: Dictionary = {}
var _lookout_request_prefix := ""
var _lookout_request_sequence := 0
var _lookout_stage: StringName
var _lookout_guidance_queued := false
var _lookout_guidance := ""
var _lan: Node
var _lan_guest := false
var _lan_replica: ColonyClientReplica
var _lan_bridge: RefCounted
var _lan_avatars: Dictionary[int, Node3D] = {}
var _pose_elapsed := 0.0
var _lan_status: Label
var _lan_status_time := 0.0
var _applying_lan_state := false
var _observing_live_lan_patch := false
var _lan_has_clearing_state := false
var _last_hotbar_selected_slot := -1
var _guest_reconnect_surface_visible := false
var _lan_address_timer: Timer
var _last_published_lan_addresses: Array[String] = []
var _pending_pickups: Dictionary[StringName, StringName] = {}
var _resolved_pickup_requests: Dictionary[StringName, bool] = {}


func configure(
		runner: ParkourController, terrain: Terrain3D, water: WaterBody3D,
		streamer: WorldChunkStreamer, save_path: String) -> bool:
	_streamer = streamer
	_local_runner = runner
	_lan = get_node_or_null("/root/ColonyLan")
	_lan_guest = is_instance_valid(_lan) and _lan.call("is_guest")
	_rules = FirstStepsPlacementRules.new(terrain, water, streamer)
	world = ColonyWorld.new()
	world.name = "ColonyWorld"
	add_child(world)
	var configured := false
	if _lan_guest:
		_lan_replica = ColonyClientReplica.new()
		configured = _lan_replica.configure(world, LOCAL_PLAYER_ID, runner.inventory, runner, runner.hotbar, _rules.validate)
	else:
		configured = world.configure(ColonySaveStore.new(save_path), _rules.validate) \
			and world.register_actor(LOCAL_PLAYER_ID, runner.inventory, runner, runner.hotbar)
	if not configured:
		world.queue_free()
		world = null
		return false
	_lookout_request_prefix = Crypto.new().generate_random_bytes(8).hex_encode()
	_lookout_controls = FirstStepsLookoutTravellerControls.new()
	_lookout_controls.name = "LookoutTravellerControls"
	add_child(_lookout_controls)
	_lookout_controls.configure(
		runner, world, LOCAL_PLAYER_ID, _request_lookout_discovery, _request_build_lookout_bench
	)
	_streamer.chunk_activated.connect(_on_chunk_activated)
	_streamer.chunk_retiring.connect(_on_chunk_retiring)
	world.placement_committed.connect(_on_placement_committed)
	world.clock_advanced.connect(_on_clock_advanced)
	world.source_remaining_changed.connect(_on_source_remaining_changed)
	world.lookout_traveller_stage_changed.connect(_on_lookout_traveller_stage_changed)
	world.lookout_bench_state_changed.connect(_on_lookout_bench_state_changed)
	runner.inventory.changed.connect(_queue_lookout_guidance)
	for source_id in _bind_sources(runner.get_parent()):
		var cell := _streamer.cell_for_position(_source_views[source_id].global_position)
		if not _resident_source_cells.has(cell):
			_resident_source_cells.append(cell)
	_placement_preview = ColonyPlacementPreview.new()
	_placement_preview.name = "ColonyPlacementPreview"
	add_child(_placement_preview)
	_placement_preview.bind(runner, world, LOCAL_PLAYER_ID, _submit_lan_placement if _lan_guest else Callable())
	var worker_configured := world.configure_gather_worker(WORKER_ID, WORKER_HOME, WORKER_PATCH, 3, 6)
	if worker_configured:
		_last_worker_record = world.gather_job_for_worker(WORKER_ID)
		_gather_controls = FirstStepsGatherControls.new()
		_gather_controls.name = "FernGatherControls"
		add_child(_gather_controls)
		_gather_controls.configure(
			runner, world, LOCAL_PLAYER_ID, WORKER_ID, WORKER_HOME, _request_fern_wood_withdrawal,
			_submit_lan_order if _lan_guest else Callable(), _submit_lan_cancel if _lan_guest else Callable(),
			StringName(str(_lan.get("guest_actor_id"))) if _lan_guest else LOCAL_PLAYER_ID
		)
		world.gather_order_updated.connect(_on_gather_order_updated)
		world.bin_supplies_changed.connect(_on_bin_supplies_changed)
	_local_hud = runner.touch_hud
	if _local_hud != null:
		_lan_address_timer = Timer.new()
		_lan_address_timer.name = "LanAddressRefreshTimer"
		_lan_address_timer.wait_time = 1.0
		_lan_address_timer.one_shot = false
		_lan_address_timer.process_mode = Node.PROCESS_MODE_ALWAYS
		_lan_address_timer.timeout.connect(_poll_lan_addresses)
		add_child(_lan_address_timer)
		_local_hud.bind_placement_controls(_route_world_touch, _set_world_menu_open, _cancel_world_touches)
		_local_hud.set_colony_skills_snapshot(world.progression_snapshot(LOCAL_PLAYER_ID))
		_local_hud.set_lookout_traveller_stage(world.lookout_traveller_stage())
		world.progression_awarded.connect(_on_progression_awarded)
	_lookout_stage = world.lookout_traveller_stage()
	_lookout_controls.set_stage(_lookout_stage)
	_queue_lookout_guidance()
	_start_lan()
	return true


func get_placement_view(object_id: StringName) -> ColonyPlacementView:
	return _views.get(object_id)


func _on_progression_awarded(actor_id: StringName, award: Dictionary) -> void:
	if actor_id == LOCAL_PLAYER_ID and is_instance_valid(_local_hud):
		_local_hud.show_colony_award(award)
		_queue_lookout_guidance()


func _route_world_touch(event: InputEvent) -> bool:
	if _lookout_controls != null and _lookout_controls.handle_touch(event):
		return true
	if _gather_controls != null and _gather_controls.handle_touch(event):
		return true
	return _placement_preview != null and _placement_preview.handle_touch(event)


func _set_world_menu_open(open: bool) -> void:
	if _placement_preview != null:
		_placement_preview.set_menu_open(open)
	if _gather_controls != null:
		_gather_controls.set_menu_open(open)
	if _lookout_controls != null:
		_lookout_controls.set_menu_open(open)
	if open and _lan_bridge != null:
		_refresh_lan_details()
	if is_instance_valid(_lan_address_timer):
		if open and not _lan_guest and _lan_bridge != null:
			_lan_address_timer.start()
		else:
			_lan_address_timer.stop()
	_sync_lan_status_surface()


func _cancel_world_touches() -> void:
	if _placement_preview != null:
		_placement_preview.cancel_active_touches()
	if _gather_controls != null:
		_gather_controls.cancel_active_touches()
	if _lookout_controls != null:
		_lookout_controls.cancel_active_touches()


func _exit_tree() -> void:
	if not _lan_guest and is_instance_valid(world) and world.save_now() != OK:
		push_warning("First Steps colony save could not be written.")
	if is_instance_valid(_lan) and (_lan_guest or _lan_bridge != null):
		_lan.call("stop")


func _on_chunk_activated(cell: Vector2i, chunk: Node3D) -> void:
	_chunk_source_ids[cell] = _bind_sources(chunk)
	if cell == LOOKOUT_CELL:
		_lookout_bench = chunk.get_node_or_null("Bench") as FirstStepsLookoutBenchView
		_lookout_traveller = chunk.get_node_or_null("LookoutTraveller") as LookoutTravellerView
		if is_instance_valid(_lookout_bench):
			world.register_lookout_bench(_lookout_bench.global_position)
			_lookout_controls.bind_bench_site(_lookout_bench)
		else:
			push_warning("First Steps Lookout chunk has no authored Bench site.")
		if is_instance_valid(_lookout_traveller):
			world.register_lookout_traveller(_lookout_traveller.global_position)
			_lookout_controls.bind_traveller(_lookout_traveller)
		else:
			push_warning("First Steps Lookout chunk has no LookoutTraveller view.")
		_apply_lookout_presentation(world.lookout_traveller_stage())
	for record: Dictionary in world.placements_for_cell(cell):
		_show_placement(record, chunk)
	if cell == CLEARING_CELL and _gather_controls != null:
		_worker_view = FairyGatherWorkerView.new()
		_worker_view.name = "Fern"
		_worker_view.configure(WORKER_HOME)
		chunk.add_child(_worker_view)
		_worker_view.apply_order(world.gather_job_for_worker(WORKER_ID), world.world_clock_tick, false)


func _on_chunk_retiring(cell: Vector2i, chunk: Node3D) -> void:
	if cell == LOOKOUT_CELL:
		world.unregister_lookout_traveller()
		world.unregister_lookout_bench()
		_lookout_controls.bind_traveller(null)
		_lookout_controls.bind_bench_site(null)
		_lookout_traveller = null
		_lookout_bench = null
	for source_id: StringName in _chunk_source_ids.get(cell, []):
		world.unregister_pickup_source(source_id)
		_source_views.erase(source_id)
	_chunk_source_ids.erase(cell)
	if cell == CLEARING_CELL:
		_worker_view = null
	var container := chunk.get_node_or_null(VIEW_CONTAINER)
	if container == null:
		return
	for view: ColonyPlacementView in container.get_children():
		_views.erase(view.object_id)


## Shared by the local prompt and headless route fixtures. ColonyWorld validates
## the registered actor, active Lookout view, reach, and durable receipt.
func discover_lookout_traveller() -> Dictionary:
	return _request_lookout_discovery()


func _request_lookout_discovery() -> Dictionary:
	if not is_instance_valid(world):
		return {"ok": false, "reason": &"world_unavailable"}
	var request_id := _next_lookout_request_id(&"discover")
	if _lan_guest:
		return _submit_lan({"command": &"discover_lookout_traveller"}, request_id)
	return world.request_discover_lookout_traveller(LOCAL_PLAYER_ID, request_id)


func build_lookout_bench() -> Dictionary:
	return _request_build_lookout_bench()


func _request_build_lookout_bench() -> Dictionary:
	if not is_instance_valid(world):
		return {"ok": false, "reason": &"world_unavailable"}
	var request_id := _next_lookout_request_id(&"build")
	if _lan_guest:
		return _submit_lan({"command": &"build_lookout_bench"}, request_id)
	return world.request_build_lookout_bench(LOCAL_PLAYER_ID, request_id)


func withdraw_fern_wood(bin_id: StringName) -> Dictionary:
	return _request_withdraw_fern_wood(bin_id)


func _request_withdraw_fern_wood(bin_id: StringName) -> Dictionary:
	return _request_fern_wood_withdrawal(_next_lookout_request_id(&"withdraw"), bin_id)


func _request_fern_wood_withdrawal(request_id: StringName, bin_id: StringName) -> Dictionary:
	if not is_instance_valid(world):
		return {"ok": false, "reason": &"world_unavailable"}
	if _lan_guest:
		return _submit_lan({"command": &"withdraw_fern_wood", "bin_id": bin_id}, request_id)
	return world.request_withdraw_fern_wood(
		LOCAL_PLAYER_ID, request_id, bin_id
	)


func _next_lookout_request_id(action: StringName) -> StringName:
	_lookout_request_sequence += 1
	return StringName("%s/%s/%d" % [_lookout_request_prefix, action, _lookout_request_sequence])


func _on_lookout_traveller_stage_changed(stage: StringName) -> void:
	var show_rest_transition := _lookout_stage == &"discovered" and stage == &"resting" \
		and (not _lan_guest or _observing_live_lan_patch)
	_lookout_stage = stage
	_apply_lookout_presentation(stage, show_rest_transition)
	_queue_lookout_guidance()
	if is_instance_valid(_local_hud):
		_local_hud.set_lookout_traveller_stage(stage)


func _apply_lookout_presentation(stage: StringName, show_rest_transition: bool = false) -> void:
	if is_instance_valid(_lookout_controls):
		_lookout_controls.set_stage(stage)
	if is_instance_valid(_lookout_bench):
		_lookout_bench.set_built(stage == &"resting")
	if is_instance_valid(_lookout_traveller):
		_lookout_traveller.set_stage(stage, _lookout_bench, show_rest_transition)


func _on_lookout_bench_state_changed(_state: Dictionary) -> void:
	_queue_lookout_guidance()


func _queue_lookout_guidance() -> void:
	if _lookout_guidance_queued:
		return
	_lookout_guidance_queued = true
	_refresh_lookout_guidance.call_deferred()


func _refresh_lookout_guidance() -> void:
	_lookout_guidance_queued = false
	if not is_instance_valid(world) or not is_instance_valid(_local_runner):
		return
	var guidance := _next_lookout_step() if _lookout_stage == &"discovered" else ""
	if guidance == _lookout_guidance:
		return
	_lookout_guidance = guidance
	if is_instance_valid(_local_hud):
		_local_hud.set_lookout_traveller_guidance(guidance)
	if is_instance_valid(_lookout_controls):
		_lookout_controls.set_project_guidance(guidance)


func _next_lookout_step() -> String:
	var inventory := _local_runner.inventory
	if not world.lookout_bench_snapshot().get("first_withdrawal_recorded", false) \
			or inventory.get_quantity(BRANCH_WOOD) < int(TRAIL_BENCH.material_costs[BRANCH_WOOD]):
		return _fern_wood_guidance(inventory)
	var missing_pebbles := int(TRAIL_BENCH.material_costs[RIVER_PEBBLE]) - inventory.get_quantity(RIVER_PEBBLE)
	if missing_pebbles > 0:
		var pebble := "River Pebble" if missing_pebbles == 1 else "River Pebbles"
		return "Find %d more %s near the clearing or the higher trail sign." % [missing_pebbles, pebble]
	var progress := world.progression_snapshot(LOCAL_PLAYER_ID)
	if not progress.get("unlocked_ids", []).has(TRAIL_BENCH.required_unlock):
		var needed_xp := int(progress.get("next_threshold", -1)) - int(progress.get("xp", 0))
		if needed_xp > 0:
			return "Earn %d more Colony Craft XP by gathering, planting, or building." % needed_xp
		return "Open Skills to check the Trail Bench unlock."
	return "Return to the oak at Creek Lookout to build the Trail Bench."


func _fern_wood_guidance(inventory: PlayerInventory) -> String:
	var has_bin := false
	for placement: Dictionary in world.placements_for_cell(CLEARING_CELL):
		if placement.definition_id != SUPPLY_BIN.definition_id:
			continue
		has_bin = true
		if world.get_bin_delivered_count(StringName(placement.object_id)) > 0:
			return "Take one Branch Wood from Fern’s Supply Bin in the clearing."
	var phase: StringName = _last_worker_record.get("phase", &"")
	if phase in [&"pending", &"outbound", &"working", &"delivering"]:
		return "Fern is on the job. Take one Branch Wood from the Supply Bin after she delivers it."
	if has_bin:
		return "Ask Fern in the clearing to gather wood for the Supply Bin."
	if _lan_guest and not _lan_has_clearing_state:
		return "Head back to Fern in the Colony Clearing to arrange a wood delivery."
	if inventory.get_quantity(BRANCH_WOOD) < int(SUPPLY_BIN.material_costs[BRANCH_WOOD]):
		return "Gather Branch Wood by the clearing sign, then use a Gear shortcut to build a Supply Bin."
	return "Assign Branch Wood to a Gear shortcut and build a Supply Bin near Fern."


func _on_placement_committed(record: Dictionary) -> void:
	if record.get("definition_id") == SUPPLY_BIN.definition_id:
		_queue_lookout_guidance()
	var chunk := _streamer.get_chunk(record.cell)
	if chunk != null:
		_show_placement(record, chunk)


func _show_placement(record: Dictionary, chunk: Node3D) -> void:
	var object_id := StringName(record.object_id)
	if _views.has(object_id):
		return
	var definition := world.definition_for_id(record.definition_id)
	if definition == null or definition.version != record.definition_version:
		return
	var view := ColonyPlacementView.new()
	if not view.populate(record, definition, world.world_clock_tick):
		view.free()
		return
	var container := chunk.get_node_or_null(VIEW_CONTAINER) as Node3D
	if container == null:
		container = Node3D.new()
		container.name = VIEW_CONTAINER
		chunk.add_child(container)
	container.add_child(view)
	view.global_transform = record.transform
	view.bind_world_clock(world)
	_views[object_id] = view
	_on_bin_supplies_changed(object_id, world.get_bin_delivered_count(object_id))


func _on_bin_supplies_changed(object_id: StringName, count: int) -> void:
	_queue_lookout_guidance()
	var view := get_placement_view(object_id)
	if view == null:
		return
	var counter := view.get_child(0) as SupplyBinCounter
	if counter != null:
		counter.set_wood_count(count)


func _show_bin_deposit_cue(object_id: StringName, count: int, recovery_delivery: bool) -> void:
	var view := get_placement_view(object_id)
	if view == null:
		return
	var counter := view.get_child(0) as SupplyBinCounter
	if counter != null:
		counter.show_deposit_cue(count, recovery_delivery)


func _on_gather_order_updated(record: Dictionary) -> void:
	if record.get("worker_id", &"") != WORKER_ID:
		return
	var previous_job_id := StringName(str(_last_worker_record.get("job_id", "")))
	var previous_phase := StringName(str(_last_worker_record.get("phase", "")))
	var job_id := StringName(str(record.get("job_id", "")))
	var phase := StringName(str(record.get("phase", "")))
	var committed_delivery_transition := job_id == previous_job_id \
		and previous_phase == &"delivering" and phase == &"delivered" \
		and bool(record.get("delivery_applied", false)) \
		and (not _lan_guest or _observing_live_lan_patch)
	_last_worker_record = record.duplicate(true)
	_queue_lookout_guidance()
	if is_instance_valid(_worker_view):
		# Only a live delivering -> delivered host patch announces completion.
		# A first snapshot or reconnect can include a terminal result; reconstruct
		# that state quietly while preserving the one live deposit cue.
		_worker_view.apply_order(record, world.world_clock_tick, committed_delivery_transition)
		if committed_delivery_transition:
			var bin_id := StringName(str(record.get("bin_object_id", "")))
			var delivery_position: Vector3 = record.get(
				"delivery_position", record.get("to_position", Vector3.ZERO)
			)
			var delivered_count := int(record.get("delivered_count", record.get("batch_count", 0)))
			var recovery_delivery := bool(record.get("recovery_delivery", false))
			_worker_view.show_accepted_deposit(delivery_position, delivered_count, recovery_delivery)
			_show_bin_deposit_cue(bin_id, delivered_count, recovery_delivery)
	if committed_delivery_transition and is_instance_valid(_gather_controls):
		_gather_controls.show_delivery_notice(
			int(record.get("delivered_count", record.get("batch_count", 0))),
			bool(record.get("recovery_delivery", false))
		)


func _on_clock_advanced(tick: int) -> void:
	for view: ColonyPlacementView in _views.values():
		view.observe_world_tick(tick, not _lan_guest or _observing_live_lan_patch)
	if is_instance_valid(_worker_view):
		_worker_view.apply_order(world.gather_job_for_worker(WORKER_ID), tick, false)


func _bind_sources(container: Node) -> Array[StringName]:
	var ids: Array[StringName] = []
	for node in get_tree().get_nodes_in_group(PickupItem.GROUP):
		var pickup := node as PickupItem
		if pickup == null or pickup.source_id.is_empty() or not container.is_ancestor_of(pickup):
			continue
		var cell := _streamer.cell_for_position(pickup.global_position)
		var source_id := pickup.source_id
		if _source_views.has(source_id) or (not _lan_guest and not world.register_pickup_source(
				source_id, pickup.item_definition, pickup.remaining_count, _can_gather.bind(pickup), cell,
				bool(pickup.get_meta("colony_gather_xp", true)))):
			push_warning("First Steps could not register pickup source '%s'." % source_id)
			pickup.apply_world_remaining_count(0)
			continue
		ids.append(source_id)
		_source_views[source_id] = pickup
		pickup.bind_world_take(_request_local_gather)
		pickup.apply_world_remaining_count(world.source_remaining_count(source_id, pickup.remaining_count))
	return ids


func _can_gather(actor: Node3D, pickup: PickupItem) -> bool:
	if not is_instance_valid(pickup) or not actor is PhysicsBody3D:
		return false
	var runner := actor as ParkourController
	var origin := runner.get_capsule_center() if runner != null else actor.global_position + Vector3.UP * 0.4
	return pickup.is_reachable(actor as PhysicsBody3D, origin)


func _request_local_gather(picker: PhysicsBody3D, source_id: StringName) -> int:
	if picker != _local_runner:
		return 0
	var revision := _local_runner.inventory.revision
	if _lan_guest:
		var request_id := _next_lookout_request_id(&"pickup")
		var request_key := _normalized_lan_request_id(request_id)
		_pending_pickups[request_key] = source_id
		var result := _submit_lan({"command": &"pickup", "source_id": source_id,
			"inventory_revision": revision}, request_id)
		if not bool(result.get("pending", false)):
			_pending_pickups.erase(request_key)
			_show_lan_status(str(result.get("reason_text", "Waiting for the Valley host.")))
		return 0
	var request_id := StringName("solo-gather/%s/%d" % [source_id, revision])
	var result := world.request_pickup(LOCAL_PLAYER_ID, request_id, source_id, revision)
	if not bool(result.get("ok", false)):
		if StringName(str(result.get("reason", ""))) == &"inventory_full":
			if is_instance_valid(_local_hud):
				_local_hud.show_pickup_rejected("Pack full")
		elif StringName(str(result.get("reason", ""))) != &"pickup_out_of_reach":
			_show_lan_status(str(result.get("reason_text", "Could not pick up that item.")))
	elif not bool(result.get("replayed", false)) and is_instance_valid(_local_hud):
		_local_hud.show_first_steps_gear_hint_for_pickup(
			result, _local_runner.hotbar.slots.has(BRANCH_WOOD)
		)
	return int(result.get("accepted_count", 0)) if not result.get("replayed", false) else 0


func _on_source_remaining_changed(source_id: StringName, remaining: int) -> void:
	var pickup := _source_views.get(source_id) as PickupItem
	if is_instance_valid(pickup):
		pickup.apply_world_remaining_count(remaining)


func _start_lan() -> void:
	if not is_instance_valid(_lan):
		return
	_lan.connect(&"remote_pose", _on_lan_pose)
	_lan.connect(&"remote_peer_left", _remove_lan_avatar)
	_lan.connect(&"host_availability_changed", _on_lan_host_availability_changed)
	_lan.connect(&"host_mode_changed", _on_lan_host_mode_changed)
	if _lan_guest:
		_lan.connect(&"state_packet_received", _on_lan_state_packet)
		_lan.connect(&"guest_result", _on_lan_result)
		_lan.connect(&"connection_state_changed", _on_lan_connection_state_changed)
		_on_lan_state_packet({})
		_local_runner.hotbar.shortcut_user_changed.connect(_on_guest_shortcut_user_changed)
		_local_runner.hotbar.selection_changed.connect(_on_guest_hotbar_selection_changed)
		_last_hotbar_selected_slot = _local_runner.hotbar.selected_slot
		_refresh_lan_details()
		_on_lan_connection_state_changed(StringName(str(_lan.get("connection_state"))), &"ready")
		return
	if is_instance_valid(_local_hud) and _local_hud.has_signal(&"colony_lan_access_mode_requested"):
		var mode_callback := Callable(self, "_on_lan_access_mode_requested")
		if not _local_hud.is_connected(&"colony_lan_access_mode_requested", mode_callback):
			_local_hud.connect(&"colony_lan_access_mode_requested", mode_callback)
	var level := _local_runner.get_parent() as Node3D
	var marker := level.get_node_or_null("SafeSpawn") as Marker3D
	var spawn := marker.global_transform if marker != null else _local_runner.global_transform
	_lan_bridge = LanWorldBridge.new(world, _streamer, level, spawn, {WORKER_ID: CLEARING_CELL}, _resident_source_cells)
	var port := int(ProjectSettings.get_setting("chibi/lan/port", 24777))
	var host_error := int(_lan.call("host", _lan_bridge, port))
	_refresh_lan_details()
	if host_error != OK:
		_show_lan_status("Solo play · waiting for a local network", 8.0)


func _process(delta: float) -> void:
	if not is_instance_valid(_lan) or not is_instance_valid(_local_runner):
		return
	if _lan_status_time > 0.0:
		_lan_status_time -= delta
		if _lan_status_time <= 0.0 and is_instance_valid(_lan_status):
			_sync_lan_status_surface()
	if not _lan_guest and _lan_bridge == null:
		return
	_pose_elapsed += delta
	if _pose_elapsed >= 0.05:
		_pose_elapsed = 0.0
		var item := _local_runner.hotbar.selected_item_id
		if _local_runner.current_state != "Locomotion" or _local_runner.inventory.get_quantity(item) <= 0:
			item = &""
		_lan.call("send_pose", _local_runner.global_transform, item)


func _submit_lan(intent: Dictionary, request_id: StringName) -> Dictionary:
	intent["request_id"] = _normalized_lan_request_id(request_id)
	if StringName(str(_lan.call("submit_guest", intent))).is_empty():
		return {"ok": false, "reason": &"lan_unavailable", "reason_text": "Waiting for the Valley host."}
	return {"ok": false, "pending": true}


func _submit_lan_placement(request_id: StringName, item_id: StringName, target: Vector3, revision: int) -> Dictionary:
	return _submit_lan({"command": &"place", "item_id": item_id, "target": target, "inventory_revision": revision}, request_id)


func _submit_lan_order(request_id: StringName, worker_id: StringName, bin_id: StringName) -> Dictionary:
	return _submit_lan({"command": &"order", "worker_id": worker_id, "bin_id": bin_id}, request_id)


func _submit_lan_cancel(request_id: StringName, job_id: StringName) -> Dictionary:
	return _submit_lan({"command": &"cancel", "job_id": job_id}, request_id)


func _on_lan_state_packet(packet: Dictionary) -> void:
	var state: Dictionary = _lan.call("guest_snapshot")
	if state.is_empty() or _lan_replica == null:
		return
	_applying_lan_state = true
	_observing_live_lan_patch = packet.get("kind") == &"patch"
	var applied := _lan_replica.apply_state(state)
	_observing_live_lan_patch = false
	_last_hotbar_selected_slot = _local_runner.hotbar.selected_slot
	_applying_lan_state = false
	if not applied:
		return
	_lan_has_clearing_state = state.get("cells", {}).has(CLEARING_CELL)
	for cell: Vector2i in state.get("cells", {}):
		var chunk := _streamer.get_chunk(cell)
		if chunk != null:
			for record: Dictionary in world.placements_for_cell(cell):
				_show_placement(record, chunk)
				_on_bin_supplies_changed(StringName(record.object_id), world.get_bin_delivered_count(record.object_id))
	for source_id: StringName in _source_views:
		var pickup := _source_views[source_id]
		if is_instance_valid(pickup):
			pickup.apply_world_remaining_count(world.source_remaining_count(source_id, pickup.remaining_count))
	if is_instance_valid(_local_hud):
		_local_hud.set_colony_skills_snapshot(world.progression_snapshot(LOCAL_PLAYER_ID))


func _on_lan_result(request_id: StringName, result: Dictionary) -> void:
	if _resolved_pickup_requests.has(request_id):
		return
	var is_pickup_result := _pending_pickups.has(request_id)
	if is_pickup_result:
		var expected_source_id: StringName = _pending_pickups[request_id]
		_pending_pickups.erase(request_id)
		_resolved_pickup_requests[request_id] = true
		while _resolved_pickup_requests.size() > 128:
			_resolved_pickup_requests.erase(_resolved_pickup_requests.keys()[0])
		if not bool(result.get("ok", false)):
			if StringName(str(result.get("reason", ""))) == &"inventory_full":
				if is_instance_valid(_local_hud):
					_local_hud.show_pickup_rejected("Pack full")
			else:
				var reason := str(result.get("reason", "Request rejected")).replace("_", " ").capitalize()
				_show_lan_status(str(result.get("reason_text", reason)))
			return
		if bool(result.get("replayed", false)):
			return
		if StringName(str(result.get("source_id", ""))) != expected_source_id:
			push_warning("Pickup receipt source does not match its pending request.")
			return
		var item_id := StringName(str(result.get("item_id", "")))
		var accepted_count := int(result.get("accepted_count", 0))
		if not item_id.is_empty() and accepted_count > 0 and _local_runner.inventory != null:
			# A fresh host result is the commit receipt. Its patch may arrive on either
			# side, and neither a replayed receipt nor a snapshot plays another cue.
			_local_runner.inventory.item_accepted.emit(item_id, accepted_count)
			if is_instance_valid(_local_hud):
				_local_hud.show_first_steps_gear_hint_for_pickup(
					result, _local_runner.hotbar.slots.has(BRANCH_WOOD)
				)
		if result.get("award") is Dictionary:
			_on_progression_awarded(LOCAL_PLAYER_ID, result.award)
		return
	var fresh_award := not bool(result.get("replayed", false)) and result.get("award") is Dictionary
	if fresh_award:
		_on_progression_awarded(LOCAL_PLAYER_ID, result.award)
	if _placement_preview != null and _placement_preview.resolve_remote_result(request_id, result):
		return
	if _gather_controls != null and _gather_controls.resolve_remote_result(request_id, result):
		return
	if not bool(result.get("ok", false)):
		var reason := str(result.get("reason", "Request rejected")).replace("_", " ").capitalize()
		_show_lan_status(str(result.get("reason_text", reason)))
		return
	_show_lan_status("Valley updated")


func _on_guest_shortcut_user_changed(operation: StringName, slot: int, item_id: StringName) -> void:
	if _applying_lan_state:
		return
	_submit_lan({"command": &"hotbar", "operation": operation, "slot": slot, "item_id": item_id},
		_next_lookout_request_id(&"shortcut"))


func _on_guest_hotbar_selection_changed(slot: int, _item_id: StringName) -> void:
	if _applying_lan_state or slot == _last_hotbar_selected_slot:
		return
	_last_hotbar_selected_slot = slot
	_submit_lan({"command": &"hotbar", "operation": &"select", "slot": slot}, _next_lookout_request_id(&"select"))


func _normalized_lan_request_id(request_id: StringName) -> StringName:
	return StringName(String(request_id).replace("/", "-").replace(":", "-"))


func _on_lan_connection_state_changed(state: StringName, reason: StringName) -> void:
	match state:
		&"connected":
			if is_instance_valid(_local_hud):
				_local_hud.call("set_colony_network_waiting", false)
				if _guest_reconnect_surface_visible:
					_local_hud.call("hide_colony_reconnect")
			_guest_reconnect_surface_visible = false
			_show_lan_status("Connected to the Valley host")
			return
		&"reconnecting", &"connecting", &"authenticating", &"synchronizing", &"failed", &"disconnected":
			if state == &"disconnected" and reason == &"stopped":
				if is_instance_valid(_local_hud):
					_local_hud.call("set_colony_network_waiting", false)
					if _guest_reconnect_surface_visible:
						_local_hud.call("hide_colony_reconnect")
				_guest_reconnect_surface_visible = false
				return
			var message := _guest_connection_message(state, reason)
			if is_instance_valid(_local_hud):
				_local_hud.call("set_colony_network_waiting", true)
				if _guest_reconnect_surface_visible:
					_local_hud.call("update_colony_reconnect_status", message)
				else:
					_local_hud.call("show_colony_reconnect", message)
					_guest_reconnect_surface_visible = true
			_show_lan_status(message, 8.0)
			if state in [&"failed", &"disconnected"]:
				for peer_id: int in _lan_avatars.keys():
					_remove_lan_avatar(peer_id)


func _guest_connection_message(state: StringName, reason: StringName) -> String:
	if reason == &"host_private":
		if state == &"failed":
			return "The host made this Valley private. Return to the Atlas to leave."
		return "The Valley is private. Waiting for the host to open it to guests…"
	if reason == &"valley_full":
		if state == &"failed":
			return "This Valley already has a guest. Return to the Atlas to try another one."
		return "The Valley already has a guest. Waiting to reconnect…"
	if state == &"reconnecting":
		return "The Valley connection was lost. Reconnecting to the host…"
	if state in [&"connecting", &"authenticating", &"synchronizing"]:
		return "Syncing the Valley…"
	return "The Valley host is unavailable. Return to the Atlas to leave."


func _on_lan_access_mode_requested(mode: StringName) -> void:
	if not is_instance_valid(_lan) or not bool(_lan.call("set_host_mode", mode)):
		return
	_refresh_lan_details()
	_show_lan_status("Valley is now %s" % String(mode).capitalize())


func _on_lan_host_mode_changed(_mode: StringName) -> void:
	_refresh_lan_details()


func _on_lan_host_availability_changed(available: bool, _port: int, reason: StringName) -> void:
	_refresh_lan_details()
	if not available and reason == &"listener_unavailable":
		_show_lan_status("Solo play · waiting for a local network", 8.0)


func _refresh_lan_details() -> void:
	if not is_instance_valid(_lan) or not is_instance_valid(_local_hud) \
			or not _local_hud.has_method("set_colony_lan_details"):
		return
	var is_host := not _lan_guest
	var addresses: Array[String] = []
	if is_host:
		addresses = _local_lan_ipv4_addresses()
	if is_host:
		_last_published_lan_addresses.assign(addresses)
	var details := {
		"role": &"host" if is_host else &"guest",
		"mode": StringName(str(_lan.get("host_mode"))) if is_host else &"",
		"available": bool(_lan.call("is_host")) if is_host else false,
		"addresses": addresses,
	}
	_local_hud.call("set_colony_lan_details", details)


func _local_lan_ipv4_addresses() -> Array[String]:
	var addresses: Array[String] = []
	for address: String in IP.get_local_addresses():
		if "." in address and ":" not in address and not address.begins_with("127."):
			addresses.append(address)
	addresses.sort()
	return addresses


func _poll_lan_addresses() -> void:
	if _lan_guest or _lan_bridge == null or not is_instance_valid(_local_hud) \
			or not _local_hud.menu_open:
		return
	if _local_lan_ipv4_addresses() != _last_published_lan_addresses:
		_refresh_lan_details()


func _on_lan_pose(peer_id: int, pose: Transform3D, item_id: StringName = &"") -> void:
	var avatar := _lan_avatars.get(peer_id) as Node3D
	if not is_instance_valid(avatar):
		var script := load("res://features/colony/session/colony_lan_avatar.gd") as Script
		if script == null:
			return
		avatar = script.new() as Node3D
		avatar.name = "LanAvatar%d" % peer_id
		_local_runner.get_parent().add_child(avatar)
		avatar.call("configure", peer_id)
		_lan_avatars[peer_id] = avatar
	avatar.call("apply_pose", pose, item_id)


func _remove_lan_avatar(peer_id: int) -> void:
	var avatar := _lan_avatars.get(peer_id) as Node3D
	_lan_avatars.erase(peer_id)
	if is_instance_valid(avatar):
		avatar.queue_free()


func _show_lan_status(message: String, duration: float = 3.0) -> void:
	if not is_instance_valid(_lan_status):
		var layer := CanvasLayer.new()
		layer.layer = 55
		add_child(layer)
		var margin := MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		margin.add_theme_constant_override("margin_top", 14)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(margin)
		_lan_status = Label.new()
		_lan_status.name = "ColonyLanStatus"
		_lan_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lan_status.add_theme_color_override("font_color", Color("fff1d7"))
		_lan_status.add_theme_color_override("font_outline_color", Color("392434"))
		_lan_status.add_theme_constant_override("outline_size", 7)
		_lan_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(_lan_status)
	_lan_status.text = message
	_lan_status.show()
	_lan_status_time = duration
	_sync_lan_status_surface()


func _sync_lan_status_surface() -> void:
	if not is_instance_valid(_lan_status):
		return
	var journal_open := is_instance_valid(_local_hud) and _local_hud.menu_open
	var message := _lan_status.text if _lan_status_time > 0.0 else ""
	if is_instance_valid(_local_hud):
		_local_hud.set_colony_lan_status(message if journal_open else "")
	_lan_status.visible = not journal_open and not message.is_empty()
