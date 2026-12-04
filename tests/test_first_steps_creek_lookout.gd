extends SceneTree

const VALLEY := "res://levels/first_steps/first_steps_valley.tscn"
const TITLE_SCENE_PATH := "res://ui/menu/main_menu.tscn"
const CLEARING := Vector2i.ZERO
const LOOKOUT := Vector2i(0, -1)
const PLAYER := &"local_player"
const SEED := &"seed.birch"
const PEBBLE := &"material.river_pebble"
const WOOD := &"material.branch_wood"
const SUPPLY_BIN := &"colony.supply_bin"
const FERN := &"fern"
const APPROACH: Array[Vector2] = [Vector2(11, 24), Vector2(20, 18), Vector2(26, 15), Vector2(32, 15)]
const LOWER_TRAIL: Array[Vector2] = [
	Vector2(26, 15), Vector2(24, 10), Vector2(25, -4), Vector2(27, -20),
	Vector2(28, -28), Vector2(32, -32), Vector2(37, -35), Vector2(38.9, -36.8),
]
const WESTBOUND: Array[Vector2] = [
	Vector2(37, -38), Vector2(34.4, -39.6), Vector2(30.5, -42), Vector2(26.6, -44.4),
	Vector2(24, -46), Vector2(22.5, -47.2), Vector2(22, -50),
]
const EASTBOUND: Array[Vector2] = [
	Vector2(22.5, -47.2), Vector2(24, -46), Vector2(26.6, -44.4), Vector2(30.5, -42),
	Vector2(34.4, -39.6), Vector2(37, -38), Vector2(38.9, -36.8),
]
const HIGH_TRAIL: Array[Vector2] = [Vector2(42, -35), Vector2(44, -28), Vector2(44, -20),
	Vector2(44, -10), Vector2(44, 0), Vector2(44, 10), Vector2(40, 13)]

