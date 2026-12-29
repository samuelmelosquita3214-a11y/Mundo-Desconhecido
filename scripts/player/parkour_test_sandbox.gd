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
    _build_interactable_objects()

    _build_urban_skyline()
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


func _build_urban_skyline() -> void:
    # Cenário urbano de fundo: edifícios fora da área jogável, sem colisões.
    # A silhueta em camadas dá profundidade sem bloquear as rotas de parkour.
    var building_positions: Array[Vector3] = [
        Vector3(-25.0, 8.0, -5.0),
        Vector3(-29.0, 11.0, -17.0),
        Vector3(-24.0, 7.0, -30.0),
        Vector3(25.0, 9.0, -7.0),
        Vector3(30.0, 12.0, -20.0),
        Vector3(25.0, 8.0, -33.0),
        Vector3(-12.0, 10.0, -45.0),
        Vector3(8.0, 13.0, -47.0),
        Vector3(20.0, 7.0, -46.0)
    ]
    var building_sizes: Array[Vector3] = [
        Vector3(7.0, 16.0, 8.0),
        Vector3(8.0, 22.0, 9.0),
        Vector3(9.0, 14.0, 8.0),
        Vector3(8.0, 18.0, 8.0),
        Vector3(9.0, 24.0, 9.0),
        Vector3(8.0, 16.0, 8.0),
        Vector3(10.0, 20.0, 8.0),
        Vector3(9.0, 26.0, 9.0),
        Vector3(8.0, 14.0, 8.0)
    ]
    var facade_colors: Array[Color] = [
        Color(0.16, 0.22, 0.30),
        Color(0.22, 0.25, 0.32),
        Color(0.28, 0.24, 0.22),
        Color(0.15, 0.25, 0.31),
        Color(0.24, 0.27, 0.34),
        Color(0.30, 0.23, 0.20),
        Color(0.19, 0.25, 0.31),
        Color(0.22, 0.24, 0.30),
        Color(0.27, 0.25, 0.23)
    ]

    for index: int in range(building_positions.size()):
        _create_city_building(
            "CityBuilding_%02d" % index,
            building_positions[index],
            building_sizes[index],
            facade_colors[index],
            index
        )

    _create_rooftop_dressing()


func _create_city_building(
    building_name: String,
    building_position: Vector3,
    building_size: Vector3,
    facade_color: Color,
    variant: int
) -> void:
    var root: Node3D = Node3D.new()
    root.name = building_name
    root.position = building_position
    add_child(root)

    var body_mesh: MeshInstance3D = MeshInstance3D.new()
    var body_box: BoxMesh = BoxMesh.new()
    body_box.size = building_size
    body_mesh.mesh = body_box
    var facade: StandardMaterial3D = StandardMaterial3D.new()
    facade.albedo_color = facade_color
    facade.roughness = 0.92
    facade.metallic = 0.08
    body_mesh.material_override = facade
    root.add_child(body_mesh)

    var roof_mesh: MeshInstance3D = MeshInstance3D.new()
    roof_mesh.position.y = building_size.y * 0.5 + 0.12
    var roof_box: BoxMesh = BoxMesh.new()
    roof_box.size = Vector3(building_size.x + 0.35, 0.24, building_size.z + 0.35)
    roof_mesh.mesh = roof_box
    var roof_material: StandardMaterial3D = StandardMaterial3D.new()
    roof_material.albedo_color = Color(0.10, 0.13, 0.17)
    roof_material.roughness = 0.78
    roof_mesh.material_override = roof_material
    root.add_child(roof_mesh)

    # Janelas em faixas regulares, com emissão suave para leitura à distância.
    var window_material: StandardMaterial3D = StandardMaterial3D.new()
    window_material.albedo_color = Color(0.62, 0.76, 0.86)
    window_material.emission_enabled = true
    window_material.emission = Color(0.20, 0.32, 0.42)
    window_material.emission_energy_multiplier = 0.55
    window_material.roughness = 0.28
    var window_width: float = 0.72
    var window_height: float = 0.92
    var columns: int = maxi(2, int(building_size.x / 1.45))
    var rows: int = maxi(2, int(building_size.y / 2.5))
    var front_z: float = -building_size.z * 0.5 - 0.025
    for row_index: int in range(rows):
        for column_index: int in range(columns):
            var window: MeshInstance3D = MeshInstance3D.new()
            var window_box: BoxMesh = BoxMesh.new()
            window_box.size = Vector3(window_width, window_height, 0.06)
            window.mesh = window_box
            window.position = Vector3(
                -building_size.x * 0.5 + (float(column_index) + 0.75) * building_size.x / float(columns),
                -building_size.y * 0.5 + 1.5 + float(row_index) * 2.25,
                front_z
            )
            window.material_override = window_material
            root.add_child(window)

    var rooftop_unit: MeshInstance3D = MeshInstance3D.new()
    rooftop_unit.position = Vector3(0.0, building_size.y * 0.5 + 0.72, 0.0)
    var unit_box: BoxMesh = BoxMesh.new()
    unit_box.size = Vector3(1.8 + float(variant % 3) * 0.35, 1.2, 1.5)
    rooftop_unit.mesh = unit_box
    var unit_material: StandardMaterial3D = StandardMaterial3D.new()
    unit_material.albedo_color = Color(0.34, 0.38, 0.40)
    unit_material.metallic = 0.42
    unit_material.roughness = 0.62
    rooftop_unit.material_override = unit_material
    root.add_child(rooftop_unit)


