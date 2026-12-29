extends Node3D
class_name TraversalDetector

enum ObstacleType {
    NONE,
    SLIDE,
    VAULT,
    MANTLE,
    BLOCKED
}

@export_range(0.5, 3.0, 0.1) var forward_distance: float = 1.35
@export_range(0.05, 0.5, 0.05) var fan_spacing: float = 0.22
@export_flags_3d_physics var collision_mask: int = 1
@export_range(0.05, 0.3, 0.01) var landing_margin: float = 0.12
@export var movement_config: PlayerMovementConfig

var _owner_body: CharacterBody3D
var _owner_collision: CollisionShape3D


func _ready() -> void:
    if movement_config == null:
        movement_config = PlayerMovementConfig.new()
    _owner_body = get_parent() as CharacterBody3D
    if _owner_body != null:
        _owner_collision = _owner_body.get_node_or_null("CollisionShape3D") as CollisionShape3D


func classify_forward(direction: Vector3) -> ObstacleType:
    var candidate: Dictionary = get_traversal_candidate(direction)
    return int(candidate.get("type", ObstacleType.NONE))


func get_traversal_candidate(direction: Vector3) -> Dictionary:
    var flat_direction: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()
    if flat_direction.length_squared() < 0.001 or _owner_body == null:
        return {"type": ObstacleType.NONE}

    var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
    var right: Vector3 = flat_direction.cross(Vector3.UP).normalized()
    var excluded: Array[RID] = [_owner_body.get_rid()]
    var heights: Array[float] = [0.25, 0.75, 1.25, 1.6]
    var foot_height: float = get_player_foot_height()
    var lateral_offsets: Array[float] = [-fan_spacing, 0.0, fan_spacing]
    var hit_found: Array[bool] = [false, false, false, false]

    for height_index: int in range(heights.size()):
        for lateral_offset: float in lateral_offsets:
            var origin: Vector3 = Vector3(
                global_position.x,
                foot_height + heights[height_index],
                global_position.z
            )
            origin += right * lateral_offset
            var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
                origin,
                origin + flat_direction * forward_distance,
                collision_mask,
                excluded
            )
            var hit: Dictionary = space_state.intersect_ray(query)
            if not hit.is_empty():
                hit_found[height_index] = true
                break

    if not hit_found[0] and not hit_found[1] and not hit_found[2] and not hit_found[3]:
        return {"type": ObstacleType.NONE}

    if hit_found[2] and hit_found[3] and not hit_found[0] and not hit_found[1]:
        return {"type": ObstacleType.SLIDE}

    if hit_found[3]:
        return {"type": ObstacleType.BLOCKED}

    var obstacle_top: Dictionary = _find_obstacle_top(space_state, flat_direction, excluded)
    var landing: Dictionary = _find_landing_position(space_state, flat_direction, excluded)
    if obstacle_top.is_empty() or landing.is_empty():
        return {"type": ObstacleType.BLOCKED}

    var landing_position: Vector3 = Vector3(landing.get("position", Vector3.ZERO))
    var top_position: Vector3 = Vector3(obstacle_top.get("position", Vector3.ZERO))
    var obstacle_height: float = top_position.y - foot_height
    var player_height: float = get_player_height()

    var target_position: Vector3 = landing_position + Vector3.UP * (player_height * 0.5 + landing_margin)
    if not _has_capsule_clearance(space_state, target_position, excluded):
        return {"type": ObstacleType.BLOCKED}

    if obstacle_height <= 0.0:
        return {"type": ObstacleType.BLOCKED}

    if obstacle_height <= movement_config.vault_max_height and not hit_found[2]:
        return {
            "type": ObstacleType.VAULT,
            "target": target_position,
            "height": obstacle_height,
            "duration": movement_config.traversal_duration * 0.93
        }

    if obstacle_height <= movement_config.mantle_max_height:
        return {
            "type": ObstacleType.MANTLE,
            "target": target_position,
            "height": obstacle_height,
            "duration": movement_config.traversal_duration * 1.38
        }

    return {"type": ObstacleType.BLOCKED}


func get_player_height() -> float:
    if _owner_collision != null and _owner_collision.shape is CapsuleShape3D:
        return (_owner_collision.shape as CapsuleShape3D).height
    return 1.8


func get_player_foot_height() -> float:
    if _owner_collision != null and _owner_collision.shape is CapsuleShape3D:
        var capsule: CapsuleShape3D = _owner_collision.shape as CapsuleShape3D
        return _owner_collision.global_position.y - capsule.height * 0.5
    return global_position.y - 0.9


func is_traversal_path_clear(
    start_position: Vector3,
    control_position: Vector3,
    target_position: Vector3
) -> bool:
    if _owner_body == null or _owner_collision == null or _owner_collision.shape == null:
        return false
    var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
    var excluded: Array[RID] = [_owner_body.get_rid()]
    for sample_index: int in range(1, 9):
        var weight: float = float(sample_index) / 8.0
        var inverse_weight: float = 1.0 - weight
        var sample_position: Vector3 = (
            start_position * inverse_weight * inverse_weight
            + control_position * 2.0 * inverse_weight * weight
            + target_position * weight * weight
        )
        if not _has_capsule_clearance(space_state, sample_position, excluded):
            return false
    return true


