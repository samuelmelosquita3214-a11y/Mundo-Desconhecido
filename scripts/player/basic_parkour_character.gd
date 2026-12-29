extends Node3D
class_name BasicParkourCharacter

@export var body_color: Color = Color(0.16, 0.38, 0.72, 1.0)
@export var pants_color: Color = Color(0.12, 0.16, 0.22, 1.0)
@export var skin_color: Color = Color(0.78, 0.58, 0.43, 1.0)
@export var accent_color: Color = Color(0.92, 0.72, 0.24, 1.0)

@onready var _player: CharacterBody3D = get_parent() as CharacterBody3D

var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _walk_clock: float = 0.0


func _ready() -> void:
    _build_character()


func _process(delta: float) -> void:
    if _player == null:
        return

    var horizontal_speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
    var movement_weight: float = clampf(horizontal_speed / 4.5, 0.0, 1.0)
    if _player.is_on_floor() and movement_weight > 0.05:
        _walk_clock += delta * lerpf(5.0, 10.0, movement_weight)
    var swing: float = sin(_walk_clock) * 0.62 * movement_weight
    var target_left_arm: float = swing
    var target_right_arm: float = -swing
    var target_left_leg: float = -swing
    var target_right_leg: float = swing

    if not _player.is_on_floor():
        target_left_arm = -0.55
        target_right_arm = -0.55
        target_left_leg = 0.22
        target_right_leg = -0.22

    var blend: float = 1.0 - exp(-12.0 * delta)
    _left_arm.rotation.x = lerpf(_left_arm.rotation.x, target_left_arm, blend)
    _right_arm.rotation.x = lerpf(_right_arm.rotation.x, target_right_arm, blend)
    _left_leg.rotation.x = lerpf(_left_leg.rotation.x, target_left_leg, blend)
    _right_leg.rotation.x = lerpf(_right_leg.rotation.x, target_right_leg, blend)


func _build_character() -> void:
    var torso: MeshInstance3D = _create_capsule(
        "Torso", 0.27, 0.92, Vector3(0.0, 0.05, 0.0), body_color
    )
    add_child(torso)

    var chest: MeshInstance3D = _create_box(
        "ChestAccent", Vector3(0.34, 0.16, 0.29),
        Vector3(0.0, 0.22, -0.015), accent_color
    )
    add_child(chest)

    var head: MeshInstance3D = _create_sphere(
        "Head", 0.205, Vector3(0.0, 0.72, 0.0), skin_color
    )
    add_child(head)

    var hair: MeshInstance3D = _create_sphere(
        "Hair", 0.212, Vector3(0.0, 0.81, 0.025), Color(0.12, 0.085, 0.06, 1.0)
    )
    hair.scale = Vector3(1.0, 0.55, 1.0)
    add_child(hair)

    _left_arm = _create_limb_pivot("LeftArm", Vector3(-0.34, 0.28, 0.0))
    _right_arm = _create_limb_pivot("RightArm", Vector3(0.34, 0.28, 0.0))
    _left_leg = _create_limb_pivot("LeftLeg", Vector3(-0.14, -0.38, 0.0))
    _right_leg = _create_limb_pivot("RightLeg", Vector3(0.14, -0.38, 0.0))

    _add_limb_mesh(_left_arm, "ArmMesh", 0.105, 0.62, body_color)
    _add_limb_mesh(_right_arm, "ArmMesh", 0.105, 0.62, body_color)
    _add_limb_mesh(_left_leg, "LegMesh", 0.13, 0.72, pants_color)
    _add_limb_mesh(_right_leg, "LegMesh", 0.13, 0.72, pants_color)

    add_child(_left_arm)
    add_child(_right_arm)
    add_child(_left_leg)
    add_child(_right_leg)

    var left_shoe: MeshInstance3D = _create_box(
        "LeftShoe", Vector3(0.24, 0.13, 0.36),
        Vector3(-0.14, -0.78, -0.055), Color(0.08, 0.09, 0.11, 1.0)
    )
    var right_shoe: MeshInstance3D = _create_box(
        "RightShoe", Vector3(0.24, 0.13, 0.36),
        Vector3(0.14, -0.78, -0.055), Color(0.08, 0.09, 0.11, 1.0)
    )
    add_child(left_shoe)
    add_child(right_shoe)


func _create_limb_pivot(node_name: String, pivot_position: Vector3) -> Node3D:
    var pivot: Node3D = Node3D.new()
    pivot.name = node_name
    pivot.position = pivot_position
    return pivot


func _add_limb_mesh(
    parent: Node3D,
    mesh_name: String,
    radius: float,
    height: float,
    color: Color
) -> void:
    var limb: MeshInstance3D = _create_capsule(
        mesh_name, radius, height, Vector3(0.0, -height * 0.5, 0.0), color
    )
    parent.add_child(limb)


func _create_capsule(
    mesh_name: String,
    radius: float,
    height: float,
    mesh_position: Vector3,
    color: Color
) -> MeshInstance3D:
    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.name = mesh_name
    var capsule: CapsuleMesh = CapsuleMesh.new()
    capsule.radius = radius
    capsule.height = height
    instance.mesh = capsule
    instance.position = mesh_position
    instance.material_override = _make_material(color)
    return instance


func _create_sphere(
    mesh_name: String,
    radius: float,
    mesh_position: Vector3,
    color: Color
) -> MeshInstance3D:
    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.name = mesh_name
    var sphere: SphereMesh = SphereMesh.new()
    sphere.radius = radius
    sphere.height = radius * 2.0
    sphere.radial_segments = 12
    sphere.rings = 8
    instance.mesh = sphere
    instance.position = mesh_position
    instance.material_override = _make_material(color)
    return instance


func _create_box(
    mesh_name: String,
    box_size: Vector3,
    mesh_position: Vector3,
    color: Color
) -> MeshInstance3D:
    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.name = mesh_name
    var box: BoxMesh = BoxMesh.new()
    box.size = box_size
    instance.mesh = box
    instance.position = mesh_position
    instance.material_override = _make_material(color)
    return instance


func _make_material(color: Color) -> StandardMaterial3D:
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.82
    return material
