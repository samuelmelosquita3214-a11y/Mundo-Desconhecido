extends Node3D
class_name FirstPersonViewmodel

@export_range(0.1, 20.0, 0.1) var animation_smoothing: float = 12.0

const INTERACTION_ANIMATION_DURATION: float = 0.34

@onready var player: ExplorationPlayer = get_node_or_null("../../..") as ExplorationPlayer

var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _animation_time: float = 0.0
var _sleeve_material: StandardMaterial3D
var _skin_material: StandardMaterial3D
var _pants_material: StandardMaterial3D
var _shoe_material: StandardMaterial3D
var _interaction_remaining: float = 0.0


func _ready() -> void:
    _sleeve_material = _make_material(Color(0.12, 0.20, 0.28, 1.0))
    _skin_material = _make_material(Color(0.72, 0.48, 0.34, 1.0))
    _pants_material = _make_material(Color(0.10, 0.13, 0.18, 1.0))
    _shoe_material = _make_material(Color(0.035, 0.045, 0.06, 1.0))

    _left_arm = _create_arm("LeftArm", -1.0)
    _right_arm = _create_arm("RightArm", 1.0)
    _left_leg = _create_leg("LeftLeg", -1.0)
    _right_leg = _create_leg("RightLeg", 1.0)
    var interactor: FirstPersonInteractor = get_parent().get_node_or_null("FirstPersonInteractor") as FirstPersonInteractor
    if interactor != null and not interactor.interaction_completed.is_connected(_on_interaction_completed):
        interactor.interaction_completed.connect(_on_interaction_completed)
    add_child(_left_arm)
    add_child(_right_arm)
    add_child(_left_leg)
    add_child(_right_leg)
    _left_leg.visible = false
    _right_leg.visible = false


func _process(delta: float) -> void:
    if player == null:
        return

    _interaction_remaining = maxf(_interaction_remaining - delta, 0.0)
    var speed_ratio: float = clampf(player.get_camera_speed_ratio(), 0.0, 1.0)
    var movement_state: String = player.get_debug_state_name()
    _animation_time += delta * lerpf(4.5, 12.0, speed_ratio)

    var left_position: Vector3 = Vector3(-0.39, -0.43, -0.58)
    var right_position: Vector3 = Vector3(0.39, -0.43, -0.58)
    var left_rotation: Vector3 = Vector3(0.0, 0.0, 0.38)
    var right_rotation: Vector3 = Vector3(0.0, 0.0, -0.38)

    var run_swing: float = sin(_animation_time) * speed_ratio * 0.09
    left_rotation.z += run_swing
    right_rotation.z -= run_swing
    left_position.y += absf(run_swing) * 0.3
    right_position.y += absf(run_swing) * 0.3

    match movement_state:
        "jump":
            left_position.y += 0.16
            right_position.y += 0.16
            left_position.z -= 0.10
            right_position.z -= 0.10
            left_rotation.x = -0.16
            right_rotation.x = -0.16
            left_rotation.z += 0.22
            right_rotation.z -= 0.22
        "fall":
            left_position.y += 0.10
            right_position.y += 0.10
            left_rotation.x = 0.12
            right_rotation.x = 0.12
            left_rotation.z += 0.34
            right_rotation.z -= 0.34
        "slide":
            left_position.y -= 0.12
            right_position.y -= 0.12
            left_position.z += 0.12
            right_position.z += 0.12
            left_rotation.x = -0.35
            right_rotation.x = -0.35
        "vault", "mantle":
            left_position.y += 0.20
            right_position.y += 0.20
            left_position.z -= 0.30
            right_position.z -= 0.30
            left_rotation.x = -0.78
            right_rotation.x = -0.78
            left_rotation.z = 0.12
            right_rotation.z = -0.12
        "landing":
            left_position.y -= 0.08
            right_position.y -= 0.08
            left_rotation.x = 0.18
            right_rotation.x = 0.18

    if _interaction_remaining > 0.0:
        var interaction_progress: float = 1.0 - _interaction_remaining / INTERACTION_ANIMATION_DURATION
        var interaction_weight: float = sin(interaction_progress * PI)
        right_position += Vector3(-0.06, 0.16, -0.30) * interaction_weight
        right_rotation.x -= 0.72 * interaction_weight
        right_rotation.z += 0.10 * interaction_weight
        left_position += Vector3(0.03, 0.04, -0.08) * interaction_weight
        left_rotation.x -= 0.16 * interaction_weight

    var blend: float = 1.0 - exp(-animation_smoothing * delta)
    _left_arm.position = _left_arm.position.lerp(left_position, blend)
    _right_arm.position = _right_arm.position.lerp(right_position, blend)
    _left_arm.rotation = _left_arm.rotation.lerp(left_rotation, blend)
    _right_arm.rotation = _right_arm.rotation.lerp(right_rotation, blend)
    _update_leg_pose(movement_state, delta)


