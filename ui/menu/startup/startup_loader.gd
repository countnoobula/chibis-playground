extends Control

const TITLE_SCENE_PATH := "res://ui/menu/main_menu.tscn"
const PRELOAD_TEXTURE_PATH := "res://ui/menu/art/title/title_background.png"
const LOAD_TIMEOUT_SECONDS := 45.0
const LOADING_DOT_INTERVAL_SECONDS := 0.4

@export_file("*.tscn") var title_scene_path: String = TITLE_SCENE_PATH

@onready var _status_label: Label = $CenterContainer/BrandStack/StatusLabel
@onready var _progress_bar: ProgressBar = $CenterContainer/BrandStack/ProgressBar
@onready var _retry_button: Button = $CenterContainer/BrandStack/RetryButton

var _loading := false
var _load_elapsed_seconds := 0.0
var _dot_phase := -1
var _preloaded_title_texture: Resource


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_retry_button.pressed.connect(_retry_title_load)
	_retry_button.hide()
	_configure_progress_style()
	_begin_title_load()


func _process(delta: float) -> void:
	if not _loading:
		return
	_load_elapsed_seconds += delta
	if _load_elapsed_seconds >= LOAD_TIMEOUT_SECONDS:
		_show_failure("Title is taking longer than expected. You can retry.")
		return
	var next_dot_phase := int(floor(_load_elapsed_seconds / LOADING_DOT_INTERVAL_SECONDS)) % 4
	if next_dot_phase != _dot_phase:
		_dot_phase = next_dot_phase
		_status_label.text = "Opening Strawberry Hollow" + ".".repeat(_dot_phase)

	var load_progress: Array = []
	var load_status := ResourceLoader.load_threaded_get_status(PRELOAD_TEXTURE_PATH, load_progress)
	match load_status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not load_progress.is_empty():
				_progress_bar.value = clampf(float(load_progress[0]), 0.0, 1.0) * 85.0
		ResourceLoader.THREAD_LOAD_LOADED:
			_loading = false
			_preloaded_title_texture = ResourceLoader.load_threaded_get(PRELOAD_TEXTURE_PATH)
			if not _preloaded_title_texture is Texture2D:
				_show_failure("Title artwork could not be loaded. You can retry.")
				return
			_progress_bar.value = 85.0
			_status_label.text = "Finishing the Title"
			_open_title_scene()
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_show_failure("Title artwork could not be loaded. You can retry.")


func _begin_title_load() -> void:
	_loading = false
	_load_elapsed_seconds = 0.0
	_dot_phase = -1
	_preloaded_title_texture = null
	_retry_button.hide()
	_progress_bar.show()
	_progress_bar.value = 0.0
	_status_label.text = "Opening Strawberry Hollow"
	var request_result := ResourceLoader.load_threaded_request(PRELOAD_TEXTURE_PATH, "Texture2D", false)
	if request_result != OK and request_result != ERR_BUSY:
		_show_failure("Title artwork could not be loaded. You can retry.")
		return
	_loading = true


func _retry_title_load() -> void:
	_begin_title_load()


func _open_title_scene() -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	var title_scene := load(title_scene_path) as PackedScene
	if title_scene == null:
		_show_failure("The Title scene could not be opened. You can retry.")
		return
	var change_result := get_tree().change_scene_to_packed(title_scene)
	if change_result != OK:
		_show_failure("The Title scene could not be opened. You can retry.")


func _show_failure(message: String) -> void:
	_loading = false
	_status_label.text = message
	_progress_bar.hide()
	_retry_button.show()
	_retry_button.grab_focus.call_deferred()


func _configure_progress_style() -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#493748")
	track.set_corner_radius_all(7)
	_progress_bar.add_theme_stylebox_override("background", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#e5b972")
	fill.set_corner_radius_all(7)
	_progress_bar.add_theme_stylebox_override("fill", fill)
