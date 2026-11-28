class_name AtlasCloudTransition
extends CanvasLayer

const COVER_DURATION := 0.78
const REVEAL_DURATION := 0.74
const CLOUD_HIGHLIGHT := Color("fffaf0")
const CLOUD_SHADOW := Color("73526f")
const PLUM := Color("593b5b")
const MENU_FONT: Font = preload("res://ui/menu/berry_journal_font.tres")
const CLOUD_FIELD_SHADER: Shader = preload("res://ui/menu/atlas_cloud_transition.gdshader")


class TransitionCanvas extends Control:
	var transition: Object

	func _draw() -> void:
		if is_instance_valid(transition):
			transition.call("_draw_transition", self, size)


var _cloud_field: ColorRect
var _cloud_material: ShaderMaterial
var _canvas: Control
var _destination_name := ""
var _progress := 0.0
var _cover_amount := 0.0:
	set(value):
		_cover_amount = clampf(value, 0.0, 1.0)
		_set_cloud_parameters()
		_redraw()
var _is_covered := false
var _is_revealing := false
var _drift_time := 0.0
var _cover_tween: Tween
var _reveal_tween: Tween

var _card_style := StyleBoxFlat.new()
var _track_style := StyleBoxFlat.new()
var _fill_style := StyleBoxFlat.new()


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cloud_field = ColorRect.new()
	_cloud_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cloud_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloud_material = ShaderMaterial.new()
	_cloud_material.shader = CLOUD_FIELD_SHADER
	_cloud_field.material = _cloud_material
	add_child(_cloud_field)
	_set_cloud_parameters()
	_canvas = TransitionCanvas.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_canvas as TransitionCanvas).transition = self
	add_child(_canvas)
	_configure_styles()


## Begins closing the cloud banks immediately. Call after adding this layer to the root.
func cover(destination_name: String) -> void:
	_destination_name = destination_name.strip_edges()
	_progress = 0.0
	_is_covered = false
	_is_revealing = false
	if is_instance_valid(_cover_tween) and _cover_tween.is_running():
		_cover_tween.kill()
	if is_instance_valid(_reveal_tween) and _reveal_tween.is_running():
		_reveal_tween.kill()
	_cover_amount = 0.0
	_cover_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_cover_tween.tween_property(self, "_cover_amount", 1.0, COVER_DURATION)
	_cover_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_cover_tween.finished.connect(_on_cover_finished, CONNECT_ONE_SHOT)


## Updates the small centered progress indicator. The value is clamped to 0..1.
func set_progress(value: float) -> void:
	_progress = clampf(value, 0.0, 1.0)
	_redraw()


## True once the incoming cloud fronts overlap and fully cover the frame.
func is_covered() -> bool:
	return _is_covered


## Parts the clouds and resolves after the final transparent frame is drawn.
func reveal() -> void:
	_is_revealing = true
	_is_covered = false
	if is_instance_valid(_cover_tween) and _cover_tween.is_running():
		_cover_tween.kill()
	if is_instance_valid(_reveal_tween) and _reveal_tween.is_running():
		_reveal_tween.kill()
	_reveal_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_reveal_tween.tween_property(self, "_cover_amount", 0.0, REVEAL_DURATION)
	_reveal_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await _reveal_tween.finished
	_cover_amount = 0.0
	_progress = 0.0
	_is_revealing = false
	_redraw()


func _process(delta: float) -> void:
	if _cover_amount > 0.0:
		_drift_time += delta
		_set_cloud_parameters()
		_redraw()


func _on_cover_finished() -> void:
	if not _is_revealing:
		_cover_amount = 1.0
		_is_covered = true
		_redraw()


func _configure_styles() -> void:
	_card_style.bg_color = CLOUD_HIGHLIGHT
	_card_style.border_color = Color("caaea7")
	_card_style.set_border_width_all(1)
	_card_style.set_corner_radius_all(21)
	_card_style.shadow_color = Color(CLOUD_SHADOW, 0.2)
	_card_style.shadow_size = 10
	_card_style.shadow_offset = Vector2(0, 5)

	_track_style.bg_color = Color("e1d4df")
	_track_style.set_corner_radius_all(8)
	_fill_style.bg_color = PLUM
	_fill_style.set_corner_radius_all(8)


func _redraw() -> void:
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _set_cloud_parameters() -> void:
	if not is_instance_valid(_cloud_material):
		return
	_cloud_material.set_shader_parameter("cover_amount", _cover_amount)
	_cloud_material.set_shader_parameter("drift_time", _drift_time)


func _draw_transition(canvas: Control, viewport_size: Vector2) -> void:
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0 or _cover_amount <= 0.0:
		return
	_draw_progress_card(canvas, viewport_size, _cover_amount)


func _draw_progress_card(canvas: Control, viewport_size: Vector2, amount: float) -> void:
	var visibility := smoothstep(0.13, 0.52, amount)
	if visibility <= 0.0:
		return
	var card_width := minf(520.0, viewport_size.x * 0.84)
	var card_height := minf(116.0, maxf(88.0, viewport_size.y * 0.22))
	var card_rect := Rect2(
		Vector2((viewport_size.x - card_width) * 0.5, (viewport_size.y - card_height) * 0.5),
		Vector2(card_width, card_height)
	)
	var alpha_card := _card_style.duplicate() as StyleBoxFlat
	alpha_card.bg_color.a = visibility
	alpha_card.border_color.a = visibility
	alpha_card.shadow_color.a *= visibility
	canvas.draw_style_box(alpha_card, card_rect)
	var inset := clampf(card_width * 0.075, 18.0, 36.0)
	var title_size := clampi(roundi(card_width * 0.052), 16, 25)
	var title := _destination_name if not _destination_name.is_empty() else "Finding the way"
	var font := MENU_FONT
	var max_title_width := card_width - inset * 2.0
	while title_size > 15 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, title_size).x > max_title_width:
		title_size -= 1
	var label_size := clampi(roundi(card_width * 0.026), 11, 13)
	var text_left := card_rect.position.x + inset
	canvas.draw_string(font, Vector2(text_left, card_rect.position.y + card_height * 0.29), "Loading …", HORIZONTAL_ALIGNMENT_CENTER, max_title_width, label_size, Color(PLUM, visibility * 0.68))
	var title_y := card_rect.position.y + card_height * 0.57 + float(title_size) * 0.30
	canvas.draw_string(font, Vector2(text_left, title_y), title, HORIZONTAL_ALIGNMENT_CENTER, max_title_width, title_size, Color(PLUM, visibility))
	var track_width := card_width - inset * 2.0
	var track_height := clampf(card_height * 0.105, 8.0, 12.0)
	var track_rect := Rect2(
		Vector2(card_rect.position.x + inset, card_rect.position.y + card_height * 0.76),
		Vector2(track_width, track_height)
	)
	var track := _track_style.duplicate() as StyleBoxFlat
	track.bg_color.a = visibility
	canvas.draw_style_box(track, track_rect)
	if _progress > 0.0:
		var fill := _fill_style.duplicate() as StyleBoxFlat
		fill.bg_color.a = visibility
		var fill_rect := Rect2(track_rect.position, Vector2(maxf(track_height, track_width * _progress), track_height))
		canvas.draw_style_box(fill, fill_rect)
