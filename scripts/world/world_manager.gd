extends Node3D
class_name WorldManager

## Streams a small ring of procedural regions around the player.
## Region coordinates are deterministic, so revisiting an area recreates it consistently.

@export var region_size: float = 64.0
@export_range(1, 4, 1) var load_radius: int = 1
@export var update_interval: float = 0.35
@export var terrain_resolution: int = 16

@onready var player: CharacterBody3D = get_node_or_null("Player") as CharacterBody3D

var _regions: Dictionary[Vector2i, Node3D] = {}
var _update_timer: float = 0.0
var _last_center: Vector2i = Vector2i(999999, 999999)

func _ready() -> void:
    if player == null:
        push_error("WorldManager: nó Player não foi encontrado.")
        return
    _refresh_regions()

func _process(delta: float) -> void:
    if player == null:
        return
    _update_timer += delta
    if _update_timer < update_interval:
        return
    _update_timer = 0.0
    var center: Vector2i = _world_to_region(player.global_position)
    if center != _last_center:
        _refresh_regions()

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
    var required: Dictionary[Vector2i, bool] = {}

    for x in range(center.x - load_radius, center.x + load_radius + 1):
        for z in range(center.y - load_radius, center.y + load_radius + 1):
            var coordinate := Vector2i(x, z)
            required[coordinate] = true
            if not _regions.has(coordinate):
                _create_region(coordinate)

    var obsolete: Array[Vector2i] = []
    for key: Vector2i in _regions:
        if not required.has(key):
            obsolete.append(key)
    for key: Vector2i in obsolete:
        var region: Node3D = _regions[key]
        _regions.erase(key)
        region.queue_free()

func _create_region(coordinate: Vector2i) -> void:
    var region := Node3D.new()
    region.name = "Region_%d_%d" % [coordinate.x, coordinate.y]
    region.position = Vector3(
        float(coordinate.x) * region_size,
        0.0,
        float(coordinate.y) * region_size
    )
    add_child(region)
    var region_script := preload("res://scripts/world/world_region.gd")
    region.set_script(region_script)
    region.configure(coordinate, region_size, terrain_resolution)
    _regions[coordinate] = region
