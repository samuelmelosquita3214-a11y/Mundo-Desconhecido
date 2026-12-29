extends Node3D
class_name FirstPersonViewmodel

@export_range(0.1, 20.0, 0.1) var animation_smoothing: float = 10.0

@onready var player: ExplorationPlayer = get_node_or_null("../../..") as ExplorationPlayer

var _left_arm: Node3D
var _right_arm: Node3D
var _animation_time: float = 0.0


func _ready() -> void:
    _left_arm = _create_arm("LeftArm", -1.0)
    _right_arm = _create_arm("RightArm", 1.0)
    add_child(_left_arm)
    add_child(_right_arm)


func _process(delta: float) -> void:
    if player == null:
        return

    var speed_ratio: float = float(player.get_camera_speed_ratio())
    var movement_state: String = player.get_debug_state_name()
    _animation_time += delta * lerpf(4.5, 12.0, clampf(speed_ratio, 0.0, 1.0))

    var left_position: Vector3 = Vector3(-0.34, -0.39, -0.54)
    var right_position: Vector3 = Vector3(0.34, -0.39, -0.54)
    var left_rotation: Vector3 = Vector3(0.0, 0.0, 0.48)
    var right_rotation: Vector3 = Vector3(0.0, 0.0, -0.48)

    var run_swing: float = sin(_animation_time) * speed_ratio * 0.08
    left_rotation.z += run_swing
    right_rotation.z -= run_swing
    left_position.y += absf(run_swing) * 0.35
    right_position.y += absf(run_swing) * 0.35

    match movement_state:
        "jump":
            left_position.y += 0.14
            right_position.y += 0.14
            left_position.z -= 0.08
            right_position.z -= 0.08
            left_rotation.z += 0.34
            right_rotation.z -= 0.34
        "fall":
            left_position.y += 0.08
            right_position.y += 0.08
            left_rotation.z += 0.52
            right_rotation.z -= 0.52
        "slide":
            left_position.y -= 0.16
            right_position.y -= 0.16
            left_position.z += 0.12
            right_position.z += 0.12
            left_rotation.z += 0.42
            right_rotation.z -= 0.42
        "vault", "mantle":
            left_position.y += 0.17
            right_position.y += 0.17
            left_position.z -= 0.28
            right_position.z -= 0.28
            left_rotation.x = -0.85
            right_rotation.x = -0.85
        "landing":
            left_position.y -= 0.06
            right_position.y -= 0.06

    var blend: float = 1.0 - exp(-animation_smoothing * delta)
    _left_arm.position = _left_arm.position.lerp(left_position, blend)
    _right_arm.position = _right_arm.position.lerp(right_position, blend)
    _left_arm.rotation = _left_arm.rotation.lerp(left_rotation, blend)
    _right_arm.rotation = _right_arm.rotation.lerp(right_rotation, blend)


func _create_arm(arm_name: String, side: float) -> Node3D:
    var arm_root: Node3D = Node3D.new()
    arm_root.name = arm_name
    arm_root.position = Vector3(side * 0.34, -0.39, -0.54)
    arm_root.rotation.z = -side * 0.48

    var arm_mesh: CapsuleMesh = CapsuleMesh.new()
    arm_mesh.radius = 0.065
    arm_mesh.height = 0.42
    arm_mesh.radial_segments = 6
    arm_mesh.rings = 3

    var arm_material: StandardMaterial3D = StandardMaterial3D.new()
    arm_material.albedo_color = Color(0.22, 0.28, 0.34, 1.0)
    arm_material.roughness = 0.9

    var forearm: MeshInstance3D = MeshInstance3D.new()
    forearm.name = "Forearm"
    forearm.mesh = arm_mesh
    forearm.material_override = arm_material
    forearm.position = Vector3(0.0, -0.17, 0.0)
    forearm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    arm_root.add_child(forearm)

    var hand_mesh: SphereMesh = SphereMesh.new()
    hand_mesh.radius = 0.075
    hand_mesh.height = 0.15
    hand_mesh.radial_segments = 6
    hand_mesh.rings = 3

    var hand: MeshInstance3D = MeshInstance3D.new()
    hand.name = "Hand"
    hand.mesh = hand_mesh
    hand.material_override = arm_material
    hand.position = Vector3(0.0, -0.38, -0.015)
    hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    arm_root.add_child(hand)

    return arm_root
