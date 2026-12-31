extends Node3D
class_name WorldManager

signal point_of_interest_discovered(region_coordinate: Vector2i)

@export_range(16.0, 256.0, 16.0) var region_size: float = 64.0
@export_range(1, 3, 1) var load_radius: int = 1
@export_range(1, 4, 1) var regions_per_frame: int = 1
@export var update_interval: float = 0.35
@export_range(0.05, 1.0, 0.05) var region_load_interval: float = 0.18
@export_range(8, 64, 1) var terrain_resolution: int = 24
@export_range(8, 128, 1) var planned_world_regions: int = 64

@onready var player: CharacterBody3D = get_parent().get_node_or_null("Player") as CharacterBody3D

var _regions: Dictionary = {}
var _discovered_points: Dictionary = {}
var _pending_regions: Array[Vector2i] = []
var _update_timer: float = 0.0
var _region_load_timer: float = 0.0
var _initial_spawn_placed: bool = false
var _last_center: Vector2i = Vector2i(999999, 999999)

func _ready() -> void:
    _setup_input_map()
    _build_world_bounds()
    if player == null:
        push_error("WorldManager: nó Player não foi encontrado.")
        return
    _refresh_regions()

func _process(delta: float) -> void:
    if player == null:
        return

    _update_timer += delta
    if _update_timer >= update_interval:
        _update_timer = 0.0
        var current_center: Vector2i = _clamp_region_to_world(
            _world_to_region(player.global_position)
        )
        if current_center != _last_center:
            _refresh_regions()

    if not _pending_regions.is_empty():
        _region_load_timer += delta
        if _region_load_timer >= region_load_interval:
            _region_load_timer = 0.0
            _load_pending_regions()

func _setup_input_map() -> void:
    _add_key_action("move_forward", KEY_W)
    _add_key_action("move_back", KEY_S)
    _add_key_action("move_left", KEY_A)
    _add_key_action("move_right", KEY_D)
    _add_key_action("jump", KEY_SPACE)

func _add_key_action(action_name: StringName, keycode: Key) -> void:
    if not InputMap.has_action(action_name):
        InputMap.add_action(action_name)
    for existing_event: InputEvent in InputMap.action_get_events(action_name):
        if existing_event is InputEventKey:
            var existing_key: InputEventKey = existing_event as InputEventKey
            if existing_key.physical_keycode == keycode:
                return
    var event: InputEventKey = InputEventKey.new()
    event.physical_keycode = keycode
    InputMap.action_add_event(action_name, event)

func get_planned_world_size_meters() -> float:
    return float(maxi(1, planned_world_regions)) * region_size

func get_planned_world_area_square_meters() -> float:
    var side_length: float = get_planned_world_size_meters()
    return side_length * side_length

func _get_world_min_region() -> int:
    return -floori(float(maxi(1, planned_world_regions)) * 0.5)

func _get_world_max_region_exclusive() -> int:
    return _get_world_min_region() + maxi(1, planned_world_regions)

func _is_region_inside_world(coordinate: Vector2i) -> bool:
    var minimum: int = _get_world_min_region()
    var maximum_exclusive: int = _get_world_max_region_exclusive()
    return (
        coordinate.x >= minimum
        and coordinate.x < maximum_exclusive
        and coordinate.y >= minimum
        and coordinate.y < maximum_exclusive
    )

func _clamp_region_to_world(coordinate: Vector2i) -> Vector2i:
    var minimum: int = _get_world_min_region()
    var maximum: int = _get_world_max_region_exclusive() - 1
    return Vector2i(
        clampi(coordinate.x, minimum, maximum),
        clampi(coordinate.y, minimum, maximum)
    )

func _build_world_bounds() -> void:
    var world_bounds := Node3D.new()
    world_bounds.name = "WorldBounds"
    add_child(world_bounds)

    var minimum: float = float(_get_world_min_region()) * region_size
    var maximum: float = float(_get_world_max_region_exclusive()) * region_size
    var side_length: float = maximum - minimum
    var center: float = (minimum + maximum) * 0.5

    _create_boundary_wall(
        world_bounds,
        "NorthBoundary",
        Vector3(center, 0.0, minimum),
        Vector3(side_length, 200.0, 2.0)
    )
    _create_boundary_wall(
        world_bounds,
        "SouthBoundary",
        Vector3(center, 0.0, maximum),
        Vector3(side_length, 200.0, 2.0)
    )
    _create_boundary_wall(
        world_bounds,
        "WestBoundary",
        Vector3(minimum, 0.0, center),
        Vector3(2.0, 200.0, side_length)
    )
    _create_boundary_wall(
        world_bounds,
        "EastBoundary",
        Vector3(maximum, 0.0, center),
        Vector3(2.0, 200.0, side_length)
    )

