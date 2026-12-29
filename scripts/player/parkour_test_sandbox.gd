extends Node3D
class_name ParkourTestSandbox

const FLOOR_Y: float = 0.0
const PLAYER_SPAWN: Vector3 = Vector3(0.0, FLOOR_Y + 0.95, 2.5)

@onready var _player: ExplorationPlayer = get_parent().get_node_or_null("Player") as ExplorationPlayer


func _ready() -> void:
    _build_test_platform()
    _build_boundaries()
    _build_start_finish_gates()
    _build_vault_obstacle()
    _build_mantle_platform()
    _build_wall_run_lane()
    _build_rail()
    _build_slide_lane()
    _build_jump_lane()
    _build_directional_obstacle_field()
    if _player != null:
        _player.set_test_spawn(PLAYER_SPAWN)



func _build_start_finish_gates() -> void:
    _create_box("StartGateLeft", Vector3(-2.0, 1.8, 1.35), Vector3(0.22, 3.6, 0.24), Color(0.12, 0.58, 0.88), false)
    _create_box("StartGateRight", Vector3(2.0, 1.8, 1.35), Vector3(0.22, 3.6, 0.24), Color(0.12, 0.58, 0.88), false)
    _create_box("StartGateTop", Vector3(0.0, 3.5, 1.35), Vector3(4.2, 0.22, 0.24), Color(0.12, 0.58, 0.88), false)
    _create_label("INÍCIO  |  ENTRE NO PORTAL", Vector3(0.0, 4.0, 1.35))
    _create_run_trigger("RunStartTrigger", "run_start", Vector3(0.0, 1.0, 1.35))

    _create_box("FinishGateLeft", Vector3(-2.0, 1.8, -35.2), Vector3(0.22, 3.6, 0.24), Color(0.24, 0.72, 0.48), false)
    _create_box("FinishGateRight", Vector3(2.0, 1.8, -35.2), Vector3(0.22, 3.6, 0.24), Color(0.24, 0.72, 0.48), false)
    _create_box("FinishGateTop", Vector3(0.0, 3.5, -35.2), Vector3(4.2, 0.22, 0.24), Color(0.24, 0.72, 0.48), false)
    _create_label("FINAL  |  CONCLUA O PERCURSO", Vector3(0.0, 4.0, -35.2))
    _create_run_trigger("RunFinishTrigger", "run_finish", Vector3(0.0, 1.0, -35.2))


func _create_run_trigger(trigger_name: String, group_name: String, trigger_position: Vector3) -> void:
    var trigger: Area3D = Area3D.new()
    trigger.name = trigger_name
    trigger.position = trigger_position
    trigger.collision_layer = 0
    trigger.collision_mask = 1
    trigger.monitoring = true
    trigger.add_to_group(group_name)

    var collision: CollisionShape3D = CollisionShape3D.new()
    var shape: BoxShape3D = BoxShape3D.new()
    shape.size = Vector3(4.4, 2.4, 1.2)
    collision.shape = shape
    trigger.add_child(collision)
    add_child(trigger)

func _build_test_platform() -> void:
    var floor_color: Color = Color(0.24, 0.30, 0.27)
    # Piso dividido para criar um vão real na faixa de salto automático.
    # Arena ampliada para 36 x 44 m, mantendo o vão da faixa de salto.
    _create_box("FloorLeft", Vector3(-6.2, FLOOR_Y - 0.5, -16.0), Vector3(23.6, 1.0, 44.0), floor_color, true)
    _create_box("FloorRight", Vector3(13.4, FLOOR_Y - 0.5, -16.0), Vector3(9.2, 1.0, 44.0), floor_color, true)
    _create_box("FloorFront", Vector3(0.0, FLOOR_Y - 0.5, 2.25), Vector3(36.0, 1.0, 7.5), floor_color, true)
    _create_box("FloorBack", Vector3(0.0, FLOOR_Y - 0.5, -32.75), Vector3(36.0, 1.0, 10.5), floor_color, true)
    _create_label("ARENA DE TESTE  |  36 x 44 m", Vector3(0.0, FLOOR_Y + 0.12, 3.45))


func _build_boundaries() -> void:
    var boundary_color: Color = Color(0.16, 0.20, 0.22)
    _create_box("NorthBoundary", Vector3(0.0, 0.55, 6.22), Vector3(36.0, 1.1, 0.45), boundary_color, true)
    _create_box("SouthBoundary", Vector3(0.0, 0.55, -38.22), Vector3(36.0, 1.1, 0.45), boundary_color, true)
    _create_box("WestBoundary", Vector3(-17.72, 0.55, -16.0), Vector3(0.45, 1.1, 44.0), boundary_color, true)
    _create_box("EastBoundary", Vector3(17.72, 0.55, -16.0), Vector3(0.45, 1.1, 44.0), boundary_color, true)


func _build_vault_obstacle() -> void:
    _create_box("VaultObstacle", Vector3(0.0, FLOOR_Y + 0.48, -3.5), Vector3(3.2, 0.96, 0.65), Color(0.78, 0.52, 0.22), true)
    _create_label("VAULT AUTOMÁTICO", Vector3(0.0, FLOOR_Y + 1.55, -3.5))


func _build_mantle_platform() -> void:
    _create_box("MantlePlatform", Vector3(0.0, FLOOR_Y + 0.9, -8.5), Vector3(4.0, 1.8, 3.2), Color(0.30, 0.53, 0.72), true)
    _create_label("MANTLE AUTOMÁTICO", Vector3(0.0, FLOOR_Y + 2.05, -8.5))


