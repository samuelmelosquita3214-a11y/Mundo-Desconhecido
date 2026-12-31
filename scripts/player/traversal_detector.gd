extends Node3D
class_name TraversalDetector

enum ObstacleType {
    NONE,
    SLIDE,
    VAULT,
    MANTLE,
    BLOCKED
}

@export_range(0.5, 3.0, 0.1) var forward_distance: float = 2.4
@export_range(0.05, 0.5, 0.05) var fan_spacing: float = 0.34
@export_flags_3d_physics var collision_mask: int = 1
@export_range(0.02, 0.3, 0.02) var landing_margin: float = 0.06

var _owner_body: CharacterBody3D
var _owner_collision: CollisionShape3D
var vault_max_height: float = 1.2
var mantle_max_height: float = 2.0
var traversal_duration: float = 0.45


func configure(config: PlayerMovementConfig) -> void:
    if config == null:
        return
    vault_max_height = config.vault_max_height
    mantle_max_height = config.mantle_max_height
    traversal_duration = config.traversal_duration
    forward_distance = clampf(1.6 + config.sprint_speed * 0.12, 1.6, 2.8)


func _ready() -> void:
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
    # As alturas de varredura são medidas a partir dos pés do jogador,
    # não do centro da cápsula. Isso permite detectar obstáculos baixos.
    var player_height: float = 1.8
    if _owner_collision != null and _owner_collision.shape is CapsuleShape3D:
        player_height = (_owner_collision.shape as CapsuleShape3D).height
    var player_feet_y: float = _owner_body.global_position.y - player_height * 0.5
    var heights: Array[float] = [0.35, 0.8, 1.3, 2.1]
    var lateral_offsets: Array[float] = [-fan_spacing * 2.0, -fan_spacing, 0.0, fan_spacing, fan_spacing * 2.0]
    var hit_found: Array[bool] = [false, false, false, false]
    var nearest_hit_distance: float = INF
    var nearest_collider: Object = null

    for height_index: int in range(heights.size()):
        for lateral_offset: float in lateral_offsets:
            var origin: Vector3 = Vector3(
                global_position.x,
                player_feet_y + heights[height_index],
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
                var hit_position: Vector3 = Vector3(hit.get("position", origin))
                var hit_distance: float = origin.distance_to(hit_position)
                if hit_distance < nearest_hit_distance:
                    nearest_hit_distance = hit_distance
                    nearest_collider = hit.get("collider") as Object

    if not hit_found[0] and not hit_found[1] and not hit_found[2] and not hit_found[3]:
        return {"type": ObstacleType.NONE}

    var parkour_profile: String = _get_parkour_profile(nearest_collider)
    if parkour_profile == "blocked":
        return {"type": ObstacleType.BLOCKED, "object": nearest_collider}
    if parkour_profile == "slide":
        return {"type": ObstacleType.SLIDE, "object": nearest_collider}

    if hit_found[3]:
        return {"type": ObstacleType.BLOCKED, "object": nearest_collider}

    # Uma colisão apenas na faixa superior indica uma passagem baixa:
    # o jogador precisa agachar/deslizar, não tentar escalar o obstáculo.
    if hit_found[2] and not hit_found[0] and not hit_found[1]:
        return {"type": ObstacleType.SLIDE}

    var obstacle_top: Dictionary = _find_obstacle_top(
        space_state,
        flat_direction,
        excluded,
        nearest_hit_distance
    )
    if obstacle_top.is_empty():
        return {"type": ObstacleType.BLOCKED}

    var top_position: Vector3 = Vector3(obstacle_top.get("position", Vector3.ZERO))
    var obstacle_height: float = top_position.y - player_feet_y
    if obstacle_height <= 0.0:
        return {"type": ObstacleType.BLOCKED}
    if parkour_profile == "vaultable" and obstacle_height > vault_max_height:
        return {"type": ObstacleType.BLOCKED, "object": nearest_collider}

    var needs_mantle: bool = (
        parkour_profile == "climbable"
        or parkour_profile == "mantle"
        or (
            parkour_profile != "vaultable"
            and (obstacle_height > vault_max_height or hit_found[2])
        )
    )
    var landing: Dictionary = _find_landing_position(
        space_state,
        flat_direction,
        excluded,
        nearest_hit_distance,
        needs_mantle,
        top_position.y
    )
    if landing.is_empty():
        return {"type": ObstacleType.BLOCKED}

    var landing_position: Vector3 = Vector3(landing.get("position", Vector3.ZERO))
    var target_position: Vector3 = landing_position + Vector3.UP * (player_height * 0.5 + landing_margin)
    if not _has_capsule_clearance(space_state, target_position, excluded):
        return {"type": ObstacleType.BLOCKED}

    if parkour_profile == "vaultable" or (obstacle_height <= vault_max_height and not hit_found[2] and not needs_mantle):
        return {
            "type": ObstacleType.VAULT,
            "target": target_position,
            "height": obstacle_height,
            "duration": traversal_duration,
            "object": nearest_collider
        }

    if obstacle_height <= mantle_max_height:
        return {
            "type": ObstacleType.MANTLE,
            "target": target_position,
            "height": obstacle_height,
            "duration": traversal_duration * 1.9,
            "contact_point": top_position,
            "surface_normal": -flat_direction,
            "object": nearest_collider
        }

    return {"type": ObstacleType.BLOCKED}


func get_view_interaction_hint(view_camera: Camera3D) -> String:
    if view_camera == null:
        return ""
    var ray_origin: Vector3 = view_camera.global_position
    var ray_end: Vector3 = ray_origin + (-view_camera.global_basis.z) * 3.2
    var excluded: Array[RID] = []
    if _owner_body != null:
        excluded.append(_owner_body.get_rid())
    var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
        ray_origin,
        ray_end,
        collision_mask,
        excluded
    )
    query.collide_with_areas = true
    var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        return ""
    var collider: Object = hit.get("collider") as Object
    var profile: String = _get_parkour_profile(collider)
    var target_name: String = ""
    if collider is Node:
        var collider_node: Node = collider as Node
        for _depth: int in range(5):
            if collider_node.has_meta("interaction_name"):
                target_name = String(collider_node.get_meta("interaction_name"))
                break
            if collider_node.get_parent() == null:
                break
            collider_node = collider_node.get_parent()
    if target_name.is_empty():
        match profile:
            "climbable", "mantle":
                target_name = "Escalável"
            "vaultable":
                target_name = "Transponível"
            "slide":
                target_name = "Passagem baixa"
            "blocked":
                target_name = "Superfície sólida"
            _:
                target_name = "Superfície"
    return target_name


