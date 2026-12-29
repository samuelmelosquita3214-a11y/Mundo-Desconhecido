extends Node3D
class_name ArticulatedCharacter

@export var run_speed_threshold: float = 5.0
@export var walk_swing: float = 0.48
@export var run_swing: float = 0.72
@export var joint_smoothing: float = 15.0
@export var stride_cycles_per_meter: float = 1.22
@export var enable_finger_segments: bool = true

@onready var _body: CharacterBody3D = get_parent() as CharacterBody3D

var _phase: float = 0.0
var _idle_phase: float = 0.0
var _previous_state: int = -1
var _state_blend: float = 1.0
var _base_chest_height: float = 0.25
var _base_pelvis_height: float = -0.13
var _skin_material: StandardMaterial3D
var _hair_material: StandardMaterial3D
var _cloth_material: StandardMaterial3D
var _dark_material: StandardMaterial3D
var _accent_material: StandardMaterial3D
var _shoe_material: StandardMaterial3D

var _chest: Node3D
var _abdomen: Node3D
var _pelvis: Node3D
var _head: Node3D
var _left_shoulder: Node3D
var _right_shoulder: Node3D
var _left_elbow: Node3D
var _right_elbow: Node3D
var _left_wrist: Node3D
var _right_wrist: Node3D
var _left_hip: Node3D
var _right_hip: Node3D
var _left_knee: Node3D
var _right_knee: Node3D
var _left_ankle: Node3D
var _right_ankle: Node3D

func _ready() -> void:
    _create_materials()
    _build_character()

func _physics_process(delta: float) -> void:
    if _body == null:
        return
    _animate_character(delta)

func _create_materials() -> void:
    _skin_material = _make_material(Color(0.91, 0.64, 0.48))
    _hair_material = _make_material(Color(0.075, 0.055, 0.065))
    _cloth_material = _make_material(Color(0.045, 0.075, 0.13))
    _dark_material = _make_material(Color(0.025, 0.035, 0.055))
    _accent_material = _make_material(Color(0.025, 0.22, 0.95))
    _shoe_material = _make_material(Color(0.72, 0.78, 0.88))

func _make_material(color: Color) -> StandardMaterial3D:
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.82
    return material

func _build_character() -> void:
    _chest = _make_pivot(self, "ChestPivot", Vector3(0.0, _base_chest_height, 0.0))
    _add_box(_chest, "Chest", Vector3.ZERO, Vector3(0.42, 0.42, 0.23), _cloth_material)
    _add_box(_chest, "ChestStripe", Vector3(0.0, -0.04, -0.121), Vector3(0.34, 0.055, 0.018), _accent_material)

    _abdomen = _make_pivot(_chest, "AbdomenPivot", Vector3(0.0, -0.25, 0.0))
    _add_box(_abdomen, "Abdomen", Vector3(0.0, -0.015, 0.0), Vector3(0.31, 0.22, 0.19), _dark_material)

    _pelvis = _make_pivot(_abdomen, "PelvisPivot", Vector3(0.0, _base_pelvis_height, 0.0))
    _add_box(_pelvis, "Pelvis", Vector3(0.0, -0.015, 0.0), Vector3(0.34, 0.19, 0.22), _cloth_material)

    var neck: Node3D = _make_pivot(_chest, "NeckPivot", Vector3(0.0, 0.23, 0.0))
    _add_capsule(neck, "Neck", Vector3(0.0, 0.055, 0.0), 0.075, 0.15, _skin_material)
    _head = _make_pivot(neck, "HeadPivot", Vector3(0.0, 0.16, 0.0))
    _add_sphere(_head, "Head", Vector3(0.0, 0.045, 0.0), 0.16, _skin_material)
    _add_sphere(_head, "HairCap", Vector3(0.0, 0.13, 0.015), 0.165, _hair_material)
    _add_box(_head, "HairFringe", Vector3(0.0, 0.055, -0.135), Vector3(0.22, 0.09, 0.07), _hair_material)

    _build_arm(-1.0)
    _build_arm(1.0)
    _build_leg(-1.0)
    _build_leg(1.0)

