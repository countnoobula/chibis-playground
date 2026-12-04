extends SceneTree

const VALLEY := "res://levels/first_steps/first_steps_valley.tscn"
const TITLE_SCENE_PATH := "res://ui/menu/main_menu.tscn"
const OVERRIDE := "chibi/colony/save_path_override"
const ACTOR := &"local_player"
const PEBBLE := &"material.river_pebble"
const WOOD := &"material.branch_wood"
const SEED := &"seed.birch"
const BENCH := &"colony.trail_bench"
const BIN := &"colony.supply_bin"
const FERN := &"fern"
const CLEARING_CELL := Vector2i.ZERO
const RETREAT: Array[Vector2] = [Vector2(20, 18), Vector2(11, 24), Vector2(0, 34), Vector2(-60, 34)]
const RETURN_TO_CLEARING: Array[Vector2] = [Vector2(-30, 34), Vector2(0, 34),
	Vector2(11, 24), Vector2(20, 18), Vector2(26, 15), Vector2(32, 15)]

var _capture_dir := ""
var _save_path := ""
var _touch := false
var _gamepad := false
var _full_loop := false
var _passes := 0
var _fails := 0
var _awards: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_save_path = "user://worlds/test-craft-%d.save" % OS.get_process_id()
	ProjectSettings.set_setting(OVERRIDE, _save_path)
	ProjectSettings.set_setting("chibi/lan/port", 25000 + OS.get_process_id() % 20000)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--skills-capture="):
			_capture_dir = argument.trim_prefix("--skills-capture=")
		_touch = _touch or argument == "--mobile-menu"
		_gamepad = _gamepad or argument == "--gamepad-skills"
		_full_loop = _full_loop or argument == "--full-colony-loop"
	var level := await _open_valley()
	if not _expect(level != null and level.colony_session != null, "Title and Atlas open the First Steps skill route"):
		await _finish()
		return
	var world := level.colony_session.world
	world.set_process(false)
	world.progression_awarded.connect(_on_award)
	var runner := level.get_node("ChibiRunner") as ParkourController
	_expect(await level.ensure_streamed_cell_ready(Vector2i.ZERO), "the clearing is ready before work")
	var clearing := level.get_streamed_chunk(CLEARING_CELL)
	var pip := _pip_in_chunk(clearing)
	_expect(pip != null and _count_pips(clearing) == 1,
		"the loaded clearing owns one independent Pip NPC")
	var pip_home := pip.global_position if pip != null else Vector3.ZERO
	_expect(world.progression_snapshot(ACTOR).xp == 0, "an isolated player opens at zero XP")

	await _position(runner, Vector3(32.4, 4.53, 16.0), PI)
	runner.chibi_input.trigger_touch_pickup()
	await _ticks(6)
	_expect(runner.inventory.get_quantity(PEBBLE) == 3 and _award_totals() == [4],
		"one accepted pebble gather displays exactly four XP")
	if _full_loop:
		var carry := runner.find_child("ChibiCarryPresenter", true, false) as ChibiCarryPresenter
		_expect(carry != null and is_instance_valid(carry.acknowledgement_root), "the accepted pickup lifts an item over Chibi")
	var notification := runner.touch_hud.find_child("ColonyXPNotification", true, false) as Control
	_expect(notification != null and notification.is_visible_in_tree(), "the earned XP card appears in gameplay")
	var xp_card := notification.find_child("ColonyXPAwardCard", true, false) as Control if notification != null else null
	_expect(xp_card != null and xp_card.size.y < 130.0, "the initial gather card stays in its compact HUD bounds")
	var skills_hint := notification.find_child("SkillsShortcutHint", true, false) as Label if notification != null else null
	_expect(skills_hint != null and skills_hint.text == ("Tap to open Skills" if _touch else "Press K to open Skills"),
		"the XP card shows the active input shortcut for Skills")
	if notification != null:
		var award_rect := notification.get_global_rect()
		_expect(not award_rect.intersects(runner.touch_hud._hotbar_hud.get_global_rect()),
			"the XP card stays clear of all six hotbar slots")
		var clear_of_touch_controls := true
		for circle: Control in runner.touch_hud._circles.values():
			if circle.is_visible_in_tree() and award_rect.intersects(circle.get_global_rect()):
				clear_of_touch_controls = false
		_expect(clear_of_touch_controls, "the XP card stays clear of touch controls")
	_expect(runner.touch_hud.find_child("SectionRetryPrompt", true, false) == null
		and runner.touch_hud.find_child("CheckpointPanel", true, false) == null
		and runner.touch_hud.find_child("RetryButton", true, false) == null,
		"the desktop or touch HUD presents the XP card without a section Retry panel")
	await _capture("gather-xp.png")
	_key(KEY_K)
	var skills_page_visible := await _wait_for_skills_page(runner.touch_hud)
	var skills_book := runner.touch_hud.find_child("SkillsBookCard", true, false) as Control
	_expect(runner.touch_hud.menu_open and skills_page_visible and skills_book != null and skills_book.is_visible_in_tree(),
		"the K shortcut opens the same Skills journal page as the XP card hint")
	runner.touch_hud.set_menu_open(false)
	if _touch and notification != null:
		var award_point := notification.get_global_rect().get_center()
		var movement_point := runner.touch_hud._bounds.position + Vector2(120.0, runner.touch_hud._bounds.size.y - 120.0)
		_screen_touch(1, movement_point, true)
		_screen_touch(1, award_point, false)
		_expect(not runner.touch_hud.menu_open, "a touch that starts elsewhere cannot open Skills on release over the XP card")
		_screen_touch(2, award_point, true)
		runner.touch_hud._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		_screen_touch(2, award_point, false)
		_expect(not runner.touch_hud.menu_open and runner.touch_hud._owners.is_empty(),
			"an interrupted card touch clears ownership without opening Skills")
		_screen_touch(3, award_point, true)
		runner.touch_hud._colony_award._timer.stop()
		runner.touch_hud._colony_award._on_timeout()
		_screen_touch(3, award_point, false)
		_expect(not runner.touch_hud.menu_open and runner.touch_hud._owners.is_empty(),
			"a card touch releases cleanly after its notice expires")
		runner.touch_hud.show_colony_award(_awards.front())
		award_point = notification.get_global_rect().get_center()
		_screen_touch(4, movement_point, true)
		_screen_touch(5, award_point, true)
		_expect(runner.touch_hud._owners.has(4) and runner.touch_hud._owners.has(5),
			"a second finger can tap the XP card while movement remains owned normally")
		_screen_touch(5, award_point, false)
		var tap_skills_page_visible := await _wait_for_skills_page(runner.touch_hud)
		_expect(runner.touch_hud.menu_open and tap_skills_page_visible and runner.touch_hud._owners.is_empty(),
			"releasing inside the XP card opens Skills and clears other held touches")
		runner.touch_hud.set_menu_open(false)
		_screen_touch(4, movement_point, false)

	await _position(runner, Vector3(33.65, 4.68, 17.3), PI)
	runner.chibi_input.trigger_touch_pickup()
	await _ticks(6)
	_expect(runner.inventory.get_quantity(WOOD) == 6 and _award_totals() == [4, 4],
		"a later unique wood gather gives a second four XP")
	await _position(runner, Vector3(34.0, 4.70, 14.25), 0.0)
	var bench_target := Vector3(34.0, 0.0, 11.0)
	var unavailable := world.request_placement(ACTOR, &"locked-bench", PEBBLE, bench_target, runner.inventory.revision)
	_expect(not unavailable.ok and world.progression_snapshot(ACTOR).xp == 8
		and not world.progression_snapshot(ACTOR).unlocked,
		"supporting materials alone cannot place the still-locked bench or earn more XP")
	var placement_preview := level.find_child("ColonyPlacementPreview", true, false) as ColonyPlacementPreview
	var placement_action := level.find_child("PlantButton", true, false) as Button
	var placement_ghost := placement_preview.find_child("PlacementGhost", true, false) as Node3D if placement_preview != null else null
	var carry_view := runner.find_child("ChibiCarryPresenter", true, false) as ChibiCarryPresenter
	runner.hotbar.assign(0, PEBBLE)
	runner.hotbar.select(0)
	await _ticks(60)
	_expect(placement_preview != null and placement_preview._selected_item_id == PEBBLE
		and not placement_preview._preview_enabled and placement_ghost != null and not placement_ghost.visible
		and placement_action != null and not placement_action.is_visible_in_tree(),
		"the selected locked River Pebble keeps its inventory item but shows no placement card, ghost, or action")
	_expect(carry_view != null and carry_view.selected_item_id == PEBBLE
		and carry_view.selected_root != null and carry_view.selected_root.visible,
		"the locked Trail Bench item still lifts the selected River Pebble overhead")
	var placements_before_locked_input := world.placements_for_cell(CLEARING_CELL).size()
	_key(KEY_F)
	await _ticks(2)
	_expect(runner.inventory.get_quantity(PEBBLE) == 3
		and world.placements_for_cell(CLEARING_CELL).size() == placements_before_locked_input,
		"pressing the desktop placement key while locked cannot place or spend the carried Pebbles")
	if is_instance_valid(runner.touch_hud._expression_picker) and runner.touch_hud._expression_picker.is_open():
		_key(KEY_F)
		await _ticks(2)
	var replica_world := ColonyWorld.new()
	replica_world.name = "UnlockedProgressionSnapshotFixture"
	root.add_child(replica_world)
	var player_snapshot := world.private_player_snapshot(ACTOR)
	var snapshot_progression: Dictionary = player_snapshot.progression.duplicate(true)
	var unlocked_ids: Array = snapshot_progression.get("unlocked_ids", []).duplicate()
	if not unlocked_ids.has(BENCH):
		unlocked_ids.append(BENCH)
	snapshot_progression["unlocked_ids"] = unlocked_ids
	player_snapshot["progression"] = snapshot_progression
	var replica_configured := replica_world.configure_readonly_replica(
		ACTOR, runner.inventory, runner, runner.hotbar, world.placement_validator
	)
	var replica_applied := replica_world.apply_readonly_replica_state({
		"tick": world.world_clock_tick,
		"cells": {},
		"player": player_snapshot,
		"lookout_bench": world.lookout_bench_snapshot(),
		"lookout_traveller_stage": world.lookout_traveller_stage(),
	}) if replica_configured else false
	if placement_preview != null:
		placement_preview.world = replica_world
	await _ticks(30)
	_expect(replica_applied and runner.hotbar.selected_item_id == PEBBLE
		and placement_preview != null and placement_preview._preview_enabled
		and placement_action != null and placement_action.is_visible_in_tree()
		and placement_action.text == "Build",
		"a host progression snapshot unlocks the preview and Build action without changing the selected Pebble")
	if placement_preview != null:
		placement_preview.world = world
		placement_preview._refresh_selection(true)
	replica_world.queue_free()

	_expect(runner.inventory.try_remove(SEED, 2) == 2 and runner.inventory.get_quantity(SEED) == 1,
		"the one-seed preview case keeps a single valid selected seed")
	runner.hotbar.assign(0, SEED)
	await _position(runner, Vector3(31.5, 4.35, 15.25), PI)
	_confirm(level)
	await _ticks(12)
	_expect(_award_totals() == [4, 4, 6] and world.progression_snapshot(ACTOR).xp == 14,
		"a successful planting grants six XP")
	_expect(placement_preview != null and placement_preview._feedback_timer > 1.0
		and placement_preview._status.text == "Sapling planted · 0 seeds left"
		and placement_preview._hud_root.visible and placement_preview._status_card.visible
		and placement_action != null and not placement_action.is_visible_in_tree()
		and placement_ghost != null and not placement_ghost.visible,
		"the final selected seed places cleanly and keeps its zero-seed confirmation visible")

	runner.hotbar.assign(0, WOOD)
	await _position(runner, Vector3(34.25, 4.79, 15.5), PI)
	_confirm(level)
	await _ticks(12)
	var leveled := world.progression_snapshot(ACTOR)
	if not _expect(_award_totals() == [4, 4, 6, 10] and leveled.xp == 24 and leveled.level == 2 and leveled.unlocked,
			"building the supply bin awards ten XP and immediately unlocks the Trail Bench at level two"):
		await _finish()
		return
	_expect(_awards.back().leveled_up and _awards.back().unlocked,
		"the threshold completion flags both level-up and first unlock")
	var unlock_notice := runner.touch_hud._colony_award
	_expect(unlock_notice._amount == 10 and unlock_notice._unlocked
		and unlock_notice._detail.text == "Trail Bench unlocked"
		and unlock_notice._hint.text == ("Tap to open Skills" if _touch else "Press K to open Skills"),
		"the first unlock has its own named notice and shortcut hint")
	if notification != null and notification.is_visible_in_tree() and placement_preview != null \
			and placement_preview._status_card.is_visible_in_tree():
		_expect(not notification.get_global_rect().intersects(placement_preview._status_card.get_global_rect()),
			"the XP notice stays clear of placement feedback")
	await _capture("level-up-and-unlock.png")
	var bin_id := _find_placement(world, BIN)
	if _full_loop:
		await _start_fern_order(level, runner, bin_id)

	runner.touch_hud.set_menu_open(true)
	await _ticks_while_paused(3)
	var action_button := level.find_child("PlantButton", true, false) as BaseButton
	_expect(action_button != null and not action_button.is_visible_in_tree(), "placement controls hide behind the paused journal")
	var skills_tab := runner.touch_hud.find_child("SkillsTabButton", true, false) as BaseButton
	if not _expect(skills_tab != null and skills_tab.is_visible_in_tree(), "the in-game journal exposes Skills"):
		await _finish()
		return
	if _gamepad:
		skills_tab.grab_focus()
		_pad(JOY_BUTTON_A)
	else:
		_click(skills_tab)
	await process_frame
	await process_frame
	var card := runner.touch_hud.find_child("SkillsBookCard", true, false) as Control
	var badge := runner.touch_hud.find_child("LevelBadgeLabel", true, false) as Label
	_expect(card != null and card.is_visible_in_tree() and badge != null and badge.text == "Lv. 2",
		"the Skills page reads the saved level and shows the earned bench")
	await _capture("skills-journal.png")
	var resume := runner.touch_hud.find_child("ResumeButton", true, false) as BaseButton
	_click(resume)
	await process_frame
	_expect(not paused, "Resume returns control after inspecting Skills")

	runner.hotbar.assign(0, PEBBLE)
	runner.hotbar.select(0)
	await _position(runner, Vector3(34.0, 4.70, 14.25), 0.0)
	_expect(runner.inventory.try_remove(PEBBLE, 1) == 1 and runner.inventory.try_remove(WOOD, 2) == 2
		and runner.inventory.get_quantity(PEBBLE) == 2 and runner.inventory.get_quantity(WOOD) == 1,
		"the Trail Bench preview receives exactly its last two Pebbles and one Branch Wood")
	await _ticks(4)
	_expect(placement_preview != null and placement_preview._preview_enabled
		and placement_action != null and placement_action.is_visible_in_tree()
		and placement_action.text == "Build",
		"the unlocked Trail Bench presents a Build action when the same player has its costs")
	_confirm(level)
	await _ticks(12)
	var placements := world.placements_for_cell(Vector2i.ZERO)
	var built_bench := false
	for record: Dictionary in placements:
		if record.definition_id == BENCH:
			built_bench = level.colony_session.get_placement_view(record.object_id) != null
	_expect(built_bench and runner.inventory.get_quantity(PEBBLE) == 0 and runner.inventory.get_quantity(WOOD) == 0,
		"the unlocked bench places in the Valley and consumes both final material stacks")
	_expect(placement_preview != null and placement_preview._feedback_timer > 1.0
		and placement_preview._status.text == "Trail Bench built · 0 River Pebble left"
		and placement_preview._hud_root.visible and placement_preview._status_card.visible
		and placement_action != null and not placement_action.is_visible_in_tree()
		and placement_ghost != null and not placement_ghost.visible,
		"the final selected Bench cost builds without a runtime error and keeps its feedback visible")
	_expect(world.progression_snapshot(ACTOR).xp == 34 and not _awards.back().unlocked, "later building earns XP without re-announcing the bench")
	_expect(unlock_notice._amount == 10 and unlock_notice._unlocked
		and unlock_notice._badge.text.contains("LEVEL UP") and unlock_notice._detail.text == "Trail Bench unlocked",
		"a later XP award does not change the first unlock notice or its amount")
	unlock_notice._timer.stop()
	unlock_notice._on_timeout()
	_expect(unlock_notice.visible and unlock_notice._amount == 10
		and not unlock_notice._leveled_up and not unlock_notice._unlocked
		and not unlock_notice._badge.text.contains("LEVEL UP") and unlock_notice._detail.text == "Progress saved",
		"the queued ordinary award appears without stale level-up or unlock text")
	await _capture("trail-bench.png")
	if _full_loop:
		await _round_trip(level, runner, pip, pip_home, bin_id)

	level = await _open_valley()
	if _expect(level != null and level.colony_session != null, "the save reopens through Title and Atlas"):
		var saved := level.colony_session.world.progression_snapshot(ACTOR)
		_expect(saved.xp == 34 and saved.level == 2 and saved.unlocked, "XP, level and unlock persist without duplicate credit")
		_expect(await level.ensure_streamed_cell_ready(CLEARING_CELL),
			"the reopened clearing is available for the Pip reconstruction check")
		var reopened_clearing := level.get_streamed_chunk(CLEARING_CELL)
		var reopened_pip := _pip_in_chunk(reopened_clearing)
		_expect(not is_instance_valid(pip) and reopened_pip != null
			and _count_pips(reopened_clearing) == 1,
			"reopening builds exactly one new Pip in the loaded clearing")
		if _full_loop:
			var reopened := level.colony_session.world
			_expect(reopened.placements_for_cell(CLEARING_CELL).size() == 3
				and reopened.world_clock_tick >= 120 and reopened.get_bin_delivered_count(bin_id) == 3
				and reopened.gather_job_for_worker(FERN).phase == &"delivered",
				"reopening retains all placements, the mature tree's clock and one Fern delivery")
	await _finish()


