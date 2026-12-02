class_name FirstStepsLookoutTravellerControls
extends CanvasLayer

## Local affordance for the world-owned Lookout discovery request.

signal attention_cue_requested

const INTERACTION_RANGE_M := 4.0
const ATTENTION_CUE_RANGE_M := 9.0
const PICK_UP_ACTION: StringName = &"pick_up"
const JOURNAL_FONT := preload("res://ui/menu/berry_journal_font.tres")
const SAFE_AREA_SCRIPT := preload("res://ui/layout/safe_area.gd")
const TRAIL_BENCH_DEFINITION: ColonyPlaceableDefinition = preload("res://features/colony/placeables/trail_bench.tres")
const TRAIL_BENCH_SCENE: PackedScene = preload("res://features/colony/trail_bench/trail_bench.tscn")
const BENCH_PREVIEW_RANGE_M := 12.0

var runner: ParkourController
var world: ColonyWorld
var actor_id: StringName
var discover_request: Callable
var build_request: Callable
var traveller: Node3D
var bench_site: Node3D
var stage: StringName = &"undiscovered"
var _project_guidance := ""
var _bench_preview: Node3D
var _panel: PanelContainer
var _layout_viewport: Viewport
var _title: Label
var _message: Label
var _button: Button
var _build_button: Button
var _touch_index := -1
var _menu_open := false
var _attention_cued := false
var _toast := ""
var _toast_time := 0.0
var _refresh_elapsed := 0.0


func configure(
		player: ParkourController, colony: ColonyWorld, player_id: StringName,
		discover: Callable, build: Callable) -> void:
	runner = player
	world = colony
	actor_id = player_id
	discover_request = discover
	build_request = build
	_refresh()


func _ready() -> void:
	layer = 22
	_panel = PanelContainer.new()
	_panel.name = "LookoutTravellerPrompt"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.position.y = 66.0
	_panel.hide()

	var content := HBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 14)
	_panel.add_child(content)

	var labels := VBoxContainer.new()
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", 2)
	content.add_child(labels)
	_title = Label.new()
	_title.name = "LookoutTravellerTitle"
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_font_override("font", JOURNAL_FONT)
	_title.add_theme_font_size_override("font_size", 19)
	_title.add_theme_color_override("font_color", Color("#4f1939"))
	labels.add_child(_title)
	_message = Label.new()
	_message.name = "LookoutTravellerStatus"
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_theme_font_override("font", JOURNAL_FONT)
	_message.add_theme_font_size_override("font_size", 15)
	_message.add_theme_color_override("font_color", Color("#523b48"))
	labels.add_child(_message)

	_button = _make_action_button("DiscoverLookoutTraveller")
	_button.pressed.connect(_send_request)
	content.add_child(_button)
	_build_button = _make_action_button("BuildLookoutBench")
	_build_button.pressed.connect(_send_build_request)
	content.add_child(_build_button)
	_layout_viewport = get_viewport()
	if is_instance_valid(_layout_viewport):
		_layout_viewport.size_changed.connect(_layout)
	SAFE_AREA_SCRIPT.watch(self, _layout)
	_layout()
	_refresh()


func _exit_tree() -> void:
	if is_instance_valid(_layout_viewport) and _layout_viewport.size_changed.is_connected(_layout):
		_layout_viewport.size_changed.disconnect(_layout)
	_layout_viewport = null


func _process(delta: float) -> void:
	_toast_time = maxf(_toast_time - delta, 0.0)
	_refresh_elapsed += delta
	if _refresh_elapsed >= 0.16:
		_refresh_elapsed = 0.0
		_refresh()


func bind_traveller(view: Node3D) -> void:
	traveller = view
	_attention_cued = false
	_refresh()


func bind_bench_site(site: Node3D) -> void:
	bench_site = site
	_remove_bench_preview()
	_refresh()


func set_stage(next_stage: StringName) -> void:
	stage = next_stage if next_stage in [&"undiscovered", &"discovered", &"resting"] else &"undiscovered"
	_refresh()