var _save_path := ""
var _capture_dir := ""
var _passed := 0
var _failed := 0
var _sample_route := false
var _last_sample_usec := 0
var _frame_ms: Array[float] = []
var _peak_chunks := 0
var _touch := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_save_path = "user://worlds/test-lookout-%d.save" % OS.get_process_id()
	ProjectSettings.set_setting("chibi/colony/save_path_override", _save_path)
	ProjectSettings.set_setting("chibi/lan/port", 25000 + OS.get_process_id() % 20000)
	_touch = OS.get_cmdline_user_args().has("--mobile-menu")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--lookout-capture="):
			_capture_dir = argument.trim_prefix("--lookout-capture=")
	process_frame.connect(_sample_frame)
	var level := await _open_valley()
	if not _check(level != null and level.colony_session != null, "Title and Atlas launch the playable Valley"):
		await _finish()
		return
	var runner := level.get_node("ChibiRunner") as ParkourController
	var terrain := level.get_node("CreekTerrain") as Terrain3D
	_check(terrain.data.get_regions_active().size() == 4, "the Valley loads the original four resident terrain regions")
	runner.chibi_input.set_touch_mode(true)
	if OS.get_cmdline_user_args().has("--failure-probe"):
		await _run_chunk_failure_probe(level, runner)
		await _finish()
		return
	if not await _follow(level, runner, APPROACH, 0.8, "the normal trail reaches the clearing"):
		await _finish()
		return
	_check(level.get_streamed_chunk(LOOKOUT) != null,
		"runner interest prepares Creek Lookout before the clearing trail reaches its collision")
	_check(level.find_child("CheckpointArea", true, false) == null
		and runner.touch_hud.find_child("SectionRetryPrompt", true, false) == null,
		"the streamed Valley presents neither invisible checkpoints nor a Retry panel")
	var clearing := level.get_streamed_chunk(CLEARING)
	var clearing_pip := clearing.get_node_or_null("Pip") as Node3D if clearing != null else null
	var clearing_pip_visual := clearing_pip.get_node_or_null("FairyVisual") as FairyVisual \
		if clearing_pip != null else null
	var clearing_pip_home := clearing_pip.global_position if clearing_pip != null else Vector3.ZERO
	var world := level.colony_session.world
	_check(world.lookout_traveller_stage() == &"undiscovered"
		and not world.request_discover_lookout_traveller(PLAYER, &"lookout-too-far").ok,
		"Chibi cannot discover the traveller remotely from the clearing")
	var plant := world.request_placement(PLAYER, &"lookout-fixture-seed", SEED, Vector3(31.5, 0, 18.5),
		runner.inventory.revision)
	if not _check(plant.ok, "the clearing still accepts and saves a plant"):
		await _finish()
		return
	var planted_id := StringName(plant.record.object_id)

	if not await _follow(level, runner, LOWER_TRAIL, 0.48, "the lower trail reaches the east bridge approach"):
		await _finish()
		return
	var chunk := level.get_streamed_chunk(LOOKOUT)
	if not _check(chunk != null and chunk.has_node("Footbridge"), "the neighbor chunk loads before reaching bridge collision"):
		await _finish()
		return
	var first_lookout_chunk := chunk
	var bridge := chunk.get_node("Footbridge") as Node3D
	var query := PhysicsRayQueryParameters3D.create(Vector3(30.5, 8.0, -42), Vector3(30.5, -2.0, -42), 1)
	var deck := bridge.get_world_3d().direct_space_state.intersect_ray(query)
	var collider := deck.get("collider") as Node
	_check(collider != null and (collider == bridge or bridge.is_ancestor_of(collider))
		and absf((deck.position as Vector3).y - 5.225) < 0.08,
		"the bridge has a continuous walkable deck at the center above the creek")
	await _capture(runner, "bridge-approach.png", Vector3(26, 7.2, -55))
	if not await _follow(level, runner, WESTBOUND, 0.32, "Chibi walks west over the creek and reaches the oak"):
		await _finish()
		return
	var traveller := chunk.get_node_or_null("LookoutTraveller") as Node3D
	_check(traveller != null and traveller.is_visible_in_tree()
		and world.lookout_traveller_stage() == &"undiscovered",
		"the tired traveller is visible before Chibi has met them")
	await _ticks(4)
	var pip_animation := clearing_pip_visual.find_child("AnimationPlayer", true, false) as AnimationPlayer \
		if clearing_pip_visual != null else null
	_check(pip_animation != null and pip_animation.current_animation == &"fairy_runtime/hover",
		"approaching the undiscovered traveller leaves clearing Pip in its ordinary hover")
	if _touch:
		var discover := level.find_child("DiscoverLookoutTraveller", true, false) as BaseButton
		if _check(discover != null and discover.is_visible_in_tree(), "touch shows a discover action near the oak"):
			var center := discover.get_global_transform_with_canvas() * (discover.size * 0.5)
			for pressed in [true, false]:
				var touch := InputEventScreenTouch.new()
				touch.index = 5
				touch.position = center
				touch.pressed = pressed
				root.push_input(touch, true)
				await process_frame
	else:
		for pressed in [true, false]:
			var interact := InputEventKey.new()
			interact.physical_keycode = KEY_E
			interact.pressed = pressed
			root.push_input(interact, true)
			await process_frame
	_check(world.lookout_traveller_stage() == &"discovered", "the normal interaction discovers the traveller at the oak")
	_check(is_instance_valid(clearing_pip) and clearing_pip.get_parent() == clearing
		and clearing_pip.global_position.distance_to(clearing_pip_home) < 0.05,
		"the Lookout interaction leaves Pip at its clearing perch by Fern")
	var repeated := world.request_discover_lookout_traveller(PLAYER, &"lookout-repeat")
	_check(repeated.ok and world.lookout_traveller_stage() == &"discovered"
		and world.progression_snapshot(PLAYER).xp == 6,
		"repeated discovery preserves the single stage and grants no XP")
	var hud := runner.touch_hud
	hud.set_menu_open(true)
	await process_frame
	var journal_tab := hud.find_child("JournalTabButton", true, false) as Button
	if _check(journal_tab != null, "the pause journal tab is available after discovery"):
		journal_tab.pressed.emit()
		await process_frame
		var entry := hud.find_child("LookoutTravellerEntry", true, false) as Control
		var next_action := hud.find_child("LookoutTravellerNextAction", true, false) as Label
		_check(entry != null and entry.is_visible_in_tree() and next_action != null
			and "Gear shortcut" in next_action.text and "Supply Bin" in next_action.text,
			"the journal explains how to make Fern's bin on a fresh save")
	hud.set_menu_open(false)
	await process_frame
	await _capture(runner, "creek-lookout.png", Vector3(32, 4, -43))

	# Walk back over the bridge and beyond the Lookout's unload radius. The
	# clearing stays within interest while its neighbor retires.
	if not await _follow(level, runner, EASTBOUND, 0.33, "Chibi walks east over the bridge on the return route"):
		await _finish()
		return
	_check(is_instance_valid(clearing) and level.get_streamed_chunk(CLEARING) == clearing,
		"the same clearing stays ready before the turn onto the high return trail")
	if not await _follow(level, runner, HIGH_TRAIL, 0.45, "the higher bank path returns to the clearing outside Wind Overlook"):
		await _finish()
		return
	if not await _follow(level, runner, [Vector2(0, 34), Vector2(-45, 34)], 0.65,
			"the Trailhead path exits the Lookout's full interest radius"):
		await _finish()
		return
	await _ticks(18)
	_check(level.get_streamed_chunk(LOOKOUT) == null and not is_instance_valid(first_lookout_chunk)
		and level.get_streamed_chunk(CLEARING) == clearing,
		"walking out of 88 m unloads only the Lookout while the clearing remains ready")
	_check(world.lookout_traveller_stage() == &"discovered",
		"the traveller discovery remains in world state after the Lookout scene retires")

	var reentry_route: Array[Vector2] = [Vector2(0, 34)]
	reentry_route.append_array(APPROACH)
	reentry_route.append_array(LOWER_TRAIL)
	if not await _follow(level, runner, reentry_route, 0.75,
			"ordinary movement re-enters the clearing and crosses to the Lookout"):
		await _finish()
		return
	chunk = level.get_streamed_chunk(LOOKOUT)
	traveller = chunk.get_node_or_null("LookoutTraveller") as Node3D if chunk != null else null
	_check(chunk != null and chunk != first_lookout_chunk and is_instance_valid(chunk)
		and traveller != null and world.lookout_traveller_stage() == &"discovered",
		"walking back reactivates the Lookout and restores the saved discovered traveller")
	if not await _follow(level, runner, WESTBOUND, 0.33, "the second visit reaches the same oak by walking"):
		await _finish()
		return
	if not await _follow(level, runner, EASTBOUND, 0.33, "the second visit returns east across the bridge"):
		await _finish()
		return
	if not await _follow(level, runner, HIGH_TRAIL, 0.45, "the second return takes the high bank trail"):
		await _finish()
		return
	_check(level.get_streamed_chunk(CLEARING) != null and level.colony_session.get_placement_view(planted_id) != null
		and world.progression_snapshot(PLAYER).xp == 6, "returning keeps the same planted tree and Colony Craft credit")
	_check(_peak_chunks == 2, "the route visits both chunks while terrain residency stays at four regions")
	if not _frame_ms.is_empty():
		_frame_ms.sort()
		print("LOOKOUT_FRAMES samples=%d p95_ms=%.2f p99_ms=%.2f max_ms=%.2f" % [
			_frame_ms.size(), _frame_ms[int(_frame_ms.size() * 0.95)], _frame_ms[int(_frame_ms.size() * 0.99)],
			_frame_ms.back(),
		])

	var build_project := OS.get_cmdline_user_args().has("--traveller-project")
	if build_project and not await _build_traveller_project(level, runner):
		await _finish()
		return
	level = await _open_valley()
	if _check(level != null and level.colony_session != null, "the saved Valley reopens through Title and Atlas"):
		var reopened := level.colony_session.world
		var records := reopened.placements_for_cell(CLEARING)
		var expected_placements := 2 if build_project else 1
		var expected_xp := 34 if build_project else 6
		_check(records.size() == expected_placements and records[0].object_id == planted_id
			and reopened.progression_snapshot(PLAYER).xp == expected_xp,
			"the planted ID and credit survive the lookout route and save reopen")
		var expected_stage := &"resting" if build_project else &"discovered"
		_check(reopened.lookout_traveller_stage() == expected_stage,
			"the traveller stage survives save reopen")
		if build_project:
			var reopened_runner := level.get_node("ChibiRunner") as ParkourController
			reopened_runner.reset_for_respawn(Vector3(22.0, 5.42, -50.0))
			if _check(await level.ensure_streamed_cell_ready(LOOKOUT), "the built site streams again after reopening"):
				var reopened_chunk := level.get_streamed_chunk(LOOKOUT)
				var bench := reopened_chunk.get_node_or_null("Bench") as Node3D
				var resting_traveller := reopened_chunk.get_node_or_null("LookoutTraveller") as Node3D
				_check(bench != null and bench.is_visible_in_tree() and resting_traveller != null
					and resting_traveller.global_position.distance_to(bench.global_position) < 0.7,
					"the saved bench and seated traveller are reconstructed at the oak")
	await _finish()


