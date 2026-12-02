class_name FirstStepsColonySession
extends Node

## Connects First Steps' loaded colony records to its streamed scene instances.

const LOCAL_PLAYER_ID := &"local_player"
const PickupItem := preload("res://features/items/scripts/pickup_item.gd")
const VIEW_CONTAINER := "PlayerPlacements"

var world: ColonyWorld
var _streamer: WorldChunkStreamer
var _rules: FirstStepsPlacementRules
var _views: Dictionary[StringName, ColonyPlacementView] = {}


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
	_streamer.chunk_activated.connect(_on_chunk_activated)
	_streamer.chunk_retiring.connect(_on_chunk_retiring)
	world.placement_committed.connect(_on_placement_committed)
	world.clock_advanced.connect(_on_clock_advanced)
	var preview := ColonyPlacementPreview.new()
	preview.name = "ColonyPlacementPreview"
	add_child(preview)
	preview.bind(runner, world, LOCAL_PLAYER_ID)
	if runner.touch_hud != null:
		runner.touch_hud.bind_placement_controls(preview.handle_touch, preview.set_menu_open, preview.cancel_active_touches)
	return true


func get_placement_view(object_id: StringName) -> ColonyPlacementView:
	return _views.get(object_id)


func _exit_tree() -> void:
	if is_instance_valid(world) and world.save_now() != OK:
		push_warning("First Steps colony save could not be written.")


func _on_chunk_activated(cell: Vector2i, chunk: Node3D) -> void:
	_restore_sources(chunk)
	for record: Dictionary in world.placements_for_cell(cell):
		_show_placement(record, chunk)


func _on_chunk_retiring(_cell: Vector2i, chunk: Node3D) -> void:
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


func _on_clock_advanced(tick: int) -> void:
	for view: ColonyPlacementView in _views.values():
		view.refresh_age(tick)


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
		_accepted_count: int, source_id: StringName, pickup: PickupItem) -> void:
	if world.record_source_remaining(LOCAL_PLAYER_ID, source_id, pickup.remaining_count) != OK:
		push_warning("First Steps retained the gather in memory for the next save attempt.")