func _get_parkour_profile(collider: Object) -> String:
    if collider == null or not collider is Node:
        return ""
    var current_node: Node = collider as Node
    for _depth: int in range(5):
        if current_node.is_in_group("parkour_blocked"):
            return "blocked"
        if current_node.is_in_group("parkour_slide"):
            return "slide"
        if current_node.is_in_group("parkour_climbable"):
            return "climbable"
        if current_node.is_in_group("parkour_mantle"):
            return "mantle"
        if current_node.is_in_group("parkour_vaultable"):
            return "vaultable"
        if current_node.has_meta("parkour_type"):
            return String(current_node.get_meta("parkour_type")).to_lower()
        if current_node.get_parent() == null:
            break
        current_node = current_node.get_parent()
    return ""


func is_traversal_path_clear(
    start_position: Vector3,
    control_position: Vector3,
    target_position: Vector3
) -> bool:
    if _owner_body == null or _owner_collision == null or _owner_collision.shape == null:
        return false
    var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
    var excluded: Array[RID] = [_owner_body.get_rid()]
    for sample_index: int in range(1, 5):
        var weight: float = float(sample_index) * 0.25
        var inverse_weight: float = 1.0 - weight
        var sample_position: Vector3 = (
            start_position * inverse_weight * inverse_weight
            + control_position * 2.0 * inverse_weight * weight
            + target_position * weight * weight
        )
        if not _has_capsule_clearance(space_state, sample_position, excluded):
            return false
    return true


func has_gap_ahead(direction: Vector3) -> bool:
    if _owner_body == null:
        return false

    var flat_direction: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()
    if flat_direction.length_squared() < 0.001:
        return false

    var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
    var excluded: Array[RID] = [_owner_body.get_rid()]
    var base_position: Vector3 = _owner_body.global_position
    var near_origin: Vector3 = base_position + flat_direction * 1.05 + Vector3.UP * 0.35
    var far_origin: Vector3 = base_position + flat_direction * 3.6 + Vector3.UP * 0.35

    var near_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
        near_origin,
        near_origin + Vector3.DOWN * 2.4,
        collision_mask,
        excluded
    )
    var far_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
        far_origin,
        far_origin + Vector3.DOWN * 2.4,
        collision_mask,
        excluded
    )
    var near_hit: Dictionary = space_state.intersect_ray(near_query)
    if not near_hit.is_empty():
        return false

    var far_hit: Dictionary = space_state.intersect_ray(far_query)
    if far_hit.is_empty():
        return false

    var far_normal: Vector3 = Vector3(far_hit.get("normal", Vector3.UP))
    if far_normal.dot(Vector3.UP) < 0.75:
        return false

    # Só inicia o salto se a cápsula inteira couber sobre a plataforma de chegada.
    # Isso evita saltos automáticos para superfícies com teto baixo ou bloqueadas.
    var landing_position: Vector3 = Vector3(far_hit.get("position", Vector3.ZERO))
    var player_height: float = 1.8
    if _owner_collision != null and _owner_collision.shape is CapsuleShape3D:
        player_height = (_owner_collision.shape as CapsuleShape3D).height
    var landing_center: Vector3 = landing_position + Vector3.UP * (player_height * 0.5 + landing_margin)
    return _has_capsule_clearance(space_state, landing_center, excluded)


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