func _create_rooftop_dressing() -> void:
    # Elementos visuais de cobertura para dar escala e identidade ao percurso.
    var vent_material: StandardMaterial3D = StandardMaterial3D.new()
    vent_material.albedo_color = Color(0.20, 0.24, 0.27)
    vent_material.metallic = 0.48
    vent_material.roughness = 0.58

    var accent_material: StandardMaterial3D = StandardMaterial3D.new()
    accent_material.albedo_color = Color(0.08, 0.46, 0.58)
    accent_material.emission_enabled = true
    accent_material.emission = Color(0.02, 0.18, 0.24)
    accent_material.emission_energy_multiplier = 0.8

    var dressing_positions: Array[Vector3] = [
        Vector3(-15.0, 0.45, 1.0),
        Vector3(15.0, 0.55, 0.0),
        Vector3(-15.0, 0.65, -29.0),
        Vector3(15.0, 0.5, -29.0),
        Vector3(-9.0, 0.4, -35.0),
        Vector3(10.0, 0.45, -35.0)
    ]
    for index: int in range(dressing_positions.size()):
        var unit: MeshInstance3D = MeshInstance3D.new()
        unit.name = "RooftopVent_%02d" % index
        unit.position = dressing_positions[index]
        var unit_box: BoxMesh = BoxMesh.new()
        unit_box.size = Vector3(1.8, 0.9 + float(index % 2) * 0.25, 1.25)
        unit.mesh = unit_box
        unit.material_override = vent_material
        add_child(unit)

        var stripe: MeshInstance3D = MeshInstance3D.new()
        stripe.position = dressing_positions[index] + Vector3(0.0, 0.0, -0.64)
        var stripe_box: BoxMesh = BoxMesh.new()
        stripe_box.size = Vector3(1.5, 0.08, 0.035)
        stripe.mesh = stripe_box
        stripe.material_override = accent_material
        add_child(stripe)


func _build_interactable_objects() -> void:
    _create_interactable_prop(
        "DemoSwitch",
        Vector3(-12.0, 1.05, -2.0),
        Vector3(0.8, 1.2, 0.22),
        Color(0.18, 0.62, 0.48),
        "Painel de energia",
        "toggle",
        false
    )
    _create_interactable_prop(
        "DemoDoor",
        Vector3(12.0, 1.15, -2.0),
        Vector3(1.0, 2.2, 0.18),
        Color(0.42, 0.48, 0.58),
        "Porta de teste",
        "open",
        true
    )
    _create_interactable_prop(
        "DemoCarryCrate",
        Vector3(4.5, 0.32, -1.5),
        Vector3(0.55, 0.55, 0.55),
        Color(0.62, 0.42, 0.24),
        "Caixa transportável",
        "pickup",
        false
    )
    _create_interactable_prop(
        "DemoTerminal",
        Vector3(-12.0, 1.0, -18.0),
        Vector3(0.9, 1.0, 0.22),
        Color(0.68, 0.48, 0.18),
        "Terminal de ativação",
        "activate",
        false
    )


func _create_interactable_prop(
    node_name: String,
    prop_position: Vector3,
    prop_size: Vector3,
    color: Color,
    label_text: String,
    interaction_mode: String,
    use_hinge: bool
) -> void:
    var prop: Node3D = Node3D.new()
    prop.name = node_name
    prop.position = prop_position
    prop.set_script(load("res://scripts/player/world_interactable.gd"))
    prop.set("interaction_label", label_text)
    prop.set("interaction_mode", interaction_mode)
    add_child(prop)

    var visual: MeshInstance3D = MeshInstance3D.new()
    visual.name = "Visual"
    var mesh: BoxMesh = BoxMesh.new()
    mesh.size = prop_size
    visual.mesh = mesh
    visual.position.x = prop_size.x * 0.5 if use_hinge else 0.0
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.72
    visual.material_override = material
    prop.add_child(visual)

    var body: StaticBody3D = StaticBody3D.new()
    body.name = "CollisionBody"
    body.collision_layer = 1
    body.collision_mask = 1
    var collision: CollisionShape3D = CollisionShape3D.new()
    var shape: BoxShape3D = BoxShape3D.new()
    shape.size = prop_size
    collision.shape = shape
    collision.position.x = prop_size.x * 0.5 if use_hinge else 0.0
    body.add_child(collision)
    prop.add_child(body)

    var label: Label3D = Label3D.new()
    label.text = label_text.to_upper() + "  |  E / USAR"
    label.position = Vector3(0.0, prop_size.y * 0.5 + 0.35, 0.0)
    label.font_size = 20
    label.outline_size = 4
    label.modulate = Color(1.0, 0.94, 0.72)
    prop.add_child(label)