func _start_fern_order(level: FirstStepsValleyController, runner: ParkourController, bin_id: StringName) -> void:
	runner.hotbar.select(1)
	await _position(runner, Vector3(37.1, 5.43, 17.6), PI)
	await create_timer(0.2).timeout
	if _touch:
		var button := level.find_child("FernOrderButton", true, false) as BaseButton
		if _expect(button != null and button.is_visible_in_tree() and not button.disabled, "Fern's order is available on touch"):
			_click(button)
	elif _gamepad:
		_pad(JOY_BUTTON_LEFT_SHOULDER)
	else:
		_key(KEY_H)
	await _ticks(8)
	var order := level.colony_session.world.gather_job_for_worker(FERN)
	_expect(order.get("phase") == &"pending" and order.get("bin_object_id") == bin_id,
		"Chibi orders Fern to supply the committed bin using the game controls")


func _round_trip(level: FirstStepsValleyController, runner: ParkourController, pip: Node3D,
		pip_home: Vector3, bin_id: StringName) -> void:
	var world := level.colony_session.world
	var planted_id := _find_placement(world, &"tree.forked_birch")
	var original_grove := level.get_streamed_chunk(CLEARING_CELL).get_node_or_null("FirstStepsMixedGrove")
	_expect(original_grove != null, "the mixed grove is present with the clearing")
	runner.hotbar.select(1)
	await _position(runner, Vector3(32.0, 4.42, 15.0), PI)
	runner.chibi_input.set_touch_mode(true)
	var traversed := true
	for waypoint: Vector2 in RETREAT:
		traversed = await _walk_to(runner, waypoint)
		if not traversed:
			break
		if waypoint == RETREAT[0]:
			_expect(is_instance_valid(pip) and pip.global_position.distance_to(pip_home) < 0.05,
				"Pip remains at the authored Fern-side perch while Chibi walks away")
	_expect(traversed, "ordinary movement takes Chibi beyond the clearing's streaming range")
	await _ticks(12)
	_expect(level.get_streamed_chunk(CLEARING_CELL) == null and not is_instance_valid(original_grove)
		and not is_instance_valid(pip),
		"the grove and its chunk-owned Pip both retire when the clearing unloads")
	var wood_before_delivery := runner.inventory.get_quantity(WOOD)
	var xp_before_delivery: int = int(world.progression_snapshot(ACTOR).xp)
	_expect(world.advance_ticks(120) == OK and world.get_bin_delivered_count(bin_id) == 3
		and runner.inventory.get_quantity(WOOD) == wood_before_delivery
		and world.progression_snapshot(ACTOR).xp == xp_before_delivery,
		"the unloaded world matures the tree and delivers once without adding wood or XP directly to Chibi")
	var walked_back := true
	for waypoint: Vector2 in RETURN_TO_CLEARING:
		walked_back = await _walk_to(runner, waypoint)
		if not walked_back:
			break
	_expect(walked_back,
		"ordinary movement re-enters the Valley and restores clearing interest after leaving 88 m")
	await _ticks(12)
	var restored := level.get_streamed_chunk(CLEARING_CELL)
	var tree_view := level.colony_session.get_placement_view(planted_id)
	var tree := tree_view.get_child(0) as ProceduralTree3D if tree_view != null else null
	var placement_record: Dictionary = {}
	for record: Dictionary in world.placements_for_cell(CLEARING_CELL):
		if record.object_id == planted_id:
			placement_record = record
			break
	_expect(restored != null and restored.get_node_or_null("FirstStepsMixedGrove") != null,
		"walking back restores the streamed clearing and its authored grove")
	var rebuilt_pip := _pip_in_chunk(restored)
	_expect(rebuilt_pip != null and rebuilt_pip != pip
		and restored.find_children("Pip", "Node3D", true, false).size() == 1,
		"returning rebuilds one new Pip with the clearing scene")
	_expect(not placement_record.is_empty() and tree != null and tree.stage == "mature"
		and world.world_clock_tick - int(placement_record.get("planted_tick", world.world_clock_tick)) >= 120,
		"the saved placement record and world clock restore the mature tree stage")
	await _capture("returned-grove.png")