func _run_chunk_failure_probe(level: FirstStepsValleyController, runner: ParkourController) -> void:
	var streamer := level.get("_chunk_streamer") as WorldChunkStreamer
	if not _check(streamer != null, "normal Valley launch creates the production chunk streamer"):
		return
	if not _check(level.get_streamed_chunk(LOOKOUT) == null,
			"the Lookout is outside runner interest at the Valley Trailhead"):
		return
	var paths: Dictionary = streamer.get("_scene_paths")
	var real_path := String(paths.get(LOOKOUT, ""))
	if not _check(real_path.begins_with("res://"), "the production Lookout resource path is available"):
		return
	paths[LOOKOUT] = "res://tests/fixtures/chunk_streaming/missing_lookout_for_probe.tscn"
	streamer.set("_scene_paths", paths)
	var unavailable_observations: Array[bool] = []
	var failure_callback: Callable = func(cell: Vector2i, _reason: String) -> void:
		if cell == LOOKOUT:
			unavailable_observations.append(streamer.is_chunk_unavailable(cell))
	streamer.chunk_failed.connect(failure_callback)
	var first_interest_approach: Array[Vector2] = [Vector2(11, 24)]
	if not await _follow(level, runner, first_interest_approach, 0.8,
			"normal Trailhead movement enters Lookout runner interest"):
		return
	for _frame in 120:
		if not unavailable_observations.is_empty():
			break
		await process_frame
	_check(not unavailable_observations.is_empty() and unavailable_observations[0],
		"a confirmed missing scene path fails promptly as unavailable")
	_check(runner.is_physics_processing() and runner.is_on_floor()
		and level.find_child("CheckpointArea", true, false) == null,
		"the failed neighbor leaves the player grounded and does not add a recovery trigger")
	var hud := runner.touch_hud
	var alert := hud.find_child("ChunkUnavailableAlert", true, false) as Control
	_check(alert != null and alert.is_visible_in_tree(),
		"the HUD shows a short non-modal alert for confirmed missing content")
	if alert != null:
		print("CHUNK_ALERT_SIZE=%s" % str(alert.get_global_rect().size))
	_check(alert != null and alert.get_global_rect().size.y <= 100.0,
		"the two-line streaming alert stays compact on the HUD")
	hud.show_colony_award({
		"amount": 3,
		"activity_label": "Gathering",
		"snapshot": {"skill_name": "Colony Craft", "level": 1, "xp": 6,
			"next_threshold": 20, "unlock_name": "Trail Bench"},
	})
	await process_frame
	var award_card := hud.find_child("ColonyXPAwardCard", true, false) as Control
	_check(alert != null and award_card != null and alert.is_visible_in_tree()
		and award_card.is_visible_in_tree()
		and not alert.get_global_rect().intersects(award_card.get_global_rect()),
		"the missing-trail alert stacks cleanly with the colony XP award")
	var movement_start := runner.global_position
	runner.chibi_input.set_touch_move(Vector2(0.0, 0.8))
	await _ticks(45)
	runner.chibi_input.set_touch_move(Vector2.ZERO)
	_check(Vector2(runner.global_position.x - movement_start.x,
		runner.global_position.z - movement_start.z).length() > 0.6 and runner.is_on_floor(),
		"nearby touch locomotion remains available while the Lookout is missing")
	_check(level.get_streamed_chunk(CLEARING) != null,
		"the source clearing remains resident while the missing neighbor is unavailable")
	var remaining_approach: Array[Vector2] = APPROACH.slice(1)
	remaining_approach.append_array(LOWER_TRAIL)
	if not await _follow(level, runner, remaining_approach, 0.75,
			"ordinary movement continues from the clearing to the Lookout despite missing content"):
		return
	var safe_spawn := level.get_node("SafeSpawn") as Marker3D
	var persistent_world := level.colony_session.world
	var fall_position := runner.global_position
	fall_position.y = level.fall_limit_y + 0.35
	runner.global_position = fall_position
	runner.velocity = Vector3(0.0, -6.0, 0.0)
	var fell_to_trailhead := false
	for _frame in 180:
		await physics_frame
		if runner.global_position.distance_to(safe_spawn.global_position) < 1.0 and runner.is_on_floor():
			fell_to_trailhead = true
			break
	_check(fell_to_trailhead and level.colony_session.world == persistent_world
			and runner.is_physics_processing(),
		"a real fall recovers at Trailhead without replacing the active colony session")
	var controls_start := runner.global_position
	runner.chibi_input.set_touch_move(Vector2(0.0, -1.0))
	await _ticks(36)
	runner.chibi_input.set_touch_move(Vector2.ZERO)
	_check(Vector2(runner.global_position.x - controls_start.x,
		runner.global_position.z - controls_start.z).length() > 0.6 and runner.is_on_floor(),
		"touch controls continue to move Chibi after fall recovery")

	if not await _follow(level, runner, [Vector2(-30, 34), Vector2(-60, 34)], 0.9,
			"walking beyond the clearing and Lookout unload radii releases both scenes"):
		return
	await _ticks(18)
	_check(level.get_streamed_chunk(CLEARING) == null and level.get_streamed_chunk(LOOKOUT) == null
		and not streamer.has_chunk_failed(LOOKOUT),
		"leaving the 88 m radius releases the failed request so repaired content can be requested again")

	var lookout_activations: Array[Node3D] = []
	var activation_callback: Callable = func(cell: Vector2i, chunk: Node3D) -> void:
		if cell == LOOKOUT:
			lookout_activations.append(chunk)
	streamer.chunk_activated.connect(activation_callback)
	paths[LOOKOUT] = real_path
	streamer.set("_scene_paths", paths)
	var reentry_route: Array[Vector2] = [Vector2(0, 34)]
	reentry_route.append_array(APPROACH)
	reentry_route.append_array(LOWER_TRAIL)
	var recovered := await _follow(level, runner, reentry_route, 0.75,
		"ordinary movement requests the restored Lookout after leaving its interest radius")
	var recovered_chunk := level.get_streamed_chunk(LOOKOUT)
	await _ticks(6)
	_check(recovered and runner.is_on_floor() and runner.get_active_water() == null,
		"the restored path streams in before Chibi reaches the Lookout's collision")
	_check(level.get_streamed_chunk(CLEARING) != null,
		"the recovered Lookout and source clearing can coexist within runner interest")
	_check(lookout_activations.size() == 1 and is_instance_valid(recovered_chunk)
		and level.get_streamed_chunk(LOOKOUT) == recovered_chunk,
		"the repaired resource activates one chunk through normal runner interest")
	if streamer.chunk_failed.is_connected(failure_callback):
		streamer.chunk_failed.disconnect(failure_callback)
	if streamer.chunk_activated.is_connected(activation_callback):
		streamer.chunk_activated.disconnect(activation_callback)