func _build_arm(side: float) -> void:
    var side_name: String = "Left" if side < 0.0 else "Right"
    var shoulder: Node3D = _make_pivot(_chest, side_name + "ShoulderPivot", Vector3(side * 0.245, 0.13, 0.0))
    if side < 0.0:
        _left_shoulder = shoulder
    else:
        _right_shoulder = shoulder
    _add_sphere(shoulder, side_name + "ShoulderJoint", Vector3.ZERO, 0.095, _accent_material)
    _add_capsule(shoulder, side_name + "UpperArm", Vector3(0.0, -0.17, 0.0), 0.075, 0.36, _cloth_material)

    var elbow: Node3D = _make_pivot(shoulder, side_name + "ElbowPivot", Vector3(0.0, -0.35, 0.0))
    if side < 0.0:
        _left_elbow = elbow
    else:
        _right_elbow = elbow
    _add_sphere(elbow, side_name + "ElbowJoint", Vector3.ZERO, 0.067, _skin_material)
    _add_capsule(elbow, side_name + "Forearm", Vector3(0.0, -0.16, 0.0), 0.065, 0.34, _dark_material)

    var wrist: Node3D = _make_pivot(elbow, side_name + "WristPivot", Vector3(0.0, -0.33, 0.0))
    if side < 0.0:
        _left_wrist = wrist
    else:
        _right_wrist = wrist
    _add_sphere(wrist, side_name + "WristJoint", Vector3.ZERO, 0.052, _skin_material)
    var hand: Node3D = _make_pivot(wrist, side_name + "HandPivot", Vector3(0.0, -0.075, 0.0))
    _add_box(hand, side_name + "Palm", Vector3(0.0, -0.035, 0.0), Vector3(0.12, 0.105, 0.07), _skin_material)
    if enable_finger_segments:
        for finger_index: int in range(4):
            var finger_x: float = (float(finger_index) - 1.5) * 0.027
            _add_capsule(hand, side_name + "Finger" + str(finger_index + 1), Vector3(finger_x, -0.105, -0.005), 0.012, 0.075, _skin_material)
        _add_capsule(hand, side_name + "Thumb", Vector3(side * 0.075, -0.055, -0.015), 0.014, 0.065, _skin_material)

func _build_leg(side: float) -> void:
    var side_name: String = "Left" if side < 0.0 else "Right"
    var hip: Node3D = _make_pivot(self, side_name + "HipPivot", Vector3(side * 0.115, -0.04, 0.0))
    if side < 0.0:
        _left_hip = hip
    else:
        _right_hip = hip
    _add_sphere(hip, side_name + "HipJoint", Vector3.ZERO, 0.09, _accent_material)
    _add_capsule(hip, side_name + "Thigh", Vector3(0.0, -0.18, 0.0), 0.095, 0.39, _cloth_material)

    var knee: Node3D = _make_pivot(hip, side_name + "KneePivot", Vector3(0.0, -0.36, 0.0))
    if side < 0.0:
        _left_knee = knee
    else:
        _right_knee = knee
    _add_sphere(knee, side_name + "KneeJoint", Vector3.ZERO, 0.075, _dark_material)
    _add_capsule(knee, side_name + "Shin", Vector3(0.0, -0.18, 0.0), 0.068, 0.38, _dark_material)

    var ankle: Node3D = _make_pivot(knee, side_name + "AnklePivot", Vector3(0.0, -0.36, 0.0))
    if side < 0.0:
        _left_ankle = ankle
    else:
        _right_ankle = ankle
    _add_sphere(ankle, side_name + "AnkleJoint", Vector3.ZERO, 0.055, _skin_material)
    _add_box(ankle, side_name + "Foot", Vector3(0.0, -0.045, -0.075), Vector3(0.15, 0.09, 0.25), _shoe_material)
    _add_box(ankle, side_name + "Sole", Vector3(0.0, -0.095, -0.075), Vector3(0.155, 0.025, 0.255), _dark_material)

func _make_pivot(parent: Node3D, node_name: String, local_position: Vector3) -> Node3D:
    var pivot: Node3D = Node3D.new()
    pivot.name = node_name
    pivot.position = local_position
    parent.add_child(pivot)
    return pivot

