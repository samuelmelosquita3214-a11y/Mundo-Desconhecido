extends Node3D
class_name StylizedParkourRig

@export_range(0.05, 0.3, 0.01) var hip_bob_amount: float = 0.055
@export_range(0.1, 1.2, 0.05) var arm_swing_amount: float = 0.72
@export_range(0.1, 1.2, 0.05) var leg_swing_amount: float = 0.78
@export_range(0.0, 0.4, 0.01) var counter_rotation_amount: float = 0.16

var _animation_clock: float = 0.0
var _gait_phase: float = 0.0
var _hips: Node3D
var _torso: Node3D
var _left_shoulder: Node3D
var _right_shoulder: Node3D
var _left_elbow: Node3D
var _right_elbow: Node3D
var _left_thigh: Node3D
var _right_thigh: Node3D
var _left_knee: Node3D
var _right_knee: Node3D


func _ready() -> void:
    _build_rig()


func update_animation(
    delta: float,
    state: StringName,
    world_velocity: Vector3,
    on_floor: bool,
    turn_inertia: float
) -> void:
    var horizontal_speed: float = Vector2(world_velocity.x, world_velocity.z).length()
    var movement_weight: float = clampf(horizontal_speed / 7.5, 0.0, 1.0)
    var running: bool = state == &"run" or state == &"sprint"
    var sprinting: bool = state == &"sprint"
    var gait_frequency: float = 8.0 if sprinting else 6.2
    if running:
        _gait_phase += delta * gait_frequency * lerpf(0.35, 1.0, movement_weight)
    else:
        _gait_phase += delta * 1.8
    _animation_clock += delta

    var gait: float = sin(_gait_phase) * movement_weight
    var opposite_gait: float = sin(_gait_phase + PI) * movement_weight
    var turn: float = clampf(turn_inertia, -1.0, 1.0)
    var bob: float = 0.0
    if on_floor and running:
        bob = absf(sin(_gait_phase * 2.0)) * hip_bob_amount * movement_weight
    elif on_floor:
        bob = sin(_animation_clock * 2.0) * 0.012

    var torso_pitch: float = -0.06 * movement_weight
    var arm_spread: float = 0.0
    var knee_fold: float = 0.0
    var crouch: float = 0.0
    var body_roll: float = -turn * 0.045
    var hip_counter: float = turn * counter_rotation_amount
    var torso_counter: float = -turn * counter_rotation_amount * 0.72

    match state:
        &"sprint":
            torso_pitch = -0.22
        &"jump", &"coyote_jump":
            arm_spread = 0.32
            knee_fold = 0.72
            torso_pitch = -0.12
        &"fall":
            arm_spread = 0.62
            knee_fold = 0.28
            torso_pitch = 0.10
        &"slide":
            crouch = 0.48
            torso_pitch = -0.72
            knee_fold = 0.95
        &"vault", &"mantle":
            torso_pitch = -0.38
            knee_fold = 0.88
            arm_spread = 0.18
        &"wall_run":
            torso_pitch = 0.18
            body_roll += 0.24
            arm_spread = 0.22
            knee_fold = 0.42
        &"rail_run":
            torso_pitch = 0.10
            arm_spread = 0.42
            knee_fold = 0.25
        &"landing":
            crouch = 0.24
            torso_pitch = -0.28
            knee_fold = 0.58
        _:
            pass

    var pose_alpha: float = 1.0 - exp(-12.0 * maxf(delta, 0.0))
    var target_hips_y: float = -0.12 + bob - crouch * 0.22
    _hips.position.y = lerpf(_hips.position.y, target_hips_y, pose_alpha)
    _smooth_node_rotation(_hips, Vector3(0.0, hip_counter, body_roll), pose_alpha)
    _smooth_node_rotation(
        _torso,
        Vector3(torso_pitch, torso_counter, -body_roll * 0.55),
        pose_alpha
    )

    var left_leg_swing: float = gait * leg_swing_amount
    var right_leg_swing: float = opposite_gait * leg_swing_amount
    _smooth_node_rotation(
        _left_thigh,
        Vector3(left_leg_swing - crouch * 0.28, 0.0, 0.0),
        pose_alpha
    )
    _smooth_node_rotation(
        _right_thigh,
        Vector3(right_leg_swing - crouch * 0.28, 0.0, 0.0),
        pose_alpha
    )

    # O personagem olha para -Z; flexão negativa em X dobra o joelho para a frente.
    var left_knee_flex: float = clampf(
        0.08 + maxf(0.0, -gait) * 0.82 + knee_fold,
        0.0,
        deg_to_rad(135.0)
    )
    var right_knee_flex: float = clampf(
        0.08 + maxf(0.0, -opposite_gait) * 0.82 + knee_fold,
        0.0,
        deg_to_rad(135.0)
    )
    _smooth_node_rotation(_left_knee, Vector3(-left_knee_flex, 0.0, 0.0), pose_alpha)
    _smooth_node_rotation(_right_knee, Vector3(-right_knee_flex, 0.0, 0.0), pose_alpha)

    _smooth_node_rotation(
        _left_shoulder,
        Vector3(-opposite_gait * arm_swing_amount - arm_spread, 0.0, 0.06 + arm_spread * 0.55),
        pose_alpha
    )
    _smooth_node_rotation(
        _right_shoulder,
        Vector3(-gait * arm_swing_amount - arm_spread, 0.0, -0.06 - arm_spread * 0.55),
        pose_alpha
    )
    _smooth_node_rotation(
        _left_elbow,
        Vector3(-0.16 - maxf(0.0, gait) * 0.42 - arm_spread * 0.35, 0.0, 0.0),
        pose_alpha
    )
    _smooth_node_rotation(
        _right_elbow,
        Vector3(-0.16 - maxf(0.0, opposite_gait) * 0.42 - arm_spread * 0.35, 0.0, 0.0),
        pose_alpha
    )