func _pip_in_chunk(chunk: Node) -> Node3D:
	return chunk.get_node_or_null("Pip") as Node3D if chunk != null else null


func _count_pips(chunk: Node) -> int:
	return chunk.find_children("Pip", "Node3D", true, false).size() if chunk != null else 0


func _walk_to(runner: ParkourController, target: Vector2) -> bool:
	for frame in range(1800):
		var delta := target - Vector2(runner.global_position.x, runner.global_position.z)
		if delta.length() < 1.0:
			runner.chibi_input.set_touch_move(Vector2.ZERO)
			return true
		if runner.global_position.y < -5.0 or not runner.is_on_floor():
			break
		var basis := Basis(Vector3.UP, runner.camera_ctrl.yaw)
		var world_direction := Vector3(delta.x, 0.0, delta.y).normalized()
		runner.chibi_input.set_touch_move(Vector2(world_direction.dot(basis.x), world_direction.dot(basis.z)))
		await physics_frame
	runner.chibi_input.set_touch_move(Vector2.ZERO)
	return false


func _find_placement(world: ColonyWorld, definition: StringName) -> StringName:
	for record: Dictionary in world.placements_for_cell(CLEARING_CELL):
		if record.definition_id == definition:
			return record.object_id
	return &""


func _open_valley() -> FirstStepsValleyController:
	if change_scene_to_file(TITLE_SCENE_PATH) != OK:
		return null
	await scene_changed
	var title_controls := current_scene.get_node_or_null("ArtworkCanvas/TitleControls")
	if title_controls == null:
		return null
	title_controls.emit_signal("play_requested")
	await create_timer(0.8).timeout
	var launch := current_scene.get_node_or_null("AtlasPreview/DesignCanvas/Postcard/LaunchButton") as BaseButton
	if launch == null or launch.disabled:
		return null
	launch.pressed.emit()
	var deadline := Time.get_ticks_msec() + 10_000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == VALLEY \
				and root.get_node_or_null("AtlasCloudTransition") == null:
			return current_scene as FirstStepsValleyController
	return null