func _create_arm(arm_name: String, side: float) -> Node3D:
    var arm_root: Node3D = Node3D.new()
    arm_root.name = arm_name
    arm_root.position = Vector3(side * 0.39, -0.43, -0.58)
    arm_root.rotation.z = -side * 0.38

    var forearm: MeshInstance3D = _make_capsule(0.072, 0.43, _sleeve_material)
    forearm.name = "Forearm"
    forearm.position = Vector3(0.0, -0.17, 0.0)
    arm_root.add_child(forearm)

    var cuff: MeshInstance3D = _make_capsule(0.076, 0.16, _shoe_material)
    cuff.name = "WristCuff"
    cuff.position = Vector3(0.0, -0.355, -0.005)
    arm_root.add_child(cuff)

    var hand_root: Node3D = Node3D.new()
    hand_root.name = "Hand"
    hand_root.position = Vector3(0.0, -0.405, -0.025)
    arm_root.add_child(hand_root)

    var palm: MeshInstance3D = MeshInstance3D.new()
    palm.name = "Palm"
    var palm_mesh: SphereMesh = SphereMesh.new()
    palm_mesh.radius = 0.085
    palm_mesh.height = 0.12
    palm_mesh.radial_segments = 10
    palm_mesh.rings = 6
    palm.mesh = palm_mesh
    palm.scale = Vector3(1.0, 0.72, 0.72)
    palm.material_override = _skin_material
    palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    hand_root.add_child(palm)

    for finger_index: int in range(4):
        var finger: MeshInstance3D = _make_capsule(0.018, 0.105, _skin_material)
        finger.name = "Finger%d" % finger_index
        finger.rotation.x = PI * 0.5
        finger.position = Vector3((float(finger_index) - 1.5) * 0.037, -0.018, -0.072)
        hand_root.add_child(finger)

    var thumb: MeshInstance3D = _make_capsule(0.021, 0.095, _skin_material)
    thumb.name = "Thumb"
    thumb.rotation.z = side * 0.78
    thumb.position = Vector3(side * 0.078, -0.012, -0.025)
    hand_root.add_child(thumb)

    return arm_root


func _create_leg(leg_name: String, side: float) -> Node3D:
    var leg_root: Node3D = Node3D.new()
    leg_root.name = leg_name
    leg_root.position = Vector3(side * 0.15, -0.56, -0.52)

    var thigh: MeshInstance3D = _make_capsule(0.085, 0.38, _pants_material)
    thigh.name = "Thigh"
    thigh.position = Vector3(0.0, -0.12, 0.0)
    leg_root.add_child(thigh)

    var shin_root: Node3D = Node3D.new()
    shin_root.name = "ShinRoot"
    shin_root.position = Vector3(0.0, -0.29, -0.015)
    leg_root.add_child(shin_root)

    var shin: MeshInstance3D = _make_capsule(0.065, 0.34, _pants_material)
    shin.name = "Shin"
    shin.position = Vector3(0.0, -0.16, 0.0)
    shin_root.add_child(shin)

    var boot: MeshInstance3D = MeshInstance3D.new()
    boot.name = "Boot"
    var boot_mesh: BoxMesh = BoxMesh.new()
    boot_mesh.size = Vector3(0.15, 0.105, 0.28)
    boot.mesh = boot_mesh
    boot.position = Vector3(0.0, -0.34, -0.085)
    boot.material_override = _shoe_material
    boot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    shin_root.add_child(boot)

    return leg_root


func _update_leg_pose(movement_state: String, delta: float) -> void:
    var airborne: bool = movement_state in ["jump", "fall", "vault", "mantle", "landing"]
    var sliding: bool = movement_state == "slide"
    _left_leg.visible = airborne or sliding
    _right_leg.visible = airborne or sliding

    var left_thigh_angle: float = 0.0
    var right_thigh_angle: float = 0.0
    var left_shin_angle: float = 0.0
    var right_shin_angle: float = 0.0
    var leg_lift: float = 0.0

    match movement_state:
        "jump":
            left_thigh_angle = -0.72
            right_thigh_angle = -0.58
            left_shin_angle = 0.92
            right_shin_angle = 0.78
            leg_lift = 0.18
        "fall":
            left_thigh_angle = -0.22
            right_thigh_angle = -0.18
            left_shin_angle = 0.28
            right_shin_angle = 0.24
            leg_lift = 0.06
        "vault", "mantle":
            left_thigh_angle = -0.88
            right_thigh_angle = -0.88
            left_shin_angle = 1.12
            right_shin_angle = 1.12
            leg_lift = 0.22
        "landing":
            left_thigh_angle = 0.24
            right_thigh_angle = 0.24
            left_shin_angle = -0.30
            right_shin_angle = -0.30
        "slide":
            left_thigh_angle = -0.48
            right_thigh_angle = -0.36
            left_shin_angle = 0.68
            right_shin_angle = 0.56
            leg_lift = 0.08

    var blend: float = 1.0 - exp(-animation_smoothing * delta)
    _left_leg.position.y = lerpf(_left_leg.position.y, -0.56 + leg_lift, blend)
    _right_leg.position.y = lerpf(_right_leg.position.y, -0.56 + leg_lift, blend)
    _left_leg.rotation.x = lerpf(_left_leg.rotation.x, left_thigh_angle, blend)
    _right_leg.rotation.x = lerpf(_right_leg.rotation.x, right_thigh_angle, blend)

    var left_shin_root: Node3D = _left_leg.get_node("ShinRoot") as Node3D
    var right_shin_root: Node3D = _right_leg.get_node("ShinRoot") as Node3D
    left_shin_root.rotation.x = lerpf(left_shin_root.rotation.x, left_shin_angle, blend)
    right_shin_root.rotation.x = lerpf(right_shin_root.rotation.x, right_shin_angle, blend)


func _make_capsule(radius: float, height: float, material: Material) -> MeshInstance3D:
    var mesh_instance: MeshInstance3D = MeshInstance3D.new()
    var capsule: CapsuleMesh = CapsuleMesh.new()
    capsule.radius = radius
    capsule.height = height
    capsule.radial_segments = 8
    capsule.rings = 4
    mesh_instance.mesh = capsule
    mesh_instance.material_override = material
    mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return mesh_instance


func _make_material(color: Color) -> StandardMaterial3D:
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.88
    return material


func _on_interaction_completed(_target: WorldInteractable) -> void:
    _interaction_remaining = INTERACTION_ANIMATION_DURATION