func get_rail_run_height(rail: Node3D) -> float:
    if not is_instance_valid(rail):
        return _owner_body.global_position.y if _owner_body != null else 0.0

    var rail_shape: CollisionShape3D = rail.get_node_or_null("CollisionShape3D") as CollisionShape3D
    if rail_shape == null or not rail_shape.shape is BoxShape3D:
        return rail.global_position.y + 1.0

    var box: BoxShape3D = rail_shape.shape as BoxShape3D
    var vertical_scale: float = rail_shape.global_basis.get_scale().y
    var rail_top: float = rail_shape.global_position.y + box.size.y * vertical_scale * 0.5
    var player_height: float = 1.8
    if _owner_collision != null and _owner_collision.shape is CapsuleShape3D:
        player_height = (_owner_collision.shape as CapsuleShape3D).height
    return rail_top + player_height * 0.5 - 0.06


func is_over_rail(expected_rail: Node3D = null) -> bool:
    var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
    var origin: Vector3 = global_position + Vector3.UP * 1.25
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


func find_wall_run_candidate(direction: Vector3) -> Dictionary:
    if _owner_body == null:
        return {}

    var flat_direction: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()
    if flat_direction.length_squared() < 0.001:
        return {}

    var right: Vector3 = flat_direction.cross(Vector3.UP).normalized()
    var origin: Vector3 = _owner_body.global_position + Vector3.UP * 1.0
    var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
    var excluded: Array[RID] = [_owner_body.get_rid()]

    for side: float in [-1.0, 1.0]:
        var side_direction: Vector3 = right * side
        var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
            origin,
            origin + side_direction * 0.95,
            collision_mask,
            excluded
        )
        var hit: Dictionary = space_state.intersect_ray(query)
        if hit.is_empty():
            continue

        var wall_normal: Vector3 = Vector3(hit.get("normal", Vector3.ZERO))
        wall_normal.y = 0.0
        if wall_normal.length_squared() < 0.01:
            continue
        wall_normal = wall_normal.normalized()
        var tangent: Vector3 = wall_normal.cross(Vector3.UP).normalized()
        if tangent.dot(flat_direction) < 0.0:
            tangent = -tangent
        if tangent.dot(flat_direction) < 0.45:
            continue
        return {
            "normal": wall_normal,
            "tangent": tangent,
            "side": side
        }

    return {}


func is_wall_close(wall_normal: Vector3) -> bool:
    if _owner_body == null or wall_normal.length_squared() < 0.01:
        return false

    var origin: Vector3 = _owner_body.global_position + Vector3.UP * 1.0
    var wall_direction: Vector3 = -wall_normal.normalized()
    var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
        origin,
        origin + wall_direction * 1.05,
        collision_mask,
        [_owner_body.get_rid()]
    )
    return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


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


func _find_obstacle_top(
    space_state: PhysicsDirectSpaceState3D,
    direction: Vector3,
    excluded: Array[RID],
    probe_distance: float
) -> Dictionary:
    # Usa a distância real até a face detectada, avançando um pouco para
    # posicionar a sondagem vertical dentro do obstáculo.
    var origin: Vector3 = global_position + direction * (probe_distance + 0.08)
    origin.y += 2.6
    var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
        origin,
        origin + Vector3.DOWN * 4.0,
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
    excluded: Array[RID],
    probe_distance: float,
    prefer_obstacle_top: bool = false,
    obstacle_top_y: float = 0.0
) -> Dictionary:
    # Para Mantle, procura primeiro uma área segura sobre o próprio objeto.
    # Vault continua procurando o chão depois do obstáculo.
    var landing_distance: float = maxf(forward_distance + 1.15, probe_distance + 1.0)
    if prefer_obstacle_top:
        landing_distance = maxf(probe_distance + 0.75, forward_distance * 0.65)

    var origin: Vector3 = global_position + direction * landing_distance
    origin.y += 2.6
    var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
        origin,
        origin + Vector3.DOWN * 4.0,
        collision_mask,
        excluded
    )
    var hit: Dictionary = space_state.intersect_ray(query)
    if hit.is_empty():
        return {}
    var normal: Vector3 = Vector3(hit.get("normal", Vector3.UP))
    if normal.dot(Vector3.UP) < 0.75:
        return {}

    # Caixas estreitas não oferecem área para apoiar a cápsula inteira.
    # Nesse caso, procura uma aterrissagem segura no chão após o objeto.
    var hit_position: Vector3 = Vector3(hit.get("position", Vector3.ZERO))
    if prefer_obstacle_top and hit_position.y < obstacle_top_y - 0.25:
        landing_distance = maxf(forward_distance + 1.15, probe_distance + 1.0)
        origin = global_position + direction * landing_distance
        origin.y += 2.6
        query = PhysicsRayQueryParameters3D.create(
            origin,
            origin + Vector3.DOWN * 4.0,
            collision_mask,
            excluded
        )
        hit = space_state.intersect_ray(query)
        if hit.is_empty():
            return {}
        normal = Vector3(hit.get("normal", Vector3.UP))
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
