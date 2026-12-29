extends Node3D
class_name StylizedParkourRig

@export_range(0.05, 0.3, 0.01) var hip_bob_amount: float = 0.055
@export_range(0.1, 1.2, 0.05) var arm_swing_amount: float = 0.72
@export_range(0.1, 1.2, 0.05) var leg_swing_amount: float = 0.78
@export_range(0.0, 0.4, 0.01) var counter_rotation_amount: float = 0.16
@export_range(0.05, 0.3, 0.01) var pose_smoothing_time: float = 0.11

const MIN_KNEE_FLEX: float = 0.10
const MAX_KNEE_FLEX: float = deg_to_rad(135.0)
const GAIT_STANCE_RATIO: float = 0.58

var _animation_clock: float = 0.0
var _gait_phase: float = 0.0
var _last_state: StringName = &"idle"
var _landing_pulse: float = 0.0
var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _left_shoulder: Node3D
var _right_shoulder: Node3D
var _left_elbow: Node3D
var _right_elbow: Node3D
var _left_thigh: Node3D
var _right_thigh: Node3D
var _left_knee: Node3D
var _right_knee: Node3D
var _left_foot: Node3D
var _right_foot: Node3D


func _ready() -> void:
    _build_rig()


func update_animation(
    delta: float,
    state: StringName,
    world_velocity: Vector3,
    on_floor: bool,
    turn_inertia: float
) -> void:
    var safe_delta: float = maxf(delta, 0.0)
    var horizontal_speed: float = Vector2(world_velocity.x, world_velocity.z).length()
    var speed_ratio: float = clampf(horizontal_speed / 7.5, 0.0, 1.0)
    var is_running: bool = state == &"run" or state == &"sprint"
    var is_fast_run: bool = state == &"sprint"
    var is_balanced_traversal: bool = state == &"wall_run" or state == &"rail_run"

    if state != _last_state:
        if state == &"landing":
            _landing_pulse = 1.0
        _last_state = state

    _animation_clock += safe_delta
    _landing_pulse = move_toward(_landing_pulse, 0.0, safe_delta * 5.5)

    # A passada só avança quando há deslocamento no chão. No ar, a pose é
    # comandada pela fase do salto/queda, não por uma corrida invisível.
    if on_floor and (is_running or is_balanced_traversal) and speed_ratio > 0.025:
        var cadence: float = lerpf(1.25, 2.15, speed_ratio)
        if is_fast_run:
            cadence *= 1.08
        _gait_phase = fposmod(_gait_phase + safe_delta * TAU * cadence, TAU)

    var left_phase: float = _gait_phase
    var right_phase: float = fposmod(_gait_phase + PI, TAU)
    var left_stance: float = _stance_weight(left_phase)
    var right_stance: float = _stance_weight(right_phase)
    var gait_weight: float = speed_ratio if on_floor and is_running else 0.0
    var turn: float = clampf(turn_inertia, -1.0, 1.0)
    var pose_alpha: float = 1.0 - exp(-safe_delta / maxf(pose_smoothing_time, 0.01))

    var torso_pitch: float = -0.045 * gait_weight
    var torso_yaw: float = -turn * counter_rotation_amount * 0.72
    var body_roll: float = -turn * 0.045
    var hip_yaw: float = turn * counter_rotation_amount
    var crouch: float = 0.0
    var arm_reach: float = 0.0
    var arm_spread: float = 0.0
    var knee_extra: float = 0.0
    var left_thigh_override: float = 0.0
    var right_thigh_override: float = 0.0
    var left_knee_override: float = 0.0
    var right_knee_override: float = 0.0
    var use_slide_pose: bool = false

    match state:
        &"sprint":
            torso_pitch = -0.19
        &"jump", &"coyote_jump":
            torso_pitch = -0.10
            arm_reach = 0.38
            knee_extra = 0.62
        &"fall":
            torso_pitch = 0.08
            arm_spread = 0.52
            knee_extra = 0.22
        &"slide":
            use_slide_pose = true
            crouch = 0.82
            torso_pitch = -0.58
            arm_reach = 0.18
            left_thigh_override = 0.48
            right_thigh_override = -0.38
            left_knee_override = 0.20
            right_knee_override = 1.55
        &"vault":
            torso_pitch = -0.34
            arm_reach = 0.72
            knee_extra = 0.78
        &"mantle":
            torso_pitch = -0.46
            arm_reach = 0.92
            knee_extra = 0.86
            crouch = 0.10
        &"wall_run":
            torso_pitch = 0.12
            body_roll += 0.20
            arm_spread = 0.28
            knee_extra = 0.32
        &"rail_run":
            torso_pitch = 0.08
            arm_spread = 0.42
            knee_extra = 0.18
        &"landing":
            crouch = 0.30 + _landing_pulse * 0.24
            torso_pitch = -0.26
            knee_extra = 0.42 + _landing_pulse * 0.28
            arm_spread = 0.12
        &"blocked":
            torso_pitch = -0.06
        _:
            pass

    var step_bob: float = 0.0
    if on_floor and is_running:
        # Dois pequenos impulsos por ciclo completo, em vez de um salto
        # vertical exagerado a cada troca de perna.
        step_bob = (0.5 + 0.5 * cos(_gait_phase * 2.0)) * hip_bob_amount * gait_weight
    elif state == &"idle":
        step_bob = sin(_animation_clock * 1.7) * 0.008

    var weight_shift: float = (right_stance - left_stance) * 0.025 * gait_weight
    var target_hips_position: Vector3 = Vector3(weight_shift, -0.12 + step_bob - crouch * 0.22, 0.0)
    _hips.position = _hips.position.lerp(target_hips_position, pose_alpha)
    _smooth_node_rotation(
        _hips,
        Vector3(0.0, hip_yaw, body_roll + (left_stance - right_stance) * 0.025 * gait_weight),
        pose_alpha
    )
    _smooth_node_rotation(
        _torso,
        Vector3(torso_pitch, torso_yaw, -body_roll * 0.55),
        pose_alpha
    )
    _smooth_node_rotation(
        _head,
        Vector3(-torso_pitch * 0.32, -torso_yaw * 0.45, body_roll * 0.2),
        pose_alpha
    )

    if use_slide_pose:
        _smooth_node_rotation(_left_thigh, Vector3(left_thigh_override, 0.0, 0.0), pose_alpha)
        _smooth_node_rotation(_right_thigh, Vector3(right_thigh_override, 0.0, 0.0), pose_alpha)
        _smooth_node_rotation(_left_knee, Vector3(left_knee_override, 0.0, 0.0), pose_alpha)
        _smooth_node_rotation(_right_knee, Vector3(right_knee_override, 0.0, 0.0), pose_alpha)
        _smooth_node_position(_left_foot, Vector3(0.0, 0.0, -0.05), pose_alpha)
        _smooth_node_position(_right_foot, Vector3(0.0, 0.025, -0.04), pose_alpha)
    else:
        _update_leg(
            _left_thigh, _left_knee, _left_foot,
            left_phase, leg_swing_amount, knee_extra, pose_alpha
        )
        _update_leg(
            _right_thigh, _right_knee, _right_foot,
            right_phase, leg_swing_amount, knee_extra, pose_alpha
        )

    var left_arm_swing: float = sin(right_phase) * arm_swing_amount * gait_weight
    var right_arm_swing: float = sin(left_phase) * arm_swing_amount * gait_weight
    var left_arm_target: Vector3 = Vector3(-left_arm_swing - arm_reach, 0.0, 0.06 + arm_spread * 0.55)
    var right_arm_target: Vector3 = Vector3(-right_arm_swing - arm_reach, 0.0, -0.06 - arm_spread * 0.55)
    _smooth_node_rotation(_left_shoulder, left_arm_target, pose_alpha)
    _smooth_node_rotation(_right_shoulder, right_arm_target, pose_alpha)

    var left_elbow_flex: float = 0.18 + maxf(0.0, left_arm_swing) * 0.42 + arm_reach * 0.20
    var right_elbow_flex: float = 0.18 + maxf(0.0, right_arm_swing) * 0.42 + arm_reach * 0.20
    _smooth_node_rotation(_left_elbow, Vector3(-left_elbow_flex, 0.0, 0.0), pose_alpha)
    _smooth_node_rotation(_right_elbow, Vector3(-right_elbow_flex, 0.0, 0.0), pose_alpha)