func _build_traveller_project(level: FirstStepsValleyController, runner: ParkourController) -> bool:
	var world := level.colony_session.world
	runner.reset_for_respawn(Vector3(33.65, 4.68, 17.3))
	await _ticks(12)
	runner.chibi_input.trigger_touch_pickup()
	await _ticks(6)
	if not _check(runner.inventory.get_quantity(WOOD) == 6, "the clearing pickup supplies wood for the bin"):
		return false
	_check("Assign Branch Wood" in await _journal_hint(runner), "the journal updates after gathering the wood")
	runner.hotbar.assign(0, WOOD)
	runner.reset_for_respawn(Vector3(34.25, 4.79, 15.5))
	runner.global_rotation.y = PI
	runner.camera_ctrl.yaw = PI
	runner.camera_ctrl.reset_after_teleport()
	await _ticks(16)
	await _project_action(level, KEY_F, "PlantButton")
	await _ticks(12)
	var bin_id := &""
	for placement: Dictionary in world.placements_for_cell(CLEARING):
		if placement.definition_id == SUPPLY_BIN:
			bin_id = StringName(placement.object_id)
			break
	if not _check(not bin_id.is_empty() and world.progression_snapshot(PLAYER).xp == 20,
		"the normal Build input places the Supply Bin and unlocks the Trail Bench"):
		return false
	runner.hotbar.select(1)
	_check("Ask Fern" in await _journal_hint(runner), "the journal points to Fern after the bin is built")
	runner.reset_for_respawn(Vector3(37.1, 5.43, 17.6))
	await _ticks(14)
	await _project_action(level, KEY_H, "FernOrderButton")
	await _ticks(4)
	if not _check(not world.gather_job_for_worker(FERN).is_empty(), "the normal Fern action accepts the wood order"):
		return false
	_check("on the job" in await _journal_hint(runner), "the journal shows that Fern is delivering the wood")
	var delivery_deadline := Time.get_ticks_msec() + 32_000
	while world.get_bin_delivered_count(bin_id) == 0 and Time.get_ticks_msec() < delivery_deadline:
		await physics_frame
	if not _check(world.get_bin_delivered_count(bin_id) == 3, "Fern's ordinary job delivers three wood into the bin"):
		return false
	_check("Take one Branch Wood" in await _journal_hint(runner), "the journal points to the bin after delivery")
	runner.reset_for_respawn(Vector3(34.25, 5.0, 18.0))
	await _ticks(14)
	var wood_before := runner.inventory.get_quantity(WOOD)
	await _project_action(level, KEY_E, "FernWithdrawButton")
	await _ticks(4)
	if not _check(runner.inventory.get_quantity(WOOD) == wood_before + 1
		and world.get_bin_delivered_count(bin_id) == 2, "the normal Take Wood input transfers one item to Chibi"):
		return false
	_check("2 more River Pebbles" in await _journal_hint(runner), "the journal counts the missing pebbles after withdrawal")
	runner.reset_for_respawn(Vector3(32.4, 4.53, 16.0))
	await _ticks(12)
	runner.chibi_input.trigger_touch_pickup()
	await _ticks(6)
	if not _check(runner.inventory.get_quantity(PEBBLE) == 3, "the clearing pickup supplies the bench pebbles"):
		return false
	_check("Return to the oak" in await _journal_hint(runner), "the journal points back to the oak when the recipe is ready")
	if not await _follow(level, runner, LOWER_TRAIL, 0.48, "Chibi takes the lower trail back to the Lookout") \
		or not await _follow(level, runner, WESTBOUND, 0.32, "the bridge brings Chibi back to the oak for the build"):
		return false
	await _ticks(14)
	var bench := level.get_streamed_chunk(LOOKOUT).get_node_or_null("Bench") as Node3D
	if not _check(bench != null and not bench.is_visible_in_tree(), "the authored oak bench stays hidden before building"):
		return false
	var traveller := level.get_streamed_chunk(LOOKOUT).get_node("LookoutTraveller") as Node3D
	var waiting_position := traveller.global_position
	var pebble_before := runner.inventory.get_quantity(PEBBLE)
	await _project_action(level, KEY_E, "BuildLookoutBench")
	_check(world.lookout_traveller_stage() == &"resting" and bench.is_visible_in_tree()
		and runner.inventory.get_quantity(WOOD) == wood_before
		and runner.inventory.get_quantity(PEBBLE) == pebble_before - 2
		and world.progression_snapshot(PLAYER).xp == 34,
		"the normal Build Bench action spends the recipe once and records the resting stage")
	_check(traveller.global_position.distance_to(waiting_position) < 0.7,
		"the live traveller begins the ending at the waiting spot")
	await create_timer(2.5).timeout
	if not _check(traveller.global_position.distance_to(bench.global_position) < 0.7,
			"the traveller finishes the ending on the bench"):
		return false
	await _capture(runner, "traveller-at-rest.png", bench.global_position)
	await _ticks(18)
	return _check(world.lookout_traveller_stage() == &"resting"
		and traveller.global_position.distance_to(bench.global_position) < 0.7,
		"the resting traveller stays seated after the ending completes")