func _create_boundary_wall(
    parent: Node3D,
    wall_name: String,
    wall_position: Vector3,
    wall_size: Vector3
) -> void:
    var body := StaticBody3D.new()
    body.name = wall_name
    body.position = wall_position
    body.collision_layer = 1
    body.collision_mask = 1

    var collision := CollisionShape3D.new()
    collision.name = "BoundaryShape"
    var shape := BoxShape3D.new()
    shape.size = wall_size
    collision.shape = shape
    body.add_child(collision)
    parent.add_child(body)

func _world_to_region(world_position: Vector3) -> Vector2i:
    return Vector2i(
        floori(world_position.x / region_size),
        floori(world_position.z / region_size)
    )

func _refresh_regions() -> void:
    if player == null:
        return

    var center: Vector2i = _clamp_region_to_world(_world_to_region(player.global_position))
    _last_center = center
    _pending_regions.clear()

    var required: Dictionary = {}
    required[center] = true

    if not _regions.has(center):
        _create_region(center)
    if not _initial_spawn_placed and _regions.has(center):
        _place_player_on_initial_terrain(center)

    for x in range(center.x - load_radius, center.x + load_radius + 1):
        for z in range(center.y - load_radius, center.y + load_radius + 1):
            var coordinate := Vector2i(x, z)
            if not _is_region_inside_world(coordinate):
                continue
            required[coordinate] = true
            if coordinate != center and not _regions.has(coordinate):
                _pending_regions.append(coordinate)

    var obsolete: Array[Vector2i] = []
    for key: Vector2i in _regions:
        if not required.has(key):
            obsolete.append(key)

    for key: Vector2i in obsolete:
        var old_region: Node3D = _regions[key] as Node3D
        _regions.erase(key)
        old_region.queue_free()

    _pending_regions.sort_custom(
        func(a: Vector2i, b: Vector2i) -> bool:
            return a.distance_squared_to(center) < b.distance_squared_to(center)
    )


func _place_player_on_initial_terrain(coordinate: Vector2i) -> void:
    if player == null or not _regions.has(coordinate):
        return
    var local_x: float = region_size * 0.5
    var local_z: float = region_size * 0.5
    var terrain_height: float = float(
        (_regions[coordinate] as Node).call("_height_at", local_x, local_z)
    )
    var spawn_position := Vector3(
        float(coordinate.x) * region_size + local_x,
        terrain_height + 1.0,
        float(coordinate.y) * region_size + local_z
    )
    player.call("set_test_spawn", spawn_position)
    _initial_spawn_placed = true

func _load_pending_regions() -> void:
    var loaded_this_frame: int = 0
    while loaded_this_frame < regions_per_frame and not _pending_regions.is_empty():
        var coordinate: Vector2i = _pending_regions.pop_front()
        if _regions.has(coordinate):
            continue
        if coordinate.distance_to(_last_center) > float(load_radius) * 1.5:
            continue
        _create_region(coordinate)
        loaded_this_frame += 1

func _create_region(coordinate: Vector2i) -> void:
    if not _is_region_inside_world(coordinate):
        return
    var region_script: Script = preload("res://scripts/world/world_region.gd")
    var region := Node3D.new()
    region.name = "Region_%d_%d" % [coordinate.x, coordinate.y]
    region.position = Vector3(
        float(coordinate.x) * region_size,
        0.0,
        float(coordinate.y) * region_size
    )
    region.set_script(region_script)
    add_child(region)
    region.connect(
        "point_of_interest_discovered",
        _on_point_of_interest_discovered
    )
    region.call(
        "configure",
        coordinate,
        region_size,
        terrain_resolution,
        _discovered_points.has(coordinate)
    )
    _regions[coordinate] = region

func _on_point_of_interest_discovered(region_coordinate: Vector2i) -> void:
    _discovered_points[region_coordinate] = true
    point_of_interest_discovered.emit(region_coordinate)
    print("Ponto de interesse descoberto na região: ", region_coordinate)
