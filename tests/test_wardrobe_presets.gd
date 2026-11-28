extends SceneTree

const Wardrobe := preload("res://features/runner/runner_appearance.gd")
const TITLE := preload("res://ui/menu/main_menu.tscn")
const GYM := preload("res://levels/rooftop_gym/rooftop_parkour_gym.tscn")
const DECK := Vector3(4.0, 0.08, 21.0)

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await _check_title_launch()
	for id: String in Wardrobe.load_catalog().get("presets", {}):
		Wardrobe.session_preset = id
		await _exercise(id)
	await _exercise("mixed", {"face": "jade", "top": "chibi", "hair": "jade",
		"bottoms": "shaun", "shoes": "shaun", "eyewear": "jade", "scarf": "chibi"})
	Wardrobe.session_preset = "chibi"
	await _exercise("mixed-chibi", {"hair": "shaun", "eyewear": "none", "top": "jade"})
	print("Wardrobe presets: %d failures" % failures)
	quit(1 if failures else 0)


func _check_title_launch() -> void:
	change_scene_to_packed(TITLE)
	await scene_changed
	var title := current_scene
	var controls := title.get_node("ArtworkCanvas/TitleControls")
	check(not controls.has_node("CharacterSelect"), "Character selection lives on the Atlas")
	controls.play_requested.emit()
	await create_timer(0.5).timeout
	var atlas := title.get_node_or_null("AtlasPreview")
	if atlas == null:
		check(false, "Title opens the Atlas")
		return
	atlas.call("_set_selected_destination", &"rooftop_gym")
	var portrait := atlas.get_node("DesignCanvas/Postcard/CharacterPortrait") as Button
	var play := atlas.get_node("DesignCanvas/Postcard/LaunchButton") as BaseButton
	var start_destination: StringName = atlas.get("selected_destination_id")
	check((portrait.get_node("Face") as TextureRect).texture.resource_path.ends_with("chibi-portrait.png"),
		"The postcard starts with Chibi’s portrait")
	play.grab_focus()
	_action(&"ui_left")
	check(portrait.has_focus(), "Keyboard navigation moves from Play to the portrait")
	_click(portrait)
	await process_frame
	var picker := atlas.get_node_or_null("DesignCanvas/CharacterPicker") as Control
	check(picker != null, "The portrait opens the character picker")
	if picker == null:
		return
	var chibi := picker.find_child("ChibiCard", true, false) as Button
	var jade := picker.find_child("JadeCard", true, false) as Button
	var shaun := picker.find_child("ShaunCard", true, false) as Button
	var placeholder := picker.find_child("NewChibi", true, false) as Button
	check(chibi != null and jade != null and shaun != null and placeholder != null and placeholder.disabled,
		"The overlay has three presets and a disabled New Chibi placeholder")
	if jade == null:
		return
	var direction := InputEventJoypadButton.new()
	direction.button_index = JOY_BUTTON_DPAD_RIGHT
	direction.pressed = true
	root.push_input(direction, true)
	check(jade.has_focus(), "Controller navigation reaches Jade")
	_click(placeholder)
	check(Wardrobe.selected_preset() == "chibi" and picker.is_visible_in_tree(), "New Chibi leaves the selection alone")
	_action(&"ui_cancel")
	await process_frame
	check(not is_instance_valid(picker) and portrait.has_focus(), "Cancel closes the picker and restores portrait focus")
	_click(portrait)
	await process_frame
	picker = atlas.get_node("DesignCanvas/CharacterPicker") as Control
	jade = picker.find_child("JadeCard", true, false) as Button
	await _save_atlas_capture("atlas-character-overlay")
	_click(jade)
	await process_frame
	check(Wardrobe.selected_preset() == "jade" and atlas.get("selected_destination_id") == start_destination
		and (portrait.get_node("Face") as TextureRect).texture.resource_path.ends_with("jade-portrait.png"),
		"Choosing Jade updates the portrait and keeps the same destination")
	atlas.call("_set_selected_destination", &"first_steps")
	check((portrait.get_node("Face") as TextureRect).texture.resource_path.ends_with("jade-portrait.png"),
		"The selected portrait carries over to another postcard")
	atlas.call("_set_selected_destination", start_destination)
	await _save_atlas_capture("atlas-character-postcard")
	_click(play)
	for frame in 600:
		if current_scene != null and current_scene.scene_file_path == GYM.resource_path:
			break
		await create_timer(0.01).timeout
	if current_scene == null or current_scene.scene_file_path != GYM.resource_path:
		check(false, "Title and Atlas launch the Rooftop Gym")
		return
	var runner := current_scene.get_node("ChibiRunner") as ParkourController
	var binder := runner.get_node("ChibiRigBinder") as ChibiRigBinder
	check(binder.appearance != null and binder.appearance.find_child("eyewear | Jade | *", false, false) != null,
		"Title and Atlas launch Jade in the Rooftop Gym")
	runner.touch_hud.set_menu_open(true)
	await process_frame
	var resume := runner.touch_hud.find_child("ResumeButton", true, false) as BaseButton
	if resume != null:
		resume.pressed.emit()
	await process_frame
	check(not paused and not runner.touch_hud.menu_open, "Journal Resume returns control to Jade")
	current_scene.queue_free()
	await process_frame