func _journal_hint(runner: ParkourController) -> String:
	var hud := runner.touch_hud
	hud.set_menu_open(true)
	await process_frame
	var tab := hud.find_child("JournalTabButton", true, false) as Button
	if tab != null:
		tab.pressed.emit()
		await process_frame
	var next_action := hud.find_child("LookoutTravellerNextAction", true, false) as Label
	var hint := next_action.text if next_action != null and next_action.is_visible_in_tree() else ""
	hud.set_menu_open(false)
	await process_frame
	return hint


func _project_action(level: FirstStepsValleyController, key: Key, button_name: String) -> void:
	if _touch:
		var control := level.find_child(button_name, true, false) as BaseButton
		if not _check(control != null and control.is_visible_in_tree() and not control.disabled,
				button_name + " is available on touch"):
			return
		var point := control.get_global_transform_with_canvas() * (control.size * 0.5)
		for pressed in [true, false]:
			var touch := InputEventScreenTouch.new()
			touch.position = point
			touch.index = 5
			touch.pressed = pressed
			root.push_input(touch, true)
			await process_frame
	else:
		for pressed in [true, false]:
			var event := InputEventKey.new()
			event.keycode = key
			event.physical_keycode = key
			event.pressed = pressed
			root.push_input(event, true)
			await process_frame