## Use session-owned inventory and project facts to replace generic bench advice.
func set_project_guidance(text: String) -> void:
	_project_guidance = text.strip_edges()
	_refresh()


func _layout() -> void:
	if not is_inside_tree() or not is_instance_valid(_panel) \
			or not is_instance_valid(_button) or not is_instance_valid(_build_button):
		return
	var viewport := get_viewport()
	if not is_instance_valid(viewport):
		return
	var viewport_rect := viewport.get_visible_rect()
	var safe_bounds: Rect2 = SAFE_AREA_SCRIPT.view_bounds(viewport)
	_panel.custom_minimum_size.x = minf(600.0, maxf(240.0, safe_bounds.size.x - 24.0))
	_panel.position.x = safe_bounds.get_center().x - viewport_rect.size.x * 0.5
	_panel.position.y = safe_bounds.position.y + 66.0
	var touch_controls := is_instance_valid(runner) and runner.touch_hud != null \
		and runner.touch_hud.touch_visible
	_button.custom_minimum_size = Vector2(152.0, 54.0) if touch_controls else Vector2(144.0, 46.0)
	_build_button.custom_minimum_size = Vector2(152.0, 54.0) if touch_controls else Vector2(144.0, 46.0)


func _refresh() -> void:
	if _panel == null:
		return
	var player_ready := is_instance_valid(runner) and runner.chibi_input != null \
		and not _menu_open and not runner.chibi_input.is_menu_open()
	var traveller_distance := INF
	if player_ready and is_instance_valid(traveller):
		traveller_distance = runner.global_position.distance_to(traveller.global_position)
	if player_ready and stage == &"undiscovered" and not _attention_cued \
			and traveller_distance <= ATTENTION_CUE_RANGE_M:
		_attention_cued = true
		attention_cue_requested.emit()
	var bench_distance := INF
	if player_ready and is_instance_valid(bench_site):
		bench_distance = runner.global_position.distance_to(bench_site.global_position)
	_panel.visible = player_ready and (
		(stage == &"undiscovered" and traveller_distance <= INTERACTION_RANGE_M)
		or (stage in [&"discovered", &"resting"] and bench_distance <= INTERACTION_RANGE_M)
	)
	_sync_bench_preview(player_ready and stage == &"discovered" and bench_distance <= BENCH_PREVIEW_RANGE_M)
	if not _panel.visible:
		return
	_layout()
	_button.visible = stage == &"undiscovered"
	_build_button.visible = stage == &"discovered"
	var touch_controls := runner.touch_hud != null and runner.touch_hud.touch_visible
	_button.text = "Check in" if touch_controls else "Check in · E"
	_button.tooltip_text = "Ask the tired traveller if they need help (E or the pickup button)."
	var readiness := _build_readiness() if stage == &"discovered" else {"ok": false, "message": ""}
	_build_button.disabled = not bool(readiness.get("ok", false))
	_build_button.text = "Build bench" if touch_controls else "Build bench · E"
	_build_button.tooltip_text = "Build the Trail Bench here using its approved recipe."
	if _toast_time > 0.0:
		_message.text = _toast
	elif stage == &"undiscovered":
		_title.text = "A tired traveller"
		_message.text = "Check in to find out what would help."
	elif stage == &"discovered":
		_title.text = "Trail Bench · Oak site"
		_message.text = _project_guidance if not _project_guidance.is_empty() \
			else String(readiness.get("message", _bench_cost_caption()))
	else:
		_title.text = "A place to rest"
		_message.text = _project_guidance if not _project_guidance.is_empty() \
			else "Fern’s wood made this quiet spot beneath the oak."


