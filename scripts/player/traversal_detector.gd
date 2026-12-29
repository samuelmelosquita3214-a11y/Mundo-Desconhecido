extends Node3D
class_name TraversalDetector

enum ObstacleType {
	NONE,
	SLIDE,
	VAULT,
	MANTLE,
	WALL_RUN,
	BLOCKED
}

@export_range(0.5, 3.0, 0.1) var forward_distance: float = 1.35
@export_range(0.05, 0.5, 0.05) var fan_spacing: float = 0.22
@export_flags_3d_physics var collision_mask: int = 1

var _owner_body: CollisionObject3D


func _ready() -> void:
	_owner_body = get_parent() as CollisionObject3D


func classify_forward(direction: Vector3) -> ObstacleType:
	var flat_direction: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()
	if flat_direction.length_squared() < 0.001:
		return ObstacleType.NONE

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var right: Vector3 = flat_direction.cross(Vector3.UP).normalized()
	var heights: Array[float] = [0.45, 0.9, 1.3, 1.7]
	var hits_by_height: Array[bool] = [false, false, false, false]
	var lateral_offsets: Array[float] = [-fan_spacing, 0.0, fan_spacing]
	var excluded: Array[RID] = []
	if _owner_body != null:
		excluded.append(_owner_body.get_rid())

	for height_index: int in range(heights.size()):
		for lateral_offset: float in lateral_offsets:
			var origin: Vector3 = global_position + Vector3.UP * heights[height_index]
			origin += right * lateral_offset
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				origin,
				origin + flat_direction * forward_distance,
				collision_mask,
				excluded
			)
			if not space_state.intersect_ray(query).is_empty():
				hits_by_height[height_index] = true
				break

	if not hits_by_height[0] and not hits_by_height[1] and not hits_by_height[2] and not hits_by_height[3]:
		return ObstacleType.NONE

	if hits_by_height[3]:
		return ObstacleType.BLOCKED
	if hits_by_height[1] and not hits_by_height[0] and not hits_by_height[2]:
		return ObstacleType.SLIDE
	if hits_by_height[2]:
		return ObstacleType.MANTLE if _has_clear_top(space_state, flat_direction, excluded) else ObstacleType.BLOCKED
	if hits_by_height[1]:
		return ObstacleType.VAULT
	if hits_by_height[0]:
		return ObstacleType.VAULT

	return ObstacleType.NONE


func has_wall_on_side(side: float) -> bool:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var side_direction: Vector3 = global_basis.x * signf(side)
	var origin: Vector3 = global_position + Vector3.UP * 1.0
	var excluded: Array[RID] = []
	if _owner_body != null:
		excluded.append(_owner_body.get_rid())
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin,
		origin + side_direction * 0.9,
		collision_mask,
		excluded
	)
	return not space_state.intersect_ray(query).is_empty()


func _has_clear_top(
	space_state: PhysicsDirectSpaceState3D,
	direction: Vector3,
	excluded: Array[RID]
) -> bool:
	var origin: Vector3 = global_position + direction * forward_distance
	origin.y += 2.25
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin,
		origin + Vector3.DOWN * 1.1,
		collision_mask,
		excluded
	)
	return not space_state.intersect_ray(query).is_empty()