func _position(runner: ParkourController, point: Vector3, yaw: float) -> void:
	runner.reset_for_respawn(point)
	runner.global_rotation.y = yaw
	runner.camera_ctrl.yaw = yaw
	runner.camera_ctrl.pitch = -0.27
	runner.camera_ctrl.reset_after_teleport()
	await _ticks(15)


func _confirm(level: FirstStepsValleyController) -> void:
	if _touch:
		var build := level.find_child("PlantButton", true, false) as BaseButton
		if _expect(build != null and build.is_visible_in_tree() and not build.disabled, "placement shows an enabled touch action"):
			_click(build)
	elif _gamepad:
		_pad(JOY_BUTTON_Y)
	else:
		_key(KEY_F)


func _key(code: Key) -> void:
	for is_pressed in [true, false]:
		var input := InputEventKey.new()
		input.keycode = code
		input.physical_keycode = code
		input.pressed = is_pressed
		root.push_input(input, true)


func _screen_touch(index: int, point: Vector2, pressed: bool, canceled: bool = false) -> void:
	var finger := InputEventScreenTouch.new()
	finger.index = index
	finger.position = point
	finger.pressed = pressed
	finger.canceled = canceled
	root.push_input(finger, true)


func _click(button: BaseButton) -> void:
	if button == null:
		return
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for is_pressed in [true, false]:
		if _touch:
			var finger := InputEventScreenTouch.new()
			finger.index = 5
			finger.position = point
			finger.pressed = is_pressed
			root.push_input(finger, true)
		else:
			var pointer := InputEventMouseButton.new()
			pointer.button_index = MOUSE_BUTTON_LEFT
			pointer.position = point
			pointer.global_position = point
			pointer.pressed = is_pressed
			root.push_input(pointer, true)