func _build_wall_run_lane() -> void:
    _create_box("WallRunWall", Vector3(1.05, FLOOR_Y + 1.8, -15.5), Vector3(0.45, 3.6, 6.0), Color(0.52, 0.34, 0.62), true)
    _create_label("WALL RUN AUTOMÁTICO  |  CORRER", Vector3(0.0, FLOOR_Y + 2.8, -15.5))


func _build_rail() -> void:
    var rail_area: Area3D = Area3D.new()
    rail_area.name = "ParkourRail"
    rail_area.position = Vector3(0.0, FLOOR_Y + 1.6, -23.5)
    rail_area.collision_layer = 1
    rail_area.collision_mask = 0
    rail_area.add_to_group("parkour_rail")

    var rail_collision: CollisionShape3D = CollisionShape3D.new()
    var rail_shape: BoxShape3D = BoxShape3D.new()
    rail_shape.size = Vector3(0.45, 0.55, 5.0)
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
    rail_material.metallic = 0.25
    rail_visual.material_override = rail_material
    rail_area.add_child(rail_visual)
    _create_label("RAIL RUN AUTOMÁTICO  |  CORRER", Vector3(0.0, FLOOR_Y + 2.7, -23.5))


func _build_slide_lane() -> void:
    var lane_x: float = -7.0
    _create_box("SlideGateLeft", Vector3(lane_x - 0.95, 0.65, -5.0), Vector3(0.3, 1.3, 0.35), Color(0.30, 0.55, 0.46), true)
    _create_box("SlideGateRight", Vector3(lane_x + 0.95, 0.65, -5.0), Vector3(0.3, 1.3, 0.35), Color(0.30, 0.55, 0.46), true)
    _create_box("SlideGateTop", Vector3(lane_x, 1.28, -5.0), Vector3(2.2, 0.22, 0.45), Color(0.38, 0.68, 0.54), true)
    _create_label("SLIDE", Vector3(lane_x, 1.8, -5.0))


func _build_jump_lane() -> void:
    _create_box("JumpLandingOne", Vector3(7.0, 0.10, -4.5), Vector3(2.4, 0.20, 2.2), Color(0.62, 0.48, 0.30), true)
    _create_box("JumpLandingTwo", Vector3(7.0, 0.10, -9.0), Vector3(2.4, 0.20, 2.2), Color(0.68, 0.54, 0.34), true)
    _create_box("JumpLandingThree", Vector3(7.0, 0.10, -13.5), Vector3(2.4, 0.20, 2.2), Color(0.74, 0.60, 0.38), true)
    _create_label("SALTO AUTOMÁTICO  |  BURACOS", Vector3(7.0, 1.55, -9.0))


func _build_directional_obstacle_field() -> void:
    # Caixas distribuídas em posições e rotações variadas para testar
    # aproximações por todos os lados, inclusive em diagonais.
    var positions: Array[Vector3] = [
        Vector3(-12.0, FLOOR_Y + 0.42, -8.0),
        Vector3(12.0, FLOOR_Y + 0.55, -8.0),
        Vector3(-12.0, FLOOR_Y + 0.85, -22.0),
        Vector3(12.0, FLOOR_Y + 0.72, -22.0),
        Vector3(-5.0, FLOOR_Y + 0.48, -31.0),
        Vector3(5.0, FLOOR_Y + 0.62, -31.0)
    ]
    var sizes: Array[Vector3] = [
        Vector3(2.6, 0.84, 0.65),
        Vector3(3.0, 1.1, 0.75),
        Vector3(2.8, 1.7, 0.8),
        Vector3(3.2, 1.44, 0.7),
        Vector3(2.4, 0.96, 0.65),
        Vector3(2.8, 1.24, 0.7)
    ]
    var rotations: Array[float] = [0.0, PI * 0.5, PI, -PI * 0.5, PI * 0.25, -PI * 0.25]
    for index: int in range(positions.size()):
        _create_rotated_box(
            "DirectionalObstacle_%02d" % index,
            positions[index],
            sizes[index],
            rotations[index],
            Color(0.58 + float(index % 2) * 0.08, 0.43, 0.30)
        )
        _create_label("TESTE 360", positions[index] + Vector3.UP * (sizes[index].y + 0.25))


func _create_rotated_box(
    node_name: String,
    box_position: Vector3,
    box_size: Vector3,
    rotation_y: float,
    color: Color
) -> void:
    var root: Node3D = Node3D.new()
    root.name = node_name
    root.position = box_position
    root.rotation.y = rotation_y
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

    var body: StaticBody3D = StaticBody3D.new()
    body.name = "CollisionBody"
    body.collision_layer = 1
    body.collision_mask = 1
    var collision: CollisionShape3D = CollisionShape3D.new()
    var shape: BoxShape3D = BoxShape3D.new()
    shape.size = box_size
    collision.shape = shape
    body.add_child(collision)
    root.add_child(body)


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
    mesh_instance.name = "Visual"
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
        body.collision_layer = 1
        body.collision_mask = 1
        var collision: CollisionShape3D = CollisionShape3D.new()
        collision.name = "CollisionShape3D"
        var shape: BoxShape3D = BoxShape3D.new()
        shape.size = box_size
        collision.shape = shape
        body.add_child(collision)
        root.add_child(body)


func _create_label(label_text: String, label_position: Vector3) -> void:
    var label: Label3D = Label3D.new()
    label.text = label_text
    label.position = label_position
    label.font_size = 28
    label.outline_size = 5
    label.modulate = Color(1.0, 0.94, 0.72)
    add_child(label)
