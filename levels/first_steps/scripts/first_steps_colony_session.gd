class_name FirstStepsColonySession
extends Node

## Connects First Steps' loaded colony records to its streamed scene instances.

const LOCAL_PLAYER_ID := &"local_player"
const PickupItem := preload("res://features/items/scripts/pickup_item.gd")
const PIP_FOLLOWER := preload("res://features/fairies/pip_follower.tscn")
const VIEW_CONTAINER := "PlayerPlacements"
const CLEARING_CELL := Vector2i.ZERO
const WORKER_ID := &"fern"
const WORKER_HOME := Vector3(38.0, 6.22, 17.6)
const WORKER_PATCH := Vector3(34.0, 5.54, 20.5)

var world: ColonyWorld
var _streamer: WorldChunkStreamer
var _rules: FirstStepsPlacementRules
var _views: Dictionary[StringName, ColonyPlacementView] = {}
var _placement_preview: ColonyPlacementPreview
var _gather_controls: FirstStepsGatherControls
var _worker_view: FairyGatherWorkerView
var _local_hud: TouchControlsHUD


func configure(
		runner: ParkourController, terrain: Terrain3D, water: WaterBody3D,
		streamer: WorldChunkStreamer, save_path: String) -> bool:
	_streamer = streamer
	_rules = FirstStepsPlacementRules.new(terrain, water, streamer)
	world = ColonyWorld.new()
	world.name = "ColonyWorld"
	add_child(world)
	if not world.configure(ColonySaveStore.new(save_path), _rules.validate) \
			or not world.register_actor(LOCAL_PLAYER_ID, runner.inventory, runner, runner.hotbar):
		world.queue_free()
		world = null
		return false
	var pip := PIP_FOLLOWER.instantiate() as PipFollower
	add_child(pip)
	pip.bind(runner)
	_streamer.chunk_activated.connect(_on_chunk_activated)
	_streamer.chunk_retiring.connect(_on_chunk_retiring)
	world.placement_committed.connect(_on_placement_committed)
	world.clock_advanced.connect(_on_clock_advanced)
	_placement_preview = ColonyPlacementPreview.new()
	_placement_preview.name = "ColonyPlacementPreview"
	add_child(_placement_preview)
	_placement_preview.bind(runner, world, LOCAL_PLAYER_ID)
	if world.configure_gather_worker(WORKER_ID, WORKER_HOME, WORKER_PATCH, 3, 6):
		_gather_controls = FirstStepsGatherControls.new()
		_gather_controls.name = "FernGatherControls"
		add_child(_gather_controls)
		_gather_controls.configure(runner, world, LOCAL_PLAYER_ID, WORKER_ID, WORKER_HOME)
		world.gather_order_updated.connect(_on_gather_order_updated)
		world.bin_supplies_changed.connect(_on_bin_supplies_changed)
	_local_hud = runner.touch_hud
	if _local_hud != null:
		_local_hud.bind_placement_controls(_route_world_touch, _set_world_menu_open, _cancel_world_touches)
		_local_hud.set_colony_skills_snapshot(world.progression_snapshot(LOCAL_PLAYER_ID))
		world.progression_awarded.connect(_on_progression_awarded)
	return true


func get_placement_view(object_id: StringName) -> ColonyPlacementView:
	return _views.get(object_id)


func _on_progression_awarded(actor_id: StringName, award: Dictionary) -> void:
	if actor_id == LOCAL_PLAYER_ID and is_instance_valid(_local_hud):
		_local_hud.show_colony_award(award)


func _route_world_touch(event: InputEvent) -> bool:
	if _gather_controls != null and _gather_controls.handle_touch(event):
		return true
	return _placement_preview != null and _placement_preview.handle_touch(event)


func _set_world_menu_open(open: bool) -> void:
	if _placement_preview != null:
		_placement_preview.set_menu_open(open)
	if _gather_controls != null:
		_gather_controls.set_menu_open(open)


func _cancel_world_touches() -> void:
	if _placement_preview != null:
		_placement_preview.cancel_active_touches()
	if _gather_controls != null:
		_gather_controls.cancel_active_touches()


func _exit_tree() -> void:
	if is_instance_valid(world) and world.save_now() != OK:
		push_warning("First Steps colony save could not be written.")


func _on_chunk_activated(cell: Vector2i, chunk: Node3D) -> void:
	_restore_sources(chunk)
	for record: Dictionary in world.placements_for_cell(cell):
		_show_placement(record, chunk)
	if cell == CLEARING_CELL and _gather_controls != null:
		_worker_view = FairyGatherWorkerView.new()
		_worker_view.name = "Fern"
		_worker_view.configure(WORKER_HOME)
		chunk.add_child(_worker_view)
		_worker_view.apply_order(world.gather_job_for_worker(WORKER_ID), world.world_clock_tick, false)


func _on_chunk_retiring(cell: Vector2i, chunk: Node3D) -> void:
	if cell == CLEARING_CELL:
		_worker_view = null
	var container := chunk.get_node_or_null(VIEW_CONTAINER)
	if container == null:
		return
	for view: ColonyPlacementView in container.get_children():
		_views.erase(view.object_id)


func _on_placement_committed(record: Dictionary) -> void:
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
	_views[object_id] = view
	_on_bin_supplies_changed(object_id, world.get_bin_delivered_count(object_id))


func _on_bin_supplies_changed(object_id: StringName, count: int) -> void:
	var view := get_placement_view(object_id)
	if view == null:
		return
	var counter := view.get_child(0) as SupplyBinCounter
	if counter != null:
		counter.set_wood_count(count)


func _on_gather_order_updated(record: Dictionary) -> void:
	if is_instance_valid(_worker_view) and record.get("worker_id", &"") == WORKER_ID:
		_worker_view.apply_order(record, world.world_clock_tick)


func _on_clock_advanced(tick: int) -> void:
	for view: ColonyPlacementView in _views.values():
		view.refresh_age(tick)
	if is_instance_valid(_worker_view):
		_worker_view.apply_order(world.gather_job_for_worker(WORKER_ID), tick, false)


func _restore_sources(chunk: Node3D) -> void:
	for node in get_tree().get_nodes_in_group(PickupItem.GROUP):
		var pickup := node as PickupItem
		if pickup == null or pickup.source_id.is_empty() or not chunk.is_ancestor_of(pickup):
			continue
		var remaining := world.source_remaining_count(pickup.source_id, pickup.remaining_count)
		pickup.restore_remaining_count(remaining)
		if pickup.remaining_count == 0:
			pickup.queue_free()
			continue
		pickup.picked_up.connect(_on_pickup_accepted.bind(pickup))


func _on_pickup_accepted(_picker: PhysicsBody3D, _item_id: StringName,
		accepted_count: int, source_id: StringName, pickup: PickupItem) -> void:
	if world.record_source_remaining(LOCAL_PLAYER_ID, source_id, pickup.remaining_count, accepted_count) != OK:
		push_warning("First Steps retained the gather in memory for the next save attempt.")