func _pad(button: JoyButton) -> void:
	for is_pressed in [true, false]:
		var gamepad := InputEventJoypadButton.new()
		gamepad.button_index = button
		gamepad.pressed = is_pressed
		root.push_input(gamepad, true)


func _ticks(count: int) -> void:
	for frame in count:
		await physics_frame


func _ticks_while_paused(count: int) -> void:
	for frame in count:
		await process_frame


func _wait_for_skills_page(hud: Node) -> bool:
	for _frame in 12:
		await process_frame
		var card := hud.find_child("SkillsBookCard", true, false) as Control
		if card != null and card.is_visible_in_tree():
			return true
	return false


func _on_award(actor_id: StringName, award: Dictionary) -> void:
	if actor_id == ACTOR:
		_awards.append(award)


func _award_totals() -> Array[int]:
	var totals: Array[int] = []
	for award: Dictionary in _awards:
		totals.append(int(award.amount))
	return totals


func _capture(name: String) -> void:
	if _capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	if not _expect(DirAccess.make_dir_recursive_absolute(_capture_dir) == OK, "capture directory is ready"):
		return
	await RenderingServer.frame_post_draw
	_expect(root.get_texture().get_image().save_png(_capture_dir.path_join(name)) == OK, "captured " + name)


func _expect(condition: bool, description: String) -> bool:
	if condition:
		_passes += 1
		print("PASS: ", description)
	else:
		_fails += 1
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
	print("FIRST_STEPS_PROGRESSION: %d passed, %d failed" % [_passes, _fails])
	quit(0 if _fails == 0 else 1)
