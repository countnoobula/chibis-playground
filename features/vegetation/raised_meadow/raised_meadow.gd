@tool
extends Node3D
class_name RaisedMeadow


@onready var _grass_interaction: ReactiveGrassInteraction = $GrassInteraction
@onready var _grass_patch: Node = $GrassPatch


## Bind the reusable meadow to the runner owned by the level instance.
## Keeping this explicit lets the feature open as a standalone editor scene.
func bind_runner(player: ParkourController) -> void:
	if Engine.is_editor_hint():
		return
	_grass_interaction.bind_runner(player, [_grass_patch])
