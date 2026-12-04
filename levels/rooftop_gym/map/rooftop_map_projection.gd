extends RefCounted
class_name RooftopMapProjection

## Projection shared by the journal map image and its world-space waypoint pins.
## Coordinates are local to RooftopParkourGym, with the top of the image facing -Z.
const WORLD_CENTER_XZ := Vector2(6.0, -10.0)
const WORLD_SIZE_XZ := Vector2(105.3, 78.0)


static func project(local_position: Vector3) -> Vector2:
	var top_left := WORLD_CENTER_XZ - WORLD_SIZE_XZ * 0.5
	return Vector2(
		(local_position.x - top_left.x) / WORLD_SIZE_XZ.x,
		(local_position.z - top_left.y) / WORLD_SIZE_XZ.y
	)