func _click(control: Control) -> void:
	var position := control.get_global_transform_with_canvas() * (control.size * 0.5)
	for down in [true, false]:
		if OS.get_cmdline_user_args().has("--mobile-menu"):
			var touch := InputEventScreenTouch.new()
			touch.position = position
			touch.pressed = down
			root.push_input(touch, true)
		else:
			var mouse := InputEventMouseButton.new()
			mouse.position = position
			mouse.global_position = position
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.pressed = down
			root.push_input(mouse, true)


func _action(action: StringName) -> void:
	for down in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		root.push_input(event, true)


func _save_atlas_capture(name: String) -> void:
	if not OS.get_cmdline_user_args().has("--capture-atlas-picker") or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var folder := OS.get_temp_dir().path_join("chibi_wardrobe")
	DirAccess.make_dir_recursive_absolute(folder)
	var suffix := "-landscape" if OS.get_cmdline_user_args().has("--mobile-menu") else ""
	check(root.get_texture().get_image().save_png(folder.path_join(name + suffix + ".png")) == OK,
		"Saved %s capture" % name)


func _exercise(id: String, overrides := {}) -> void:
	var level := GYM.instantiate() as Node3D
	var runner := level.get_node("ChibiRunner") as ParkourController
	var binder := runner.get_node("ChibiRigBinder") as ChibiRigBinder
	var colors := {"scarf": "#9b7eda", "top": "#7cab99"} if not overrides.is_empty() else {}
	binder.appearance_styles = overrides
	binder.appearance_colors = colors
	root.add_child(level)
	current_scene = level
	await _ticks(15)
	var assembly := binder.appearance
	if id == "chibi":
		check(assembly == null and binder.mesh_inst.visible, "Original Chibi uses the production model")
	else:
		check(assembly != null, "%s loads modular parts" % id)
		if assembly == null:
			level.queue_free()
			await process_frame
			return
		var look := Wardrobe.resolve_look(Wardrobe.load_catalog(), Wardrobe.selected_preset(), overrides)
		for slot: String in Wardrobe.SLOTS:
			var part := assembly.find_child(slot + " | *", false, false) as MeshInstance3D
			if look[slot] == "none":
				check(part == null, "%s uses no %s" % [id, slot])
			else:
				check(part != null and part.get_meta("wardrobe_style") == look[slot]
					and part.get_node_or_null(part.skeleton) == binder.skeleton,
					"%s binds %s to the production skeleton" % [id, slot])
	var scarf := binder.scarf_glider
	var gear := runner.pose_mod.dive_gear
	check(scarf != null and gear != null, "%s binds dive gear and the scarf canopy" % id)
	if scarf == null or gear == null:
		level.queue_free()
		await process_frame
		return
	var scarf_mesh := assembly.find_child("scarf | *", false, false) as MeshInstance3D if assembly else binder.mesh_inst
	var scarf_visible := scarf_mesh.visible
	if id == "mixed":
		var material := scarf_mesh.get_active_material(0) as StandardMaterial3D
		var tint := Color("#9b7eda")
		var canopy_tint: Color = scarf._canopy_material.get_shader_parameter("peach_cloth")
		check(material.albedo_color.is_equal_approx(tint) and canopy_tint.is_equal_approx(tint),
			"Mixed look keeps the same tint on the scarf and canopy")

	runner.reset_for_respawn(DECK)
	await _ticks(12)
	if OS.get_cmdline_user_args().has("--capture-wardrobe") and DisplayServer.get_name() != "headless":
		await _capture(level, runner, id)
	var face = runner.expression_director._face
	var handle: int = runner.expression_director.request_expression(&"little_gasp", 0.0, 100, &"face")
	check(handle >= 0 and face._pose_index == 11 and face._mouth_overlay.visible,
		"%s displays the shared gasp" % id)
	if id == "mixed-chibi":
		check(not face._mouth_only_mode and face._face.mesh.get_surface_count() == face._original_mesh.get_surface_count(),
			"Modular Chibi retains full-face expressions and its surface layout")
	runner.expression_director.release_expression(handle)
	runner.chibi_input.set_touch_jump(true)
	await _ticks(4)
	check(runner.velocity.y > 0.0, "%s jumps" % id)
	runner.chibi_input.set_touch_jump(false)

	runner.reset_for_respawn(DECK)
	runner.camera_ctrl.yaw = 0.0
	runner.add_flow_boost(1.0)
	runner.chibi_input.set_touch_move(Vector2.UP)
	await _ticks(38)
	check(runner.resolved_planar_speed >= runner.config.sprint_anim_threshold, "%s sprints" % id)
	runner.chibi_input.set_touch_move(Vector2.ZERO)
	var line := level.get_node("Zone4_AerialCircuit/SlothLine_01") as ParkourLine
	line.set_rider_progress(0.5)
	runner.reset_for_respawn(line.get_rope_world_pos_at_t(0.5) - Vector3.UP * 0.616)
	await _ticks(1)
	check(runner.try_enter_parkour_line(line, false, 0.5, 9.0, 3.8, 7.4), "%s grabs the overhead line" % id)
	await _ticks(10)

	var pool := level.get_node("Zone5_SlopedSwimPool") as ChibiPool
	runner.reset_for_respawn(pool.to_global(Vector3(15.0, ChibiPool.WATER_Y - 1.50, 0.0)))
	await _ticks(55)
	check(runner.current_state == "PoolSwim" and gear.progress >= 0.99, "%s swims with dive gear" % id)
	var eyewear := assembly.find_child("eyewear | *", false, false) as MeshInstance3D if assembly else null
	check(eyewear == null or not eyewear.visible, "%s clears cosmetic eyewear in water" % id)

	runner.reset_for_respawn(DECK + Vector3.UP * 6.2)
	for tick in 35:
		if runner.can_deploy_scarf():
			break
		await physics_frame
	runner.chibi_input.set_touch_jump(true)
	await _ticks(26)
	runner.chibi_input.set_touch_jump(false)
	check(scarf._canopy_root.visible and runner.scarf_glide_phase in [&"deploy", &"glide"],
		"%s deploys a visible canopy" % id)
	runner.reset_for_respawn(DECK)
	await _ticks(14)
	check(not scarf._canopy_root.visible and scarf_mesh.visible == scarf_visible
		and (eyewear == null or eyewear.visible), "%s restores the chosen dry look" % id)

	runner.reset_for_respawn(Vector3(-21.95, 13.0, 3.65))
	var saw_reaction := false
	for tick in 185:
		await physics_frame
		if face._pose_index in [11, 14]:
			saw_reaction = true
		if saw_reaction and runner.current_state == "LedgeHang" and face._pose_index == -1:
			break
	check(saw_reaction and face._pose_index == -1, "%s reacts to a fall and returns to rest" % id)
	level.queue_free()
	await process_frame


func _capture(level: Node3D, runner: ParkourController, id: String) -> void:
	var camera := Camera3D.new()
	level.add_child(camera)
	var model := runner.get_node("VisualPivot/ChibiModel") as Node3D
	var center := runner.global_position + Vector3.UP * 0.61
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.34
	camera.make_current()
	for layer in level.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	var directory := OS.get_temp_dir().path_join("chibi_wardrobe")
	DirAccess.make_dir_recursive_absolute(directory)
	var views := {"front": model.global_basis.z, "side": model.global_basis.x, "back": -model.global_basis.z}
	for view: String in views:
		camera.global_position = center + views[view] * 2.5 + Vector3.UP * 0.10
		camera.look_at(center)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(directory.path_join("preset-" + id + "-" + view + ".png"))
	camera.queue_free()


func _ticks(count: int) -> void:
	for tick in count:
		await physics_frame


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + message)