func _update_leg(
    thigh: Node3D,
    knee: Node3D,
    foot: Node3D,
    phase: float,
    stride_amount: float,
    extra_knee_flex: float,
    alpha: float
) -> void:
    var stance_end: float = TAU * GAIT_STANCE_RATIO
    var in_swing: bool = phase >= stance_end
    var swing_progress: float = 0.0
    if in_swing:
        swing_progress = clampf((phase - stance_end) / (TAU - stance_end), 0.0, 1.0)

    var swing_lift: float = sin(swing_progress * PI) if in_swing else 0.0
    var thigh_angle: float = sin(phase) * stride_amount * 0.58
    var knee_flex: float = MIN_KNEE_FLEX + swing_lift * 0.82 + extra_knee_flex
    knee_flex = clampf(knee_flex, MIN_KNEE_FLEX, MAX_KNEE_FLEX)

    # O joelho é uma dobradiça: só flexiona no eixo X positivo. A canela
    # acompanha a perna durante o balanço e não torce para os lados.
    _smooth_node_rotation(thigh, Vector3(thigh_angle, 0.0, 0.0), alpha)
    _smooth_node_rotation(knee, Vector3(knee_flex, 0.0, 0.0), alpha)

    var foot_lift: float = swing_lift * 0.15
    var foot_forward: float = -sin(phase) * 0.075
    _smooth_node_position(foot, Vector3(0.0, foot_lift, foot_forward), alpha)
    var toe_lift: float = -swing_lift * 0.24
    _smooth_node_rotation(foot, Vector3(toe_lift, 0.0, 0.0), alpha)


