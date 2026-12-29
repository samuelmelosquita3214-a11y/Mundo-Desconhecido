extends Node3D
class_name ParkourTestSandbox

const FLOOR_Y: float = 24.5
const PLAYER_SPAWN: Vector3 = Vector3(0.0, FLOOR_Y + 0.95, 5.0)

@onready var _player: ExplorationPlayer = get_parent().get_node_or_null("Player") as ExplorationPlayer


func _ready() -> void:
    _build_test_platform()
    _build_vault_obstacle()
    _build_mantle_platform()
    _build_wall_run_lane()
    _build_rail()
    if _player != null:
        _player.set_test_spawn(PLAYER_SPAWN)


func _build_test_platform() -> void:
    _create_box(
        "TestFloor",
        Vector3(0.0, FLOOR_Y - 0.5, -11.0),
        Vector3(54.0, 1.0, 52.0),
        Color(0.24, 0.30, 0.27),
        true
    )
    _create_label("SANDBOX DE PARKOUR", Vector3(0.0, FLOOR_Y + 0.15, 10.0))


func _build_vault_obstacle() -> void:
    # Base alinhada ao topo do piso (FLOOR_Y); altura útil de 0,96 m.
    _create_box(
        "VaultObstacle",
        Vector3(0.0, FLOOR_Y + 0.48, -5.0),
        Vector3(3.2, 0.96, 0.65),
        Color(0.78, 0.52, 0.22),
        true
    )
    _create_label("VAULT  |  AÇÃO (E)", Vector3(0.0, FLOOR_Y + 1.55, -5.0))


func _build_mantle_platform() -> void:
    # Plataforma de 1,8 m de altura, apoiada no piso e profunda o bastante
    # para o detector encontrar uma superfície de aterrissagem no topo.
    _create_box(
        "MantlePlatform",
        Vector3(0.0, FLOOR_Y + 0.9, -12.0),
        Vector3(4.0, 1.8, 4.5),
        Color(0.30, 0.53, 0.72),
        true
    )
    _create_label("MANTLE  |  AÇÃO (E)", Vector3(0.0, FLOOR_Y + 2.05, -12.0))


func _build_wall_run_lane() -> void:
    _create_box(
        "WallRunWall",
        Vector3(1.05, FLOOR_Y + 1.8, -22.0),
        Vector3(0.45, 3.6, 10.0),
        Color(0.52, 0.34, 0.62),
        true
    )
    _create_label("WALL RUN  |  SALTE + SPRINT", Vector3(0.0, FLOOR_Y + 2.8, -22.0))


func _build_rail() -> void:
    var rail_area: Area3D = Area3D.new()
    rail_area.name = "ParkourRail"
    rail_area.position = Vector3(0.0, FLOOR_Y + 1.6, -32.0)
    rail_area.collision_layer = 1
    rail_area.collision_mask = 0
    rail_area.add_to_group("parkour_rail")

    var rail_collision: CollisionShape3D = CollisionShape3D.new()
    var rail_shape: BoxShape3D = BoxShape3D.new()
    rail_shape.size = Vector3(0.45, 0.55, 8.0)
    rail_collision.shape = rail_shape
    rail_area.add_child(rail_collision)
    add_child(rail_area)

    var rail_visual: MeshInstance3D = MeshInstance3D.new()
    rail_visual.name = "RailVisual"
    var rail_mesh: BoxMesh = BoxMesh.new()
    rail_mesh.size = rail_shape.size
    rail_visual.mesh = rail_mesh
    var rail_material: StandardMaterial3D = StandardMaterial3D.new()
    rail_material.albedo_color = Color(0.92, 0.72, 0.24)
    rail_material.metallic = 0.35
    rail_visual.material_override = rail_material
    rail_area.add_child(rail_visual)
    _create_label("RAIL RUN  |  AÇÃO (E)", Vector3(0.0, FLOOR_Y + 2.7, -32.0))


func _create_box(
    node_name: String,
    box_position: Vector3,
    box_size: Vector3,
    color: Color,
    with_collision: bool
) -> void:
    var root: Node3D = Node3D.new()
    root.name = node_name
    root.position = box_position
    add_child(root)

    var mesh_instance: MeshInstance3D = MeshInstance3D.new()
    var box_mesh: BoxMesh = BoxMesh.new()
    box_mesh.size = box_size
    mesh_instance.mesh = box_mesh
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.86
    mesh_instance.material_override = material
    root.add_child(mesh_instance)

    if with_collision:
        var body: StaticBody3D = StaticBody3D.new()
        body.name = "CollisionBody"
        var collision: CollisionShape3D = CollisionShape3D.new()
        var shape: BoxShape3D = BoxShape3D.new()
        shape.size = box_size
        collision.shape = shape
        body.add_child(collision)
        root.add_child(body)


func _create_label(label_text: String, label_position: Vector3) -> void:
    var label: Label3D = Label3D.new()
    label.text = label_text
    label.position = label_position
    label.font_size = 30
    label.outline_size = 6
    label.modulate = Color(1.0, 0.94, 0.72)
    add_child(label)
