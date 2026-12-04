class_name ColonyPlacementView
extends Node3D

signal maturity_sparkle_started(effect: Node3D)

## A streamed view of an already accepted world placement.
const REPLICA_TICK_INTERPOLATION_SECONDS := 0.2

var definition: ColonyPlaceableDefinition
var object_id: StringName
var planted_tick: int
var _world_clock: ColonyWorld
var _tree: ProceduralTree3D
var _last_age_ticks := NAN
var _last_observed_tick := -1
var _replica_display_age_ticks := 0.0
var _replica_transition_start_age := 0.0
var _replica_transition_target_age := 0.0
var _replica_transition_elapsed := 0.0
var _replica_transition_active := false
var _maturity_sparkle_resolved := false


func populate(placement: Dictionary, placeable: ColonyPlaceableDefinition, world_tick: int) -> bool:
	if placeable == null or placeable.feature_scene == null:
		return false
	var feature := placeable.feature_scene.instantiate() as Node3D
	if feature == null:
		return false
	definition = placeable
	object_id = StringName(placement.object_id)
	planted_tick = int(placement.planted_tick)
	_maturity_sparkle_resolved = _age_at_tick(world_tick) >= float(definition.mature_after_ticks)
	_tree = feature as ProceduralTree3D
	if _tree != null and definition.growth_mesh != null:
		_tree.set_growth_mesh(definition.growth_mesh)
	refresh_age(world_tick)
	add_child(feature)
	return true


## Bind the one authoritative world clock after this view joins its chunk.
## Views without a continuous growth bake remain event driven.
func bind_world_clock(world_clock: ColonyWorld) -> void:
	_world_clock = world_clock
	set_process(_world_clock != null and _tree != null and _tree.has_growth_mesh())
	if _world_clock != null:
		_last_observed_tick = _world_clock.world_clock_tick
		if _age_at_tick(_last_observed_tick) >= float(definition.mature_after_ticks):
			_maturity_sparkle_resolved = true
		_replica_display_age_ticks = maxf(0.0, float(_last_observed_tick - planted_tick))
		_replica_transition_start_age = _replica_display_age_ticks
		_replica_transition_target_age = _replica_display_age_ticks
		_replica_transition_elapsed = 0.0
		_replica_transition_active = false
		refresh_age(_last_observed_tick, _world_clock.clock_tick_fraction())


func refresh_age(world_tick: int, tick_fraction: float = 0.0) -> void:
	if _tree == null:
		return
	var age_ticks := maxf(0.0, float(world_tick - planted_tick) + clampf(tick_fraction, 0.0, 0.999999))
	if age_ticks == _last_age_ticks:
		return
	_last_age_ticks = age_ticks
	if definition.growth_mesh != null and _tree.has_growth_mesh():
		_tree.set_growth_phase(definition.growth_phase_at_age(age_ticks))
		return
	var mesh := definition.mesh_at_tick(planted_tick, world_tick)
	if mesh != null and _tree.baked_mesh != mesh:
		_tree.baked_mesh = mesh


## React to an integer tick accepted from the loaded world. A guest eases only
## toward a newly confirmed adjacent tick; initial loads and jumps snap.
func observe_world_tick(world_tick: int, cue_eligible: bool = true) -> void:
	_observe_maturity_crossing(world_tick, cue_eligible)
	if _world_clock == null or _tree == null or not _tree.has_growth_mesh():
		refresh_age(world_tick, _world_clock.clock_tick_fraction() if _world_clock != null else 0.0)
		return
	if not _world_clock.is_readonly_replica():
		_last_observed_tick = world_tick
		_replica_display_age_ticks = maxf(0.0, float(world_tick - planted_tick))
		_replica_transition_active = false
		refresh_age(world_tick, _world_clock.clock_tick_fraction())
		return
	var target_age := maxf(0.0, float(world_tick - planted_tick))
	if _last_observed_tick < 0 or world_tick < _last_observed_tick \
			or world_tick > _last_observed_tick + 1:
		_last_observed_tick = world_tick
		_replica_display_age_ticks = target_age
		_replica_transition_start_age = target_age
		_replica_transition_target_age = target_age
		_replica_transition_elapsed = 0.0
		_replica_transition_active = false
		refresh_age(world_tick)
		return
	if world_tick == _last_observed_tick:
		return
	_last_observed_tick = world_tick
	_replica_transition_start_age = _replica_display_age_ticks
	_replica_transition_target_age = target_age
	_replica_transition_elapsed = 0.0
	_replica_transition_active = _replica_transition_target_age > _replica_transition_start_age
	if not _replica_transition_active:
		_replica_display_age_ticks = target_age
		refresh_age(world_tick)


func _process(delta: float) -> void:
	if _world_clock == null or _tree == null or not _tree.has_growth_mesh():
		return
	if not _world_clock.is_readonly_replica():
		refresh_age(_world_clock.world_clock_tick, _world_clock.clock_tick_fraction())
		return
	if not _replica_transition_active:
		return
	_replica_transition_elapsed = minf(
		REPLICA_TICK_INTERPOLATION_SECONDS,
		_replica_transition_elapsed + maxf(0.0, delta))
	var t := clampf(_replica_transition_elapsed / REPLICA_TICK_INTERPOLATION_SECONDS, 0.0, 1.0)
	var eased_t := t * t * (3.0 - 2.0 * t)
	_replica_display_age_ticks = minf(
		_replica_transition_target_age,
		lerpf(_replica_transition_start_age, _replica_transition_target_age, eased_t))
	_apply_display_age(_replica_display_age_ticks)
	if t >= 1.0:
		_replica_display_age_ticks = _replica_transition_target_age
		_replica_transition_active = false
		_apply_display_age(_replica_display_age_ticks)


func _observe_maturity_crossing(world_tick: int, cue_eligible: bool) -> void:
	if _maturity_sparkle_resolved or definition == null:
		return
	var maturity_age := float(definition.mature_after_ticks)
	var current_age := _age_at_tick(world_tick)
	if current_age < maturity_age:
		return
	var previous_age := _age_at_tick(_last_observed_tick) if _last_observed_tick >= 0 else -1.0
	var was_live_adjacent_crossing := _last_observed_tick >= 0 \
			and world_tick == _last_observed_tick + 1 \
			and previous_age < maturity_age
	_maturity_sparkle_resolved = true
	if not was_live_adjacent_crossing or not cue_eligible:
		return
	if _tree == null or definition.maturity_sparkle_scene == null:
		return
	var effect := definition.maturity_sparkle_scene.instantiate() as ForkedBirchMaturitySparkle
	if effect == null:
		return
	if definition.growth_mesh != null and definition.growth_mesh.has_meta("maturity_sparkle_points"):
		var baked_points: Variant = definition.growth_mesh.get_meta("maturity_sparkle_points")
		if baked_points is PackedVector3Array and not baked_points.is_empty():
			effect.mature_foliage_points = baked_points
	_tree.add_child(effect)
	maturity_sparkle_started.emit(effect)


func _age_at_tick(world_tick: int) -> float:
	return maxf(0.0, float(world_tick - planted_tick))


func _apply_display_age(age_ticks: float) -> void:
	var whole_age := floori(maxf(0.0, age_ticks))
	var fraction := clampf(age_ticks - float(whole_age), 0.0, 0.999999)
	refresh_age(planted_tick + whole_age, fraction)
