extends Node

const MAX_STAMPS := 16 # Must match footprint_stamps.gdshaderinc.
const HOLD_TIME := 0.35
const LIFETIME := 2.0

var _publish: Callable
var _poses := PackedVector4Array()
var _styles := PackedVector4Array()
var _ages := PackedFloat32Array()
var _count := 0


func _ready() -> void:
	_poses.resize(MAX_STAMPS)
	_styles.resize(MAX_STAMPS)
	_ages.resize(MAX_STAMPS)
	set_process(false)


func setup(publish: Callable) -> void:
	_publish = publish
	_update_receiver()


func stamp(position: Vector3, forward: Vector3, side: StringName, depth: float = 0.0, is_grass: bool = false) -> void:
	var heading := Vector2(forward.x, forward.z).normalized()
	if heading.is_zero_approx():
		return
	if _count == MAX_STAMPS:
		_remove_first()
	_poses[_count] = Vector4(position.x, position.z, heading.x, heading.y)
	_styles[_count] = Vector4(1.0, depth, -1.0 if side == &"foot_l" else 1.0, 1.0 if is_grass else 0.0)
	_ages[_count] = 0.0
	_count += 1
	set_process(true)
	_update_receiver()


func clear() -> void:
	_count = 0
	set_process(false)
	_update_receiver()


func _process(delta: float) -> void:
	for i in _count:
		_ages[i] += delta
		var style := _styles[i]
		style.x = 1.0 - smoothstep(HOLD_TIME, LIFETIME, _ages[i])
		_styles[i] = style
	while _count > 0 and _ages[0] >= LIFETIME:
		_remove_first()
	_update_receiver()
	set_process(_count > 0)


func _remove_first() -> void:
	for i in range(1, _count):
		_poses[i - 1] = _poses[i]
		_styles[i - 1] = _styles[i]
		_ages[i - 1] = _ages[i]
	_count -= 1


func _update_receiver() -> void:
	if _publish.is_valid():
		_publish.call(_count, _poses, _styles)