func _send_request() -> void:
	if not _panel.visible or not _button.visible or not discover_request.is_valid():
		return
	var result: Dictionary = discover_request.call()
	if bool(result.get("pending", false)):
		_toast = "Waiting for host…"
		_toast_time = 1.0
	elif bool(result.get("ok", false)):
		_toast = "You found someone who could use a rest."
		_toast_time = 2.4
	else:
		_toast = str(result.get("reason_text", "Move a little closer to check in."))
		_toast_time = 2.2
	_refresh()


func _send_build_request() -> void:
	if not _panel.visible or not _build_button.visible or _build_button.disabled \
			or not build_request.is_valid():
		return
	var result: Dictionary = build_request.call()
	if bool(result.get("pending", false)):
		_toast = "Waiting for host…"
		_toast_time = 1.0
	elif bool(result.get("ok", false)):
		_toast = "Thank you, Chibi. The traveller can rest now."
		_toast_time = 2.8
	else:
		_toast = _build_rejection_text(StringName(str(result.get("reason", ""))))
		_toast_time = 2.2
	_refresh()


func _build_readiness() -> Dictionary:
	if world == null or runner == null or runner.inventory == null:
		return {"ok": false, "message": "Waiting for Colony World."}
	var bench_state := world.lookout_bench_snapshot()
	if not bool(bench_state.get("first_withdrawal_recorded", false)):
		return {"ok": false, "message": "Take one Branch Wood from Fern’s bin first."}
	var progress := world.progression_snapshot(actor_id)
	if not progress.get("unlocked_ids", []).has(TRAIL_BENCH_DEFINITION.required_unlock):
		return {"ok": false, "message": "Unlock the Trail Bench at Colony Craft level 2."}
	var missing: Array[String] = []
	for item_id: StringName in TRAIL_BENCH_DEFINITION.material_costs:
		var required := int(TRAIL_BENCH_DEFINITION.material_costs[item_id])
		var have := runner.inventory.get_quantity(item_id)
		if have < required:
			missing.append("%d %s" % [required - have, _item_name(item_id)])
	if not missing.is_empty():
		return {"ok": false, "message": "Need %s." % ", ".join(missing)}
	return {"ok": true, "message": "%s · build the Trail Bench." % _bench_cost_caption()}


func _bench_cost_caption() -> String:
	var costs: Array[String] = []
	for item_id: StringName in TRAIL_BENCH_DEFINITION.material_costs:
		costs.append("%d %s" % [int(TRAIL_BENCH_DEFINITION.material_costs[item_id]), _item_name(item_id)])
	return "Recipe: %s." % " + ".join(costs)


func _item_name(item_id: StringName) -> String:
	if runner != null and runner.inventory != null:
		var definition := runner.inventory.get_definition(item_id)
		if definition != null:
			return definition.display_name
	return String(item_id).replace("material.", "").replace("_", " ").capitalize()


func _build_rejection_text(reason: StringName) -> String:
	match reason:
		&"required_unlock_missing":
			return "Unlock the Trail Bench at Colony Craft level 2."
		&"fern_wood_withdrawal_required":
			return "Take one Branch Wood from Fern’s bin first."
		&"insufficient_materials":
			return "Need %s." % _bench_cost_caption().trim_prefix("Recipe: ").trim_suffix(".")
		&"lookout_bench_out_of_reach":
			return "Move closer to the oak bench."
		&"occupied":
			return "The oak site is blocked. Clear the bench footprint."
		&"lookout_bench_chunk_unavailable":
			return "Wait for the oak site to load."
	return "Couldn’t build the Trail Bench."


func _make_action_button(node_name: String) -> Button:
	var result := Button.new()
	result.name = node_name
	result.focus_mode = Control.FOCUS_ALL
	result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	result.add_theme_font_override("font", JOURNAL_FONT)
	result.add_theme_font_size_override("font_size", 14)
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		result.add_theme_color_override(color, Color("#4f1939"))
	result.add_theme_stylebox_override("normal", _button_style(Color("#d8e8bb")))
	result.add_theme_stylebox_override("hover", _button_style(Color("#c6df9f")))
	result.add_theme_stylebox_override("pressed", _button_style(Color("#bfdc96")))
	result.add_theme_stylebox_override("disabled", _button_style(Color("#e6dccd")))
	result.add_theme_stylebox_override("focus", _button_style(Color("#fff8ee"), Color("#4f1939"), 3))
	return result