func _stance_weight(phase: float) -> float:
    var stance_end: float = TAU * GAIT_STANCE_RATIO
    if phase <= stance_end:
        return 1.0
    return 0.0


func _smooth_node_rotation(node: Node3D, target_euler: Vector3, weight: float) -> void:
    var target_rotation: Quaternion = Basis.from_euler(target_euler).get_rotation_quaternion()
    node.quaternion = node.quaternion.slerp(target_rotation, weight).normalized()


func _smooth_node_position(node: Node3D, target_position: Vector3, weight: float) -> void:
    node.position = node.position.lerp(target_position, weight)


func _build_rig() -> void:
    var body_material: StandardMaterial3D = _create_material(Color(0.82, 0.58, 0.34))
    var cloth_material: StandardMaterial3D = _create_material(Color(0.12, 0.25, 0.36))
    var accent_material: StandardMaterial3D = _create_material(Color(0.88, 0.68, 0.24))
    var boot_material: StandardMaterial3D = _create_material(Color(0.10, 0.12, 0.14))

    _hips = _create_pivot(self, &"Hips", Vector3(0.0, -0.12, 0.0))
    _add_sphere(_hips, &"Pelvis", Vector3.ZERO, 0.25, cloth_material, Vector3(1.25, 0.72, 0.9))

    _torso = _create_pivot(_hips, &"Torso", Vector3(0.0, 0.30, 0.0))
    _add_capsule(_torso, &"Chest", Vector3(0.0, 0.10, 0.0), 0.22, 0.68, cloth_material)
    _add_capsule(_torso, &"Neck", Vector3(0.0, 0.43, 0.0), 0.075, 0.20, body_material)
    _head = _create_pivot(_torso, &"HeadPivot", Vector3(0.0, 0.58, 0.0))
    _add_sphere(_head, &"Head", Vector3.ZERO, 0.17, body_material, Vector3(0.92, 1.08, 0.92))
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

    _left_foot = _create_pivot(_left_knee, &"LeftFoot", Vector3(0.0, -0.31, 0.0))
    _right_foot = _create_pivot(_right_knee, &"RightFoot", Vector3(0.0, -0.31, 0.0))
    _add_box(_left_foot, &"Boot", Vector3(0.0, -0.04, -0.10), Vector3(0.19, 0.14, 0.32), boot_material)
    _add_box(_right_foot, &"Boot", Vector3(0.0, -0.04, -0.10), Vector3(0.19, 0.14, 0.32), boot_material)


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