func _smooth_node_rotation(node: Node3D, target_euler: Vector3, weight: float) -> void:
    var target_rotation: Quaternion = Basis.from_euler(target_euler).get_rotation_quaternion()
    node.quaternion = node.quaternion.slerp(target_rotation, weight).normalized()


func _build_rig() -> void:
    var body_material: StandardMaterial3D = _create_material(Color(0.82, 0.58, 0.34))
    var cloth_material: StandardMaterial3D = _create_material(Color(0.12, 0.25, 0.36))
    var accent_material: StandardMaterial3D = _create_material(Color(0.88, 0.68, 0.24))
    var boot_material: StandardMaterial3D = _create_material(Color(0.10, 0.12, 0.14))

    _hips = _create_pivot(self, &"Hips", Vector3(0.0, -0.12, 0.0))
    _add_sphere(_hips, &"Pelvis", Vector3.ZERO, 0.25, cloth_material, Vector3(1.25, 0.72, 0.9))

    _torso = _create_pivot(_hips, &"Torso", Vector3(0.0, 0.30, 0.0))
    _add_capsule(_torso, &"Chest", Vector3(0.0, 0.10, 0.0), 0.22, 0.68, cloth_material)
    _add_sphere(_torso, &"Head", Vector3(0.0, 0.58, 0.0), 0.17, body_material, Vector3(0.92, 1.08, 0.92))
    _add_box(_torso, &"ChestMark", Vector3(0.0, 0.18, -0.205), Vector3(0.12, 0.22, 0.025), accent_material)

    _left_shoulder = _create_pivot(_torso, &"LeftShoulder", Vector3(-0.27, 0.34, 0.0))
    _right_shoulder = _create_pivot(_torso, &"RightShoulder", Vector3(0.27, 0.34, 0.0))
    _add_capsule(_left_shoulder, &"UpperArm", Vector3(0.0, -0.19, 0.0), 0.085, 0.46, body_material)
    _add_capsule(_right_shoulder, &"UpperArm", Vector3(0.0, -0.19, 0.0), 0.085, 0.46, body_material)

    _left_elbow = _create_pivot(_left_shoulder, &"LeftElbow", Vector3(0.0, -0.37, 0.0))
    _right_elbow = _create_pivot(_right_shoulder, &"RightElbow", Vector3(0.0, -0.37, 0.0))
    _add_capsule(_left_elbow, &"Forearm", Vector3(0.0, -0.16, 0.0), 0.072, 0.38, body_material)
    _add_capsule(_right_elbow, &"Forearm", Vector3(0.0, -0.16, 0.0), 0.072, 0.38, body_material)
    _add_sphere(_left_elbow, &"Hand", Vector3(0.0, -0.36, 0.0), 0.075, accent_material, Vector3.ONE)
    _add_sphere(_right_elbow, &"Hand", Vector3(0.0, -0.36, 0.0), 0.075, accent_material, Vector3.ONE)

    _left_thigh = _create_pivot(_hips, &"LeftThigh", Vector3(-0.13, 0.02, 0.0))
    _right_thigh = _create_pivot(_hips, &"RightThigh", Vector3(0.13, 0.02, 0.0))
    _add_capsule(_left_thigh, &"UpperLeg", Vector3(0.0, -0.21, 0.0), 0.11, 0.50, cloth_material)
    _add_capsule(_right_thigh, &"UpperLeg", Vector3(0.0, -0.21, 0.0), 0.11, 0.50, cloth_material)

    _left_knee = _create_pivot(_left_thigh, &"LeftKnee", Vector3(0.0, -0.38, 0.0))
    _right_knee = _create_pivot(_right_thigh, &"RightKnee", Vector3(0.0, -0.38, 0.0))
    _add_capsule(_left_knee, &"LowerLeg", Vector3(0.0, -0.14, 0.0), 0.085, 0.43, body_material)
    _add_capsule(_right_knee, &"LowerLeg", Vector3(0.0, -0.14, 0.0), 0.085, 0.43, body_material)
    _add_box(_left_knee, &"Boot", Vector3(0.0, -0.34, -0.045), Vector3(0.19, 0.14, 0.32), boot_material)
    _add_box(_right_knee, &"Boot", Vector3(0.0, -0.34, -0.045), Vector3(0.19, 0.14, 0.32), boot_material)