func find_rail(direction: Vector3) -> Dictionary:
    var flat_direction: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()
    if flat_direction.length_squared() < 0.001:
        return {}

    var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
    var origin: Vector3 = global_position + Vector3.UP * 0.8
    var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
        origin,
        origin + flat_direction * forward_distance,
        collision_mask,
        [_owner_body.get_rid()] if _owner_body != null else []
    )
    query.collide_with_areas = true
    var hit: Dictionary = space_state.intersect_ray(query)
    if hit.is_empty():
        return {}

    var collider: Object = hit.get("collider") as Object
    if collider == null or not collider is Node3D:
        return {}
    var rail: Node3D = collider as Node3D
    if not rail.is_in_group("parkour_rail"):
        return {}

    var tangent: Vector3 = -rail.global_basis.z
    if tangent.length_squared() < 0.001:
        tangent = rail.global_basis.x
    tangent.y = 0.0
    tangent = tangent.normalized()
    if tangent.dot(flat_direction) < 0.0:
        tangent = -tangent
    return {"rail": rail, "tangent": tangent}


func is_over_rail(expected_rail: Node3D = null) -> bool:
    var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
    var origin: Vector3 = global_position + Vector3.UP * 0.8
    var excluded: Array[RID] = []
    if _owner_body != null:
        excluded.append(_owner_body.get_rid())
    var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
        origin,
        origin + Vector3.DOWN * 2.5,
        collision_mask,
        excluded
    )
    query.collide_with_areas = true
    var hit: Dictionary = space_state.intersect_ray(query)
    if hit.is_empty():
        return false
    var collider: Object = hit.get("collider") as Object
    if not collider is Node3D:
        return false
    var rail: Node3D = collider as Node3D
    if not rail.is_in_group("parkour_rail"):
        return false
    return expected_rail == null or rail == expected_rail



func get_wall_on_side(side: float) -> Dictionary:
    if _owner_body == null:
        return {}
    var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
    var camera_pivot: Node3D = _owner_body.get_node_or_null("CameraPivot") as Node3D
    var reference_basis: Basis = (
        camera_pivot.global_basis if camera_pivot != null else _owner_body.global_basis
    )
    var side_direction: Vector3 = reference_basis.x * signf(side)
    side_direction.y = 0.0
    side_direction = side_direction.normalized()
    if side_direction.length_squared() < 0.001:
        return {}
    var origin: Vector3 = _owner_body.global_position
    origin.y = get_player_foot_height() + minf(get_player_height() * 0.62, 1.15)
    var excluded: Array[RID] = [_owner_body.get_rid()]
    var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
        origin,
        origin + side_direction * 0.95,
        collision_mask,
        excluded
    )
    var hit: Dictionary = space_state.intersect_ray(query)
    if hit.is_empty():
        return {}
    var normal: Vector3 = Vector3(hit.get("normal", Vector3.ZERO)).normalized()
    if absf(normal.y) > 0.35:
        return {}
    hit["normal"] = normal
    return hit


func has_wall_on_side(side: float) -> bool:
    return not get_wall_on_side(side).is_empty()


func _find_obstacle_top(
    space_state: PhysicsDirectSpaceState3D,
    direction: Vector3,
    excluded: Array[RID]
) -> Dictionary:
    var origin: Vector3 = global_position + direction * (forward_distance * 0.65)
    origin.y = get_player_foot_height() + get_player_height() + 1.0
    var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
        origin,
        origin + Vector3.DOWN * (get_player_height() + 2.0),
        collision_mask,
        excluded
    )
    var hit: Dictionary = space_state.intersect_ray(query)
    if hit.is_empty():
        return {}
    var normal: Vector3 = Vector3(hit.get("normal", Vector3.UP))
    if normal.dot(Vector3.UP) < 0.7:
        return {}
    return hit


func _find_landing_position(
    space_state: PhysicsDirectSpaceState3D,
    direction: Vector3,
    excluded: Array[RID]
) -> Dictionary:
    var origin: Vector3 = global_position + direction * (forward_distance + 0.45)
    origin.y = get_player_foot_height() + get_player_height() + 1.0
    var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
        origin,
        origin + Vector3.DOWN * (get_player_height() + 2.0),
        collision_mask,
        excluded
    )
    var hit: Dictionary = space_state.intersect_ray(query)
    if hit.is_empty():
        return {}
    var normal: Vector3 = Vector3(hit.get("normal", Vector3.UP))
    if normal.dot(Vector3.UP) < 0.75:
        return {}
    return hit

func _has_capsule_clearance(
    space_state: PhysicsDirectSpaceState3D,
    target_position: Vector3,
    excluded: Array[RID]
) -> bool:
    if _owner_collision == null or _owner_collision.shape == null:
        return false
    var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
    query.shape = _owner_collision.shape
    var shape_transform: Transform3D = _owner_collision.global_transform
    shape_transform.origin += target_position - _owner_body.global_position
    query.transform = shape_transform
    query.collision_mask = collision_mask
    query.exclude = excluded
    query.collide_with_areas = false
    return space_state.intersect_shape(query, 8).is_empty()