func _open_valley() -> FirstStepsValleyController:
	if change_scene_to_file(TITLE_SCENE_PATH) != OK:
		return null
	await scene_changed
	var controls := current_scene.get_node_or_null("ArtworkCanvas/TitleControls")
	if controls == null:
		return null
	controls.emit_signal("play_requested")
	await create_timer(0.8).timeout
	var launch := current_scene.get_node_or_null("AtlasPreview/DesignCanvas/Postcard/LaunchButton") as BaseButton
	if launch == null or launch.disabled:
		return null
	launch.pressed.emit()
	var deadline := Time.get_ticks_msec() + 15_000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == VALLEY \
				and root.get_node_or_null("AtlasCloudTransition") == null:
			return current_scene as FirstStepsValleyController
	return null


func _follow(level: FirstStepsValleyController, runner: ParkourController, route: Array[Vector2],
		tolerance: float, description: String) -> bool:
	_sample_route = true
	_last_sample_usec = 0
	for target: Vector2 in route:
		if not await _walk_to(level, runner, target, tolerance):
			_sample_route = false
			return _check(false, "%s (target %s, actual %s)" % [description, target, runner.global_position])
	_sample_route = false
	return _check(true, description)


func _walk_to(level: FirstStepsValleyController, runner: ParkourController, target: Vector2, tolerance: float) -> bool:
	var airborne := 0
	for frame in range(1300):
		var delta := target - Vector2(runner.global_position.x, runner.global_position.z)
		_peak_chunks = maxi(_peak_chunks, level.get_streamed_chunk_cells().size())
		if delta.length() < tolerance:
			runner.chibi_input.set_touch_move(Vector2.ZERO)
			await _ticks(4)
			return runner.is_on_floor() and runner.get_active_water() == null
		airborne = 0 if runner.is_on_floor() else airborne + 1
		if airborne > 12 or runner.get_active_water() != null or paused:
			break
		var direction := Vector3(delta.x, 0.0, delta.y).normalized()
		var facing := atan2(-direction.x, -direction.z)
		runner.camera_ctrl.yaw = lerp_angle(runner.camera_ctrl.yaw, facing, 0.08)
		var basis := Basis(Vector3.UP, runner.camera_ctrl.yaw)
		var speed := 1.0 if delta.length() > 1.2 else 0.62
		runner.chibi_input.set_touch_move(Vector2(direction.dot(basis.x), direction.dot(basis.z)) * speed)
		await physics_frame
	runner.chibi_input.set_touch_move(Vector2.ZERO)
	return false


func _ticks(count: int) -> void:
	for frame in range(count):
		await physics_frame


func _sample_frame() -> void:
	if not _sample_route:
		return
	var now := Time.get_ticks_usec()
	if _last_sample_usec > 0:
		_frame_ms.append(float(now - _last_sample_usec) / 1000.0)
	_last_sample_usec = now


func _capture(runner: ParkourController, filename: String, target: Vector3) -> void:
	if _capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	var delta := target - runner.global_position
	runner.camera_ctrl.yaw = atan2(-delta.x, -delta.z)
	runner.camera_ctrl.pitch = -0.22
	await _ticks(20)
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	_check(root.get_texture().get_image().save_png(_capture_dir.path_join(filename)) == OK, "captured " + filename)


func _check(condition: bool, description: String) -> bool:
	if condition:
		_passed += 1
		print("PASS: ", description)
	else:
		_failed += 1
		printerr("FAIL: ", description)
	return condition


func _finish() -> void:
	if current_scene != null:
		unload_current_scene()
	await process_frame
	await process_frame
	for suffix in ["", ".pending", ".previous"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	print("FIRST_STEPS_LOOKOUT: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