func _create_pivot(parent: Node3D, node_name: StringName, pivot_position: Vector3) -> Node3D:
    var pivot: Node3D = Node3D.new()
    pivot.name = node_name
    pivot.position = pivot_position
    parent.add_child(pivot)
    return pivot


func _create_material(color: Color) -> StandardMaterial3D:
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.82
    return material


func _add_capsule(
    parent: Node3D,
    node_name: StringName,
    mesh_position: Vector3,
    radius: float,
    height: float,
    material: StandardMaterial3D
) -> MeshInstance3D:
    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.name = node_name
    var capsule: CapsuleMesh = CapsuleMesh.new()
    capsule.radius = radius
    capsule.height = height
    instance.mesh = capsule
    instance.position = mesh_position
    instance.material_override = material
    parent.add_child(instance)
    return instance


func _add_sphere(
    parent: Node3D,
    node_name: StringName,
    mesh_position: Vector3,
    radius: float,
    material: StandardMaterial3D,
    mesh_scale: Vector3
) -> MeshInstance3D:
    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.name = node_name
    var sphere: SphereMesh = SphereMesh.new()
    sphere.radius = radius
    sphere.height = radius * 2.0
    instance.mesh = sphere
    instance.position = mesh_position
    instance.scale = mesh_scale
    instance.material_override = material
    parent.add_child(instance)
    return instance


func _add_box(
    parent: Node3D,
    node_name: StringName,
    mesh_position: Vector3,
    mesh_size: Vector3,
    material: StandardMaterial3D
) -> MeshInstance3D:
    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.name = node_name
    var box: BoxMesh = BoxMesh.new()
    box.size = mesh_size
    instance.mesh = box
    instance.position = mesh_position
    instance.material_override = material
    parent.add_child(instance)
    return instance
