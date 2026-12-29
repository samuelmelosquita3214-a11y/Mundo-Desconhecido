extends Node3D
class_name WorldManager

signal point_of_interest_discovered(region_coordinate: Vector2i)

@export var region_size: float = 64.0
@export_range(1, 3, 1) var load_radius: int = 1
@export_range(1, 4, 1) var regions_per_frame: int = 1
@export var update_interval: float = 0.35
@export_range(8, 64, 1) var terrain_resolution: int = 24
@export_range(8, 128, 1) var planned_world_regions: int = 64

@onready var player: CharacterBody3D = get_node_or_null("Player") as CharacterBody3D

var _regions: Dictionary = {}
var _discovered_points: Dictionary = {}
var _pending_regions: Array[Vector2i] = []
var _update_timer: float = 0.0
var _last_center: Vector2i = Vector2i(999999, 999999)

func _ready() -> void:
    _setup_input_map()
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
        if _world_to_region(player.global_position) != _last_center:
            _refresh_regions()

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
    var event := InputEventKey.new()
    event.physical_keycode = keycode
    InputMap.action_add_event(action_name, event)

func get_planned_world_size_meters() -> float:
    return float(maxi(1, planned_world_regions)) * region_size

func get_planned_world_area_square_meters() -> float:
    var side_length: float = get_planned_world_size_meters()
    return side_length * side_length

func _world_to_region(world_position: Vector3) -> Vector2i:
    return Vector2i(
        floori(world_position.x / region_size),
        floori(world_position.z / region_size)
    )

func _refresh_regions() -> void:
    if player == null:
        return

    var center: Vector2i = _world_to_region(player.global_position)
    _last_center = center
    _pending_regions.clear()

    var required: Dictionary = {}
    required[center] = true

    if not _regions.has(center):
        _create_region(center)

    for x in range(center.x - load_radius, center.x + load_radius + 1):
        for z in range(center.y - load_radius, center.y + load_radius + 1):
            var coordinate := Vector2i(x, z)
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