func _add_box(parent: Node3D, node_name: String, local_position: Vector3, dimensions: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
    var mesh_instance: MeshInstance3D = MeshInstance3D.new()
    var box: BoxMesh = BoxMesh.new()
    box.size = dimensions
    mesh_instance.name = node_name
    mesh_instance.mesh = box
    mesh_instance.material_override = material
    mesh_instance.position = local_position
    parent.add_child(mesh_instance)
    return mesh_instance

func _add_capsule(parent: Node3D, node_name: String, local_position: Vector3, radius: float, total_height: float, material: StandardMaterial3D) -> MeshInstance3D:
    var mesh_instance: MeshInstance3D = MeshInstance3D.new()
    var capsule: CapsuleMesh = CapsuleMesh.new()
    capsule.radius = radius
    capsule.height = total_height
    mesh_instance.name = node_name
    mesh_instance.mesh = capsule
    mesh_instance.material_override = material
    mesh_instance.position = local_position
    parent.add_child(mesh_instance)
    return mesh_instance

func _add_sphere(parent: Node3D, node_name: String, local_position: Vector3, radius: float, material: StandardMaterial3D) -> MeshInstance3D:
    var mesh_instance: MeshInstance3D = MeshInstance3D.new()
    var sphere: SphereMesh = SphereMesh.new()
    sphere.radius = radius
    sphere.height = radius * 2.0
    sphere.radial_segments = 8
    sphere.rings = 5
    mesh_instance.name = node_name
    mesh_instance.mesh = sphere
    mesh_instance.material_override = material
    mesh_instance.position = local_position
    parent.add_child(mesh_instance)
    return mesh_instance

func _animate_character(delta: float) -> void:
    var horizontal_speed: float = Vector2(_body.velocity.x, _body.velocity.z).length()
    var on_floor: bool = _body.is_on_floor()
    var state: int = _body.movement_state
    var running: bool = state == ExplorationPlayer.MovementState.RUN
    var walking: bool = state == ExplorationPlayer.MovementState.WALK or running
    var moving: bool = walking and horizontal_speed > 0.12 and on_floor
    if state != _previous_state:
        _previous_state = state
        _state_blend = 0.0
    _state_blend = minf(1.0, _state_blend + delta * 5.5)
    var frequency: float = maxf(0.0, horizontal_speed * stride_cycles_per_meter)
    var speed_ratio: float = clampf(horizontal_speed / maxf(run_speed_threshold, 0.1), 0.0, 1.0)
    var swing: float = lerpf(walk_swing, run_swing, speed_ratio)
    var left_leg: float = 0.0
    var right_leg: float = 0.0
    var left_arm: float = 0.0
    var right_arm: float = 0.0
    var left_knee: float = 0.0
    var right_knee: float = 0.0
    var left_ankle: float = 0.0
    var right_ankle: float = 0.0
    var chest_pitch: float = 0.0
    var pelvis_pitch: float = 0.0
    var elbow_bend: float = 0.12
    var chest_bob: float = 0.0
    var pelvis_bob: float = 0.0

    _idle_phase += delta * 1.7

    if moving:
        _phase += delta * frequency
        var stride: float = sin(_phase)
        var opposite_stride: float = sin(_phase + PI)
        left_leg = stride * swing
        right_leg = opposite_stride * swing
        left_arm = opposite_stride * swing * 0.78
        right_arm = stride * swing * 0.78
        left_knee = maxf(0.0, opposite_stride) * (0.58 if running else 0.38)
        right_knee = maxf(0.0, stride) * (0.58 if running else 0.38)
        left_ankle = -left_leg * 0.28 - left_knee * 0.18
        right_ankle = -right_leg * 0.28 - right_knee * 0.18
        chest_pitch = 0.035 if not running else 0.075
        pelvis_pitch = -chest_pitch * 0.35
        chest_bob = absf(sin(_phase * 2.0)) * (0.025 if running else 0.012)
        pelvis_bob = absf(sin(_phase * 2.0)) * 0.018
        elbow_bend = 0.28 if running else 0.18
    elif state == ExplorationPlayer.MovementState.VAULT or state == ExplorationPlayer.MovementState.MANTLE:
        chest_pitch = -0.24
        left_arm = -0.82
        right_arm = -0.82
        left_knee = 0.48
        right_knee = 0.48
        elbow_bend = 0.42
    elif state == ExplorationPlayer.MovementState.ROLL:
        chest_pitch = 0.62
        left_arm = 0.58
        right_arm = 0.58
        left_knee = 0.82
        right_knee = 0.82
        left_ankle = -0.28
        right_ankle = -0.28
        elbow_bend = 0.62
    elif not on_floor:
        chest_pitch = -0.12 if _body.velocity.y > 0.0 else 0.16
        left_arm = -0.38
        right_arm = -0.38
        left_knee = 0.28
        right_knee = 0.28
        left_ankle = -0.12
        right_ankle = -0.12
        elbow_bend = 0.34
    else:
        chest_pitch = sin(_idle_phase) * 0.008
        pelvis_pitch = sin(_idle_phase * 0.5) * 0.006
        chest_bob = sin(_idle_phase) * 0.006

    if state == ExplorationPlayer.MovementState.LAND or _body.landing_impact > 0.01:
        var landing_strength: float = maxf(_body.landing_impact, 0.42 if state == ExplorationPlayer.MovementState.LAND else 0.0)
        chest_pitch += 0.16 * landing_strength
        left_knee += 0.32 * landing_strength
        right_knee += 0.32 * landing_strength
        left_ankle -= 0.18 * landing_strength
        right_ankle -= 0.18 * landing_strength
        pelvis_bob -= 0.055 * landing_strength

    var anticipation: float = 0.0
    if _body._jump_buffer_remaining > 0.0 and on_floor:
        anticipation = clampf(_body._jump_buffer_remaining / maxf(_body.jump_buffer_time, 0.01), 0.0, 1.0)
    chest_pitch += anticipation * 0.12
    pelvis_bob -= anticipation * 0.035

    left_leg *= _state_blend
    right_leg *= _state_blend
    left_arm *= _state_blend
    right_arm *= _state_blend
    left_knee *= _state_blend
    right_knee *= _state_blend
    left_ankle *= _state_blend
    right_ankle *= _state_blend
    chest_pitch *= _state_blend
    pelvis_pitch *= _state_blend
    elbow_bend *= _state_blend

    _chest.position.y = lerpf(_chest.position.y, _base_chest_height + chest_bob, _blend(delta))
    _pelvis.position.y = lerpf(_pelvis.position.y, _base_pelvis_height + pelvis_bob, _blend(delta))
    _rotate_x(_left_hip, left_leg, delta)
    _rotate_x(_right_hip, right_leg, delta)
    _rotate_x(_left_knee, left_knee, delta)
    _rotate_x(_right_knee, right_knee, delta)
    _rotate_x(_left_shoulder, left_arm, delta)
    _rotate_x(_right_shoulder, right_arm, delta)
    _rotate_x(_left_elbow, -elbow_bend, delta)
    _rotate_x(_right_elbow, -elbow_bend, delta)
    _rotate_x(_left_wrist, left_arm * 0.12, delta)
    _rotate_x(_right_wrist, right_arm * 0.12, delta)
    _rotate_x(_chest, chest_pitch, delta)
    _rotate_x(_head, -chest_pitch * 0.35, delta)
    _rotate_x(_pelvis, pelvis_pitch, delta)
    _rotate_x(_left_ankle, left_ankle, delta)
    _rotate_x(_right_ankle, right_ankle, delta)
    var local_velocity: Vector3 = _body.global_basis.inverse() * _body.velocity
    var lateral_lean: float = clampf(-local_velocity.x * 0.035, -0.16, 0.16)
    _rotate_z(_chest, lateral_lean, delta)
    _rotate_z(_pelvis, lateral_lean * -0.35, delta)

func _rotate_z(node: Node3D, target_angle: float, delta: float) -> void:
    if node == null:
        return
    node.rotation.z = lerpf(node.rotation.z, target_angle, _blend(delta))

func _blend(delta: float) -> float:
    return 1.0 - exp(-joint_smoothing * delta)

func _rotate_x(node: Node3D, target_angle: float, delta: float) -> void:
    if node == null:
        return
    var blend: float = _blend(delta)
    node.rotation.x = lerpf(node.rotation.x, target_angle, blend)