func _sync_bench_preview(show_preview: bool) -> void:
	if not show_preview or not is_instance_valid(bench_site):
		_remove_bench_preview()
		return
	if is_instance_valid(_bench_preview):
		return
	var parent := bench_site.get_parent()
	if not is_instance_valid(parent):
		return
	_bench_preview = TRAIL_BENCH_SCENE.instantiate() as Node3D
	if _bench_preview == null:
		return
	_bench_preview.name = "LookoutBenchPreview"
	parent.add_child(_bench_preview)
	_bench_preview.transform = bench_site.transform
	var preview_mesh := _bench_preview.get_node_or_null("PlacementPreviewMesh") as MeshInstance3D
	if preview_mesh != null:
		preview_mesh.hide()
	var body := _bench_preview.get_node_or_null("StaticBody3D") as StaticBody3D
	if body != null:
		body.collision_layer = 0
		body.collision_mask = 0
		for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
			shape.disabled = true
	var ghost := StandardMaterial3D.new()
	ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.albedo_color = Color(0.68, 0.9, 0.72, 0.62)
	ghost.emission_enabled = true
	ghost.emission = Color(0.22, 0.48, 0.28)
	ghost.emission_energy_multiplier = 0.22
	var visuals := _bench_preview.get_node_or_null("Visuals") as Node3D
	if visuals != null:
		for node: Node in visuals.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).material_override = ghost


func _remove_bench_preview() -> void:
	if is_instance_valid(_bench_preview):
		_bench_preview.queue_free()
	_bench_preview = null


func _input(event: InputEvent) -> void:
	if not _panel.visible or _menu_open or not is_instance_valid(runner) \
			or runner.chibi_input == null or runner.chibi_input.is_menu_open():
		return
	if event.is_action_pressed(PICK_UP_ACTION) \
			and not (event is InputEventKey and (event as InputEventKey).echo):
		if stage == &"undiscovered" and _button.visible:
			_send_request()
			get_viewport().set_input_as_handled()
		elif stage == &"discovered" and _build_button.visible and not _build_button.disabled:
			_send_build_request()
			get_viewport().set_input_as_handled()


func handle_touch(event: InputEvent) -> bool:
	if event is InputEventScreenDrag:
		return event.index == _touch_index
	if not event is InputEventScreenTouch:
		return false
	var touch := event as InputEventScreenTouch
	var active_button := _active_button()
	var over_button := active_button != null and active_button.is_visible_in_tree() \
		and active_button.get_global_rect().has_point(touch.position)
	if touch.index == _touch_index:
		if not touch.pressed or touch.canceled:
			_touch_index = -1
			if over_button and not touch.canceled:
				_send_active_request()
		return true
	if touch.pressed and _touch_index < 0 and over_button:
		_touch_index = touch.index
		return true
	return false


func _active_button() -> Button:
	if _button != null and _button.visible and not _button.disabled:
		return _button
	if _build_button != null and _build_button.visible:
		return _build_button
	return null


func _send_active_request() -> void:
	var active_button := _active_button()
	if active_button == _build_button:
		_send_build_request()
	else:
		_send_request()


func set_menu_open(open: bool) -> void:
	_menu_open = open
	cancel_active_touches()
	_refresh()


func cancel_active_touches() -> void:
	_touch_index = -1


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#fff1e1")
	style.border_color = Color("#ae775f")
	style.set_border_width_all(2)
	style.set_corner_radius_all(13)
	style.content_margin_left = 13.0
	style.content_margin_right = 11.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _button_style(color: Color, border: Color = Color("#ae775f"), border_width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(10)
	style.content_margin_left = 9.0
	style.content_margin_right = 9.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style
