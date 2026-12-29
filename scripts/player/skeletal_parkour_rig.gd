extends Node3D
class_name SkeletalParkourRig

@export_range(0.05, 0.4, 0.01) var pose_smoothing: float = 0.14
@export_range(0.1, 1.0, 0.05) var foot_probe_height: float = 0.32
@export_range(0.2, 1.0, 0.05) var foot_probe_distance: float = 0.72
@export_flags_3d_physics var foot_collision_mask: int = 1
@export_range(0.03, 0.3, 0.01) var foot_ik_smoothing: float = 0.08
@export_group("Locomoção")
@export_range(0.5, 5.0, 0.1) var walk_speed: float = 3.0
@export_range(3.0, 9.0, 0.1) var run_speed: float = 6.5
@export_range(5.0, 14.0, 0.1) var sprint_speed: float = 9.5
@export_group("Proporções do personagem")
@export_range(0.85, 1.15, 0.01) var torso_width: float = 1.0
@export_range(0.85, 1.15, 0.01) var shoulder_width: float = 1.0
@export_range(0.85, 1.15, 0.01) var limb_volume: float = 1.0

var _skeleton: Skeleton3D
var _animation_player: AnimationPlayer
var _animation_tree: AnimationTree
var _playback: AnimationNodeStateMachinePlayback
var _left_foot_target: Node3D
var _right_foot_target: Node3D
var _left_ik: SkeletonIK3D
var _right_ik: SkeletonIK3D
var _last_state: StringName = &"idle"
var _last_blend: float = -1.0


func _ready() -> void:
    _build_skeleton()
    _build_animation_library()
    _build_animation_tree()
    _build_leg_ik()


func _physics_process(_delta: float) -> void:
    var player_body: CharacterBody3D = get_parent() as CharacterBody3D
    if player_body == null:
        return
    if _left_ik != null and _right_ik != null:
        if _left_ik.influence > 0.01 or _right_ik.influence > 0.01:
            _update_foot_targets(player_body.is_on_floor())


func update_animation(
    delta: float,
    state: StringName,
    world_velocity: Vector3,
    on_floor: bool
) -> void:
    if _animation_tree == null or not _animation_tree.active:
        return

    var horizontal_speed: float = Vector2(world_velocity.x, world_velocity.z).length()
    var blend_speed: float = _get_locomotion_blend_speed(horizontal_speed)
    var blend_alpha: float = 1.0 - exp(-maxf(delta, 0.0) / maxf(pose_smoothing, 0.01))
    _last_blend = lerpf(maxf(_last_blend, 0.0), blend_speed, blend_alpha)
    _animation_tree.set("parameters/Locomotion/blend_position", _last_blend)
    _animation_tree.set("parameters/Air/blend_position", clampf(-world_velocity.y / 7.0, -1.0, 1.0))

    var next_state: StringName = _resolve_animation_state(state, on_floor, world_velocity.y)
    _update_leg_ik_influence(delta, next_state, horizontal_speed, on_floor)
    if next_state != _last_state and _playback != null:
        _playback.travel(String(next_state))
        _last_state = next_state

func _get_locomotion_blend_speed(horizontal_speed: float) -> float:
    var safe_walk_speed: float = maxf(walk_speed, 0.1)
    var safe_run_speed: float = maxf(run_speed, safe_walk_speed + 0.1)
    var safe_sprint_speed: float = maxf(sprint_speed, safe_run_speed + 0.1)
    var speed: float = maxf(horizontal_speed, 0.0)
    if speed <= safe_walk_speed:
        return lerpf(0.0, 0.8, speed / safe_walk_speed)
    if speed <= safe_run_speed:
        return lerpf(
            0.8,
            1.8,
            (speed - safe_walk_speed) / (safe_run_speed - safe_walk_speed)
        )
    return lerpf(
        1.8,
        3.0,
        clampf(
            (speed - safe_run_speed) / (safe_sprint_speed - safe_run_speed),
            0.0,
            1.0
        )
    )


func _update_leg_ik_influence(
    delta: float,
    animation_state: StringName,
    horizontal_speed: float,
    on_floor: bool
) -> void:
    if _left_ik == null or _right_ik == null:
        return

    # O IK serve para assentar os pés quando o personagem está parado.
    # Durante a locomoção, as animações controlam o balanço e a flexão das pernas;
    # manter alvos fixos ativos nessa fase anularia parte do ciclo de caminhada/corrida.
    var should_plant_feet: bool = (
        on_floor
        and animation_state == &"Locomotion"
        and horizontal_speed <= 0.18
    )
    var target_influence: float = 0.75 if should_plant_feet else 0.0
    var smoothing: float = maxf(foot_ik_smoothing, 0.01)
    var blend_alpha: float = 1.0 - exp(-maxf(delta, 0.0) / smoothing)
    _left_ik.influence = lerpf(_left_ik.influence, target_influence, blend_alpha)
    _right_ik.influence = lerpf(_right_ik.influence, target_influence, blend_alpha)


func _resolve_animation_state(state: StringName, on_floor: bool, vertical_speed: float) -> StringName:
    match state:
        &"slide":
            return &"Slide"
        &"vault":
            return &"Vault"
        &"mantle":
            return &"Mantle"
        &"wall_run":
            return &"WallRun"
        &"rail_run":
            return &"RailRun"
        &"landing":
            return &"Landing"
        &"jump", &"coyote_jump":
            return &"Air"
        &"fall":
            return &"Air"
        &"blocked":
            return &"Blocked"
        _:
            return &"Locomotion" if on_floor or vertical_speed <= 0.0 else &"Air"


func _build_skeleton() -> void:
    _skeleton = Skeleton3D.new()
    _skeleton.name = "Skeleton3D"
    add_child(_skeleton)

    _add_bone(&"Hips", -1, Vector3(0.0, 0.0, 0.0))
    _add_bone(&"Spine", _bone(&"Hips"), Vector3(0.0, 0.22, 0.0))
    _add_bone(&"Chest", _bone(&"Spine"), Vector3(0.0, 0.28, 0.0))
    _add_bone(&"Neck", _bone(&"Chest"), Vector3(0.0, 0.28, 0.0))
    _add_bone(&"Head", _bone(&"Neck"), Vector3(0.0, 0.14, 0.0))
    _add_bone(&"LeftShoulder", _bone(&"Chest"), Vector3(-0.22, 0.16, 0.0))
    _add_bone(&"LeftUpperArm", _bone(&"LeftShoulder"), Vector3(-0.12, -0.04, 0.0))
    _add_bone(&"LeftForearm", _bone(&"LeftUpperArm"), Vector3(-0.02, -0.30, 0.0))
    _add_bone(&"RightShoulder", _bone(&"Chest"), Vector3(0.22, 0.16, 0.0))
    _add_bone(&"RightUpperArm", _bone(&"RightShoulder"), Vector3(0.12, -0.04, 0.0))
    _add_bone(&"RightForearm", _bone(&"RightUpperArm"), Vector3(0.02, -0.30, 0.0))
    _add_bone(&"LeftUpperLeg", _bone(&"Hips"), Vector3(-0.12, -0.06, 0.0))
    _add_bone(&"LeftLowerLeg", _bone(&"LeftUpperLeg"), Vector3(0.0, -0.48, 0.0))
    _add_bone(&"LeftFoot", _bone(&"LeftLowerLeg"), Vector3(0.0, -0.34, -0.02))
    _add_bone(&"RightUpperLeg", _bone(&"Hips"), Vector3(0.12, -0.06, 0.0))
    _add_bone(&"RightLowerLeg", _bone(&"RightUpperLeg"), Vector3(0.0, -0.48, 0.0))
    _add_bone(&"RightFoot", _bone(&"RightLowerLeg"), Vector3(0.0, -0.34, -0.02))

    _attach_capsule(&"Hips", "Pelvis", Vector3(0.0, 0.0, 0.0), 0.22, 0.30, Color(0.12, 0.25, 0.36))
    _attach_capsule(&"Spine", "Abdomen", Vector3(0.0, 0.10, 0.0), 0.16, 0.30, Color(0.12, 0.25, 0.36))
    _attach_capsule(&"Chest", "ChestMesh", Vector3(0.0, 0.10, 0.0), 0.22, 0.40, Color(0.12, 0.25, 0.36))
    _attach_capsule(&"Neck", "NeckMesh", Vector3(0.0, 0.06, 0.0), 0.07, 0.15, Color(0.82, 0.58, 0.34))
    _attach_sphere(&"Head", "HeadMesh", Vector3.ZERO, 0.16, Color(0.82, 0.58, 0.34))
    _attach_capsule(&"LeftUpperArm", "LeftUpperArmMesh", Vector3(0.0, -0.15, 0.0), 0.075, 0.32, Color(0.82, 0.58, 0.34))
    _attach_capsule(&"LeftForearm", "LeftForearmMesh", Vector3(0.0, -0.14, 0.0), 0.065, 0.30, Color(0.82, 0.58, 0.34))
    _attach_capsule(&"RightUpperArm", "RightUpperArmMesh", Vector3(0.0, -0.15, 0.0), 0.075, 0.32, Color(0.82, 0.58, 0.34))
    _attach_capsule(&"RightForearm", "RightForearmMesh", Vector3(0.0, -0.14, 0.0), 0.065, 0.30, Color(0.82, 0.58, 0.34))
    _attach_capsule(&"LeftUpperLeg", "LeftThighMesh", Vector3(0.0, -0.24, 0.0), 0.105, 0.50, Color(0.12, 0.25, 0.36))
    _attach_capsule(&"LeftLowerLeg", "LeftShinMesh", Vector3(0.0, -0.17, 0.0), 0.08, 0.38, Color(0.82, 0.58, 0.34))
    _attach_box(&"LeftFoot", "LeftBoot", Vector3(0.0, -0.035, -0.08), Vector3(0.17, 0.12, 0.28), Color(0.10, 0.12, 0.14))
    _attach_capsule(&"RightUpperLeg", "RightThighMesh", Vector3(0.0, -0.24, 0.0), 0.105, 0.50, Color(0.12, 0.25, 0.36))
    _attach_capsule(&"RightLowerLeg", "RightShinMesh", Vector3(0.0, -0.17, 0.0), 0.08, 0.38, Color(0.82, 0.58, 0.34))
    _attach_box(&"RightFoot", "RightBoot", Vector3(0.0, -0.035, -0.08), Vector3(0.17, 0.12, 0.28), Color(0.10, 0.12, 0.14))

    # Volumes anatômicos sobrepostos para unir visualmente as peças do rig.
    var skin_color: Color = Color(0.82, 0.58, 0.34)
    var cloth_color: Color = Color(0.12, 0.25, 0.36)
    var boot_color: Color = Color(0.10, 0.12, 0.14)
    _attach_ellipsoid(&"Hips", "PelvisAnatomy", Vector3(0.0, -0.015, 0.0), Vector3(0.34, 0.19, 0.235) * torso_width, cloth_color)
    _attach_ellipsoid(&"Spine", "AbdomenAnatomy", Vector3(0.0, 0.09, 0.0), Vector3(0.205, 0.245, 0.155) * torso_width, cloth_color)
    _attach_ellipsoid(&"Chest", "ChestAnatomy", Vector3(0.0, 0.105, 0.0), Vector3(0.285, 0.245, 0.19) * torso_width, cloth_color)
    _attach_ellipsoid(&"LeftShoulder", "LeftDeltoid", Vector3(-0.015, -0.015, 0.0), Vector3(0.125, 0.14, 0.13) * shoulder_width, skin_color)
    _attach_ellipsoid(&"RightShoulder", "RightDeltoid", Vector3(0.015, -0.015, 0.0), Vector3(0.125, 0.14, 0.13) * shoulder_width, skin_color)
    _attach_ellipsoid(&"LeftUpperArm", "LeftBicepsVolume", Vector3(0.0, -0.16, 0.0), Vector3(0.092, 0.205, 0.09) * limb_volume, skin_color)
    _attach_ellipsoid(&"RightUpperArm", "RightBicepsVolume", Vector3(0.0, -0.16, 0.0), Vector3(0.092, 0.205, 0.09) * limb_volume, skin_color)
    _attach_ellipsoid(&"LeftForearm", "LeftForearmVolume", Vector3(0.0, -0.15, 0.0), Vector3(0.078, 0.19, 0.075) * limb_volume, skin_color)
    _attach_ellipsoid(&"RightForearm", "RightForearmVolume", Vector3(0.0, -0.15, 0.0), Vector3(0.078, 0.19, 0.075) * limb_volume, skin_color)
    _attach_ellipsoid(&"LeftForearm", "LeftPalm", Vector3(0.0, -0.335, -0.012), Vector3(0.075, 0.095, 0.045), skin_color)
    _attach_ellipsoid(&"RightForearm", "RightPalm", Vector3(0.0, -0.335, -0.012), Vector3(0.075, 0.095, 0.045), skin_color)
    _attach_ellipsoid(&"LeftLowerLeg", "LeftKneecap", Vector3(0.0, -0.015, -0.055), Vector3(0.083, 0.105, 0.075), skin_color)
    _attach_ellipsoid(&"RightLowerLeg", "RightKneecap", Vector3(0.0, -0.015, -0.055), Vector3(0.083, 0.105, 0.075), skin_color)
    _attach_ellipsoid(&"LeftLowerLeg", "LeftCalfVolume", Vector3(0.0, -0.19, 0.035), Vector3(0.092, 0.205, 0.095) * limb_volume, skin_color)
    _attach_ellipsoid(&"RightLowerLeg", "RightCalfVolume", Vector3(0.0, -0.19, 0.035), Vector3(0.092, 0.205, 0.095) * limb_volume, skin_color)
    _attach_ellipsoid(&"LeftFoot", "LeftBootUpper", Vector3(0.0, -0.035, -0.10), Vector3(0.095, 0.075, 0.17), boot_color)
    _attach_ellipsoid(&"RightFoot", "RightBootUpper", Vector3(0.0, -0.035, -0.10), Vector3(0.095, 0.075, 0.17), boot_color)

    # Face voltado para -Z, mantendo a convenção frontal do personagem.
    _attach_ellipsoid(&"Head", "Nose", Vector3(0.0, -0.015, -0.145), Vector3(0.035, 0.045, 0.045), skin_color)
    _attach_ellipsoid(&"Head", "LeftEar", Vector3(-0.155, 0.0, 0.0), Vector3(0.035, 0.065, 0.045), skin_color)
    _attach_ellipsoid(&"Head", "RightEar", Vector3(0.155, 0.0, 0.0), Vector3(0.035, 0.065, 0.045), skin_color)
    _attach_ellipsoid(&"Head", "LeftEyeWhite", Vector3(-0.058, 0.035, -0.132), Vector3(0.025, 0.018, 0.012), Color(0.94, 0.92, 0.84))
    _attach_ellipsoid(&"Head", "RightEyeWhite", Vector3(0.058, 0.035, -0.132), Vector3(0.025, 0.018, 0.012), Color(0.94, 0.92, 0.84))
    _attach_ellipsoid(&"Head", "LeftPupil", Vector3(-0.058, 0.035, -0.145), Vector3(0.010, 0.012, 0.008), Color(0.12, 0.09, 0.07))
    _attach_ellipsoid(&"Head", "RightPupil", Vector3(0.058, 0.035, -0.145), Vector3(0.010, 0.012, 0.008), Color(0.12, 0.09, 0.07))


func _add_bone(bone_name: StringName, parent_index: int, rest_position: Vector3) -> void:
    _skeleton.add_bone(bone_name)
    var index: int = _skeleton.get_bone_count() - 1
    _skeleton.set_bone_parent(index, parent_index)
    _skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, rest_position))


func _bone(bone_name: StringName) -> int:
    return _skeleton.find_bone(bone_name)


func _attach_capsule(
    bone_name: StringName,
    node_name: String,
    local_position: Vector3,
    radius: float,
    height: float,
    color: Color
) -> void:
    var attachment: BoneAttachment3D = _make_attachment(bone_name, node_name)
    var mesh_instance: MeshInstance3D = MeshInstance3D.new()
    mesh_instance.name = "Mesh"
    var mesh: CapsuleMesh = CapsuleMesh.new()
    mesh.radius = radius
    mesh.height = height
    mesh_instance.mesh = mesh
    mesh_instance.position = local_position
    mesh_instance.material_override = _material(color)
    attachment.add_child(mesh_instance)


func _attach_sphere(
    bone_name: StringName,
    node_name: String,
    local_position: Vector3,
    radius: float,
    color: Color
) -> void:
    var attachment: BoneAttachment3D = _make_attachment(bone_name, node_name)
    var mesh_instance: MeshInstance3D = MeshInstance3D.new()
    var mesh: SphereMesh = SphereMesh.new()
    mesh.radius = radius
    mesh.height = radius * 2.0
    mesh_instance.mesh = mesh
    mesh_instance.position = local_position
    mesh_instance.material_override = _material(color)
    attachment.add_child(mesh_instance)


func _attach_ellipsoid(
    bone_name: StringName,
    node_name: String,
    local_position: Vector3,
    dimensions: Vector3,
    color: Color
) -> void:
    var attachment: BoneAttachment3D = _make_attachment(bone_name, node_name)
    var mesh_instance: MeshInstance3D = MeshInstance3D.new()
    mesh_instance.name = "Mesh"
    var mesh: SphereMesh = SphereMesh.new()
    mesh.radius = 0.5
    mesh.height = 1.0
    mesh.radial_segments = 16
    mesh.rings = 8
    mesh_instance.mesh = mesh
    mesh_instance.position = local_position
    mesh_instance.scale = dimensions * 2.0
    mesh_instance.material_override = _material(color)
    attachment.add_child(mesh_instance)


func _attach_box(
    bone_name: StringName,
    node_name: String,
    local_position: Vector3,
    dimensions: Vector3,
    color: Color
) -> void:
    var attachment: BoneAttachment3D = _make_attachment(bone_name, node_name)
    var mesh_instance: MeshInstance3D = MeshInstance3D.new()
    var mesh: BoxMesh = BoxMesh.new()
    mesh.size = dimensions
    mesh_instance.mesh = mesh
    mesh_instance.position = local_position
    mesh_instance.material_override = _material(color)
    attachment.add_child(mesh_instance)


func _make_attachment(bone_name: StringName, node_name: String) -> BoneAttachment3D:
    var attachment: BoneAttachment3D = BoneAttachment3D.new()
    attachment.name = node_name
    attachment.bone_name = String(bone_name)
    _skeleton.add_child(attachment)
    return attachment


func _material(color: Color) -> StandardMaterial3D:
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.84
    return material


func _build_animation_library() -> void:
    _animation_player = AnimationPlayer.new()
    _animation_player.name = "AnimationPlayer"
    add_child(_animation_player)
    var library: AnimationLibrary = AnimationLibrary.new()
    var definitions: Dictionary = {
        "idle": {"loop": true, "spine": 0.025, "arm": 0.025, "leg": 0.015, "knee": 0.06},
        "walk": {"loop": true, "spine": 0.075, "arm": 0.36, "leg": 0.38, "knee": 0.48},
        "run": {"loop": true, "spine": 0.235, "arm": 0.70, "leg": 0.68, "knee": 1.48},
        "sprint": {"loop": true, "spine": 0.285, "arm": 0.84, "leg": 0.78, "knee": 1.70},
        "slide": {"loop": false, "spine": -0.48, "arm": 0.18, "leg": 0.44, "knee": 1.12},
        "jump": {"loop": false, "spine": -0.12, "arm": 0.55, "leg": 0.30, "knee": 0.62},
        "fall": {"loop": true, "spine": 0.10, "arm": 0.62, "leg": 0.18, "knee": 0.30},
        "vault": {"loop": false, "spine": -0.34, "arm": 0.92, "leg": 0.52, "knee": 0.82},
        "mantle": {"loop": false, "spine": -0.42, "arm": 1.10, "leg": 0.60, "knee": 0.92},
        "wall_run": {"loop": true, "spine": 0.12, "arm": 0.48, "leg": 0.52, "knee": 0.46},
        "rail_run": {"loop": true, "spine": 0.08, "arm": 0.66, "leg": 0.48, "knee": 0.36},
        "landing": {"loop": false, "spine": -0.24, "arm": 0.24, "leg": 0.24, "knee": 0.92},
        "blocked": {"loop": false, "spine": 0.18, "arm": 0.42, "leg": 0.16, "knee": 0.38}
    }
    for animation_name: String in definitions:
        var values: Dictionary = definitions[animation_name]
        var animation: Animation = _make_animation(values, animation_name)
        library.add_animation(animation_name, animation)
    _animation_player.add_animation_library("parkour", library)


func _make_animation(values: Dictionary, animation_name: String) -> Animation:
    var is_locomotion: bool = (
        animation_name == "idle"
        or animation_name == "walk"
        or animation_name == "run"
        or animation_name == "sprint"
    )
    if not is_locomotion:
        return _make_action_animation(animation_name)

    var animation: Animation = Animation.new()
    if animation_name == "idle":
        animation.length = 3.2
    elif animation_name == "walk":
        animation.length = 1.05
    elif animation_name == "run":
        animation.length = 0.68
    else:
        animation.length = 0.56
    animation.loop_mode = Animation.LOOP_LINEAR
    var leg_amount: float = float(values["leg"])
    var arm_amount: float = float(values["arm"])
    var knee_amount: float = float(values["knee"])
    var spine_amount: float = float(values["spine"])
    var is_walk_or_run: bool = animation_name == "walk" or animation_name == "run" or animation_name == "sprint"
    var is_run: bool = animation_name == "run" or animation_name == "sprint"

    var locomotion_spine_amount: float = -spine_amount if is_walk_or_run else spine_amount
    _add_rotation_track(animation, &"Spine", [0.0, locomotion_spine_amount, 0.0, -locomotion_spine_amount, 0.0])
    _add_rotation_track(animation, &"LeftUpperLeg", [0.0, leg_amount, 0.0, -leg_amount, 0.0])
    _add_rotation_track(animation, &"RightUpperLeg", [0.0, -leg_amount, 0.0, leg_amount, 0.0])

    var max_knee_flex: float = deg_to_rad(135.0)
    # Frente do rig = -Z. Rotação negativa em X desloca a canela para +Z,
    # direção posterior; o módulo permanece entre 2 e 135 graus.
    var knee_peak: float = clampf(knee_amount, deg_to_rad(2.0), max_knee_flex)
    var left_knee: Array[float] = [
        -minf(knee_peak * 0.08, max_knee_flex),
        -knee_peak,
        -knee_peak * (0.12 if is_run else 0.18),
        -knee_peak * (0.46 if is_run else 0.32),
        -minf(knee_peak * 0.08, max_knee_flex)
    ]
    var right_knee: Array[float] = [
        -minf(knee_peak * 0.08, max_knee_flex),
        -knee_peak * (0.46 if is_run else 0.32),
        -knee_peak * (0.12 if is_run else 0.18),
        -knee_peak,
        -minf(knee_peak * 0.08, max_knee_flex)
    ]
    _add_rotation_track(animation, &"LeftLowerLeg", left_knee)
    _add_rotation_track(animation, &"RightLowerLeg", right_knee)

    _add_rotation_track(animation, &"LeftUpperArm", [0.0, -arm_amount, 0.0, arm_amount, 0.0])
    _add_rotation_track(animation, &"RightUpperArm", [0.0, arm_amount, 0.0, -arm_amount, 0.0])
    var elbow_flex: float = deg_to_rad(90.0) if is_run else deg_to_rad(42.0)
    if animation_name == "sprint":
        elbow_flex = deg_to_rad(96.0)
    _add_rotation_track(animation, &"LeftForearm", [-elbow_flex, -elbow_flex * 0.92, -elbow_flex, -elbow_flex * 0.92, -elbow_flex])
    _add_rotation_track(animation, &"RightForearm", [-elbow_flex, -elbow_flex * 0.92, -elbow_flex, -elbow_flex * 0.92, -elbow_flex])

    var pelvis_twist: float = 0.075 if is_walk_or_run else 0.0
    var chest_twist: float = -pelvis_twist * 0.82
    var lateral_hip_drop: float = 0.035 if animation_name == "walk" else (0.045 if is_run else 0.0)
    _add_euler_rotation_track(animation, &"Hips", [
        Vector3.ZERO,
        Vector3(0.0, pelvis_twist, lateral_hip_drop),
        Vector3.ZERO,
        Vector3(0.0, -pelvis_twist, -lateral_hip_drop),
        Vector3.ZERO
    ])
    _add_euler_rotation_track(animation, &"Chest", [
        Vector3(locomotion_spine_amount * 0.16, chest_twist, 0.0),
        Vector3(locomotion_spine_amount * 0.16, chest_twist, 0.0),
        Vector3.ZERO,
        Vector3(-locomotion_spine_amount * 0.16, -chest_twist, 0.0),
        Vector3(-locomotion_spine_amount * 0.16, -chest_twist, 0.0)
    ])
    _add_rotation_track(animation, &"Head", [0.0, -locomotion_spine_amount * 0.16, 0.0, locomotion_spine_amount * 0.16, 0.0])
    var idle_breath: float = 0.012 if animation_name == "idle" else 0.0
    _add_position_track(animation, &"Chest", [
        Vector3.ZERO,
        Vector3(0.0, idle_breath * 0.5, 0.0),
        Vector3(0.0, idle_breath, 0.0),
        Vector3(0.0, idle_breath * 0.5, 0.0),
        Vector3.ZERO
    ])

    var pelvis_bob: float = 0.025 if animation_name == "walk" else (0.045 if is_run else 0.0)
    _add_position_track(animation, &"Hips", [
        Vector3.ZERO,
        Vector3(0.0, pelvis_bob, 0.0),
        Vector3.ZERO,
        Vector3(0.0, pelvis_bob * 0.65, 0.0),
        Vector3.ZERO
    ])
    var foot_lift: float = 0.08 if animation_name == "walk" else (0.14 if animation_name == "run" else 0.16)
    _add_position_track(animation, &"LeftFoot", [
        Vector3.ZERO,
        Vector3(0.0, foot_lift, 0.0),
        Vector3(0.0, foot_lift * 0.25, 0.0),
        Vector3.ZERO,
        Vector3.ZERO
    ])
    _add_position_track(animation, &"RightFoot", [
        Vector3.ZERO,
        Vector3.ZERO,
        Vector3(0.0, foot_lift * 0.25, 0.0),
        Vector3(0.0, foot_lift, 0.0),
        Vector3.ZERO
    ])
    _add_rotation_track(animation, &"LeftFoot", [0.12, -0.08, -0.18, 0.10, 0.12])
    _add_rotation_track(animation, &"RightFoot", [-0.18, 0.10, 0.12, -0.08, -0.18])
    return animation


func _make_action_animation(animation_name: String) -> Animation:
    var animation: Animation = Animation.new()
    var spine: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
    var left_leg: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
    var right_leg: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
    var left_knee: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
    var right_knee: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
    var left_arm: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
    var right_arm: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
    var forearm: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
    var left_shoulder: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
    var right_shoulder: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
    var hip_height: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
    var loop_animation: bool = false

    match animation_name:
        "slide":
            animation.length = 0.85
            spine = [0.0, -0.52, -0.78, -0.38, -0.08]
            left_leg = [0.0, 0.28, 0.46, 0.22, 0.0]
            right_leg = [0.0, -0.18, -0.30, -0.12, 0.0]
            left_knee = [0.0, -0.72, -1.05, -0.66, 0.0]
            right_knee = [0.0, -0.30, -0.18, -0.42, 0.0]
            left_arm = [0.0, 0.20, 0.32, 0.12, 0.0]
            right_arm = [0.0, 0.20, 0.32, 0.12, 0.0]
            forearm = [0.0, -0.35, -0.42, -0.22, 0.0]
            hip_height = [Vector3.ZERO, Vector3(0.0, -0.10, 0.0), Vector3(0.0, -0.16, 0.0), Vector3(0.0, -0.12, 0.0), Vector3.ZERO]
        "jump":
            animation.length = 0.72
            spine = [0.0, -0.12, -0.04, 0.10, 0.02]
            left_leg = [0.0, 0.20, 0.34, 0.16, 0.0]
            right_leg = [0.0, 0.16, 0.30, 0.12, 0.0]
            left_knee = [0.0, -0.62, -0.88, -0.34, 0.0]
            right_knee = [0.0, -0.54, -0.78, -0.28, 0.0]
            left_arm = [0.0, 0.62, 0.92, 0.34, 0.0]
            right_arm = [0.0, 0.62, 0.92, 0.34, 0.0]
            forearm = [0.0, -0.48, -0.58, -0.28, 0.0]
            hip_height = [Vector3.ZERO, Vector3(0.0, -0.05, 0.0), Vector3(0.0, 0.08, 0.0), Vector3(0.0, 0.04, 0.0), Vector3.ZERO]
        "fall":
            animation.length = 0.86
            loop_animation = true
            spine = [0.06, 0.12, 0.08, 0.02, 0.06]
            left_leg = [0.12, 0.20, 0.12, 0.04, 0.12]
            right_leg = [-0.08, -0.16, -0.08, 0.02, -0.08]
            left_knee = [-0.22, -0.34, -0.26, -0.18, -0.22]
            right_knee = [-0.18, -0.28, -0.22, -0.16, -0.18]
            left_arm = [-0.18, -0.24, -0.20, -0.14, -0.18]
            right_arm = [0.18, 0.24, 0.20, 0.14, 0.18]
            left_shoulder = [-0.42, -0.58, -0.62, -0.48, -0.42]
            right_shoulder = [0.42, 0.58, 0.62, 0.48, 0.42]
            forearm = [-0.34, -0.42, -0.36, -0.30, -0.34]
        "vault":
            animation.length = 0.45
            spine = [0.0, -0.22, -0.30, -0.12, 0.0]
            left_leg = [0.0, 0.22, 0.42, -0.12, 0.0]
            right_leg = [0.0, 0.12, -0.18, 0.30, 0.0]
            left_knee = [0.0, -0.62, -0.92, -0.30, 0.0]
            right_knee = [0.0, -0.48, -0.28, -0.72, 0.0]
            left_arm = [0.0, 0.82, 1.02, 0.38, 0.0]
            right_arm = [0.0, 0.82, 1.02, 0.38, 0.0]
            forearm = [0.0, -0.58, -0.70, -0.30, 0.0]
            hip_height = [Vector3.ZERO, Vector3(0.0, -0.06, 0.0), Vector3(0.0, 0.10, 0.0), Vector3(0.0, 0.02, 0.0), Vector3.ZERO]
        "mantle":
            animation.length = 0.621
            spine = [0.0, -0.50, -0.58, -0.30, 0.0]
            left_leg = [0.0, 0.26, 0.52, 0.34, 0.0]
            right_leg = [0.0, 0.18, 0.36, 0.20, 0.0]
            left_knee = [0.0, -0.70, -1.02, -0.78, 0.0]
            right_knee = [0.0, -0.42, -0.62, -0.48, 0.0]
            left_arm = [0.0, 1.02, 1.18, 0.62, 0.0]
            right_arm = [0.0, 1.02, 1.18, 0.62, 0.0]
            forearm = [0.0, -0.72, -0.82, -0.42, 0.0]
            hip_height = [Vector3.ZERO, Vector3(0.0, -0.08, 0.0), Vector3(0.0, 0.12, 0.0), Vector3(0.0, 0.18, 0.0), Vector3.ZERO]
        "wall_run":
            animation.length = 0.76
            loop_animation = true
            spine = [0.06, 0.12, 0.06, 0.0, 0.06]
            left_leg = [0.28, -0.18, -0.28, 0.18, 0.28]
            right_leg = [-0.28, 0.18, 0.28, -0.18, -0.28]
            left_knee = [-0.72, -0.30, -0.18, -0.62, -0.72]
            right_knee = [-0.18, -0.62, -0.72, -0.30, -0.18]
            left_arm = [-0.62, -0.28, 0.18, 0.58, -0.62]
            right_arm = [0.28, 0.62, 0.58, 0.18, 0.28]
            left_shoulder = [-0.18, -0.30, -0.24, -0.12, -0.18]
            right_shoulder = [0.18, 0.30, 0.24, 0.12, 0.18]
            forearm = [-0.52, -0.36, -0.30, -0.46, -0.52]
        "rail_run":
            animation.length = 0.82
            loop_animation = true
            spine = [0.04, 0.10, 0.06, -0.02, 0.04]
            left_leg = [0.18, -0.12, -0.18, 0.12, 0.18]
            right_leg = [-0.18, 0.12, 0.18, -0.12, -0.18]
            left_knee = [-0.48, -0.22, -0.18, -0.42, -0.48]
            right_knee = [-0.18, -0.42, -0.48, -0.22, -0.18]
            left_arm = [-0.72, -0.48, -0.28, -0.56, -0.72]
            right_arm = [0.72, 0.48, 0.28, 0.56, 0.72]
            left_shoulder = [-0.24, -0.32, -0.28, -0.20, -0.24]
            right_shoulder = [0.24, 0.32, 0.28, 0.20, 0.24]
            forearm = [-0.38, -0.30, -0.26, -0.34, -0.38]
        "blocked":
            animation.length = 0.28
            spine = [0.0, 0.14, 0.20, 0.08, 0.0]
            left_leg = [0.0, -0.08, -0.14, -0.04, 0.0]
            right_leg = [0.0, -0.08, -0.14, -0.04, 0.0]
            left_knee = [0.0, -0.24, -0.38, -0.16, 0.0]
            right_knee = [0.0, -0.24, -0.38, -0.16, 0.0]
            left_arm = [0.0, 0.38, 0.52, 0.20, 0.0]
            right_arm = [0.0, 0.38, 0.52, 0.20, 0.0]
            forearm = [0.0, -0.28, -0.36, -0.14, 0.0]
            hip_height = [Vector3.ZERO, Vector3(0.0, -0.03, 0.0), Vector3(0.0, -0.06, 0.0), Vector3(0.0, -0.02, 0.0), Vector3.ZERO]
        "landing":
            animation.length = 0.54
            spine = [0.0, -0.32, -0.38, -0.14, 0.0]
            left_leg = [0.0, 0.24, 0.36, 0.12, 0.0]
            right_leg = [0.0, 0.22, 0.34, 0.10, 0.0]
            left_knee = [0.0, -0.72, -0.92, -0.42, 0.0]
            right_knee = [0.0, -0.68, -0.88, -0.38, 0.0]
            left_arm = [0.0, 0.28, 0.36, 0.12, 0.0]
            right_arm = [0.0, 0.28, 0.36, 0.12, 0.0]
            forearm = [0.0, -0.24, -0.30, -0.10, 0.0]
        _:
            animation.length = 0.8

    animation.loop_mode = Animation.LOOP_LINEAR if loop_animation else Animation.LOOP_NONE
    var chest_angles: Array[float] = []
    var head_angles: Array[float] = []
    for spine_angle: float in spine:
        chest_angles.append(-spine_angle * 0.18)
        head_angles.append(-spine_angle * 0.28)
    _add_rotation_track(animation, &"Spine", spine)
    _add_rotation_track(animation, &"Chest", chest_angles)
    _add_rotation_track(animation, &"Head", head_angles)
    _add_rotation_track(animation, &"LeftUpperLeg", left_leg)
    _add_rotation_track(animation, &"RightUpperLeg", right_leg)
    _add_rotation_track(animation, &"LeftLowerLeg", left_knee)
    _add_rotation_track(animation, &"RightLowerLeg", right_knee)
    _add_rotation_track(animation, &"LeftUpperArm", left_arm)
    _add_rotation_track(animation, &"RightUpperArm", right_arm)
    _add_rotation_track(animation, &"LeftForearm", forearm)
    _add_rotation_track(animation, &"RightForearm", forearm)
    _add_axis_rotation_track(animation, &"LeftShoulder", Vector3.BACK, left_shoulder)
    _add_axis_rotation_track(animation, &"RightShoulder", Vector3.BACK, right_shoulder)
    _add_position_track(animation, &"Hips", hip_height)
    return animation


func _add_rotation_track(animation: Animation, bone_name: StringName, angles: Array[float]) -> void:
    _add_axis_rotation_track(animation, bone_name, Vector3.RIGHT, angles)


func _add_axis_rotation_track(
    animation: Animation,
    bone_name: StringName,
    axis: Vector3,
    angles: Array[float]
) -> void:
    var track_index: int = animation.add_track(Animation.TYPE_ROTATION_3D)
    animation.track_set_path(track_index, NodePath("Skeleton3D:" + String(bone_name)))
    animation.track_set_interpolation_type(
        track_index,
        Animation.INTERPOLATION_CUBIC
        if animation.loop_mode == Animation.LOOP_NONE
        else Animation.INTERPOLATION_LINEAR
    )
    for key_index: int in range(angles.size()):
        var time: float = animation.length * float(key_index) / float(maxi(angles.size() - 1, 1))
        var rotation: Quaternion = Quaternion(axis.normalized(), angles[key_index])
        animation.track_insert_key(track_index, time, rotation)


func _add_euler_rotation_track(
    animation: Animation,
    bone_name: StringName,
    rotations: Array[Vector3]
) -> void:
    var track_index: int = animation.add_track(Animation.TYPE_ROTATION_3D)
    animation.track_set_path(track_index, NodePath("Skeleton3D:" + String(bone_name)))
    animation.track_set_interpolation_type(track_index, Animation.INTERPOLATION_LINEAR)
    for key_index: int in range(rotations.size()):
        var time: float = animation.length * float(key_index) / float(maxi(rotations.size() - 1, 1))
        var rotation: Quaternion = Basis.from_euler(rotations[key_index]).get_rotation_quaternion()
        animation.track_insert_key(track_index, time, rotation)


func _add_position_track(animation: Animation, bone_name: StringName, positions: Array[Vector3]) -> void:
    var track_index: int = animation.add_track(Animation.TYPE_POSITION_3D)
    animation.track_set_path(track_index, NodePath("Skeleton3D:" + String(bone_name)))
    animation.track_set_interpolation_type(
        track_index,
        Animation.INTERPOLATION_CUBIC
        if animation.loop_mode == Animation.LOOP_NONE
        else Animation.INTERPOLATION_LINEAR
    )
    for key_index: int in range(positions.size()):
        var time: float = animation.length * float(key_index) / float(maxi(positions.size() - 1, 1))
        animation.track_insert_key(track_index, time, positions[key_index])


func _build_animation_tree() -> void:
    var state_machine: AnimationNodeStateMachine = AnimationNodeStateMachine.new()
    var locomotion: AnimationNodeBlendSpace1D = AnimationNodeBlendSpace1D.new()
    locomotion.min_space = 0.0
    locomotion.max_space = 3.0
    _add_animation_point(locomotion, "parkour/idle", 0.0)
    _add_animation_point(locomotion, "parkour/walk", 0.8)
    _add_animation_point(locomotion, "parkour/run", 1.8)
    _add_animation_point(locomotion, "parkour/sprint", 3.0)
    state_machine.add_node("Locomotion", locomotion, Vector2(260.0, 160.0))

    var air: AnimationNodeBlendSpace1D = AnimationNodeBlendSpace1D.new()
    air.min_space = -1.0
    air.max_space = 1.0
    _add_animation_point(air, "parkour/jump", -1.0)
    _add_animation_point(air, "parkour/fall", 1.0)
    state_machine.add_node("Air", air, Vector2(500.0, 40.0))
    _add_state_animation(state_machine, "Slide", "parkour/slide", Vector2(500.0, 160.0))
    _add_state_animation(state_machine, "Vault", "parkour/vault", Vector2(740.0, 100.0))
    _add_state_animation(state_machine, "Mantle", "parkour/mantle", Vector2(740.0, 220.0))
    _add_state_animation(state_machine, "WallRun", "parkour/wall_run", Vector2(500.0, 300.0))
    _add_state_animation(state_machine, "RailRun", "parkour/rail_run", Vector2(740.0, 340.0))
    _add_state_animation(state_machine, "Landing", "parkour/landing", Vector2(260.0, 300.0))
    _add_state_animation(state_machine, "Blocked", "parkour/blocked", Vector2(20.0, 300.0))

    var states: Array[StringName] = [&"Locomotion", &"Air", &"Slide", &"Vault", &"Mantle", &"WallRun", &"RailRun", &"Landing", &"Blocked"]
    for source: StringName in states:
        for destination: StringName in states:
            if source == destination:
                continue
            var transition: AnimationNodeStateMachineTransition = AnimationNodeStateMachineTransition.new()
            transition.xfade_time = _transition_time(source, destination)
            transition.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_ENABLED
            state_machine.add_transition(source, destination, transition)

    _animation_tree = AnimationTree.new()
    _animation_tree.name = "AnimationTree"
    _animation_tree.tree_root = state_machine
    _animation_tree.anim_player = NodePath("../AnimationPlayer")
    add_child(_animation_tree)
    _animation_tree.active = true
    _playback = _animation_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
    if _playback != null:
        _playback.start("Locomotion")


func _add_animation_point(space: AnimationNodeBlendSpace1D, animation_path: String, position: float) -> void:
    var node: AnimationNodeAnimation = AnimationNodeAnimation.new()
    node.animation = animation_path
    space.add_blend_point(node, position)


func _add_state_animation(
    state_machine: AnimationNodeStateMachine,
    state_name: String,
    animation_path: String,
    graph_position: Vector2
) -> void:
    var node: AnimationNodeAnimation = AnimationNodeAnimation.new()
    node.animation = animation_path
    state_machine.add_node(state_name, node, graph_position)


func _transition_time(source: StringName, destination: StringName) -> float:
    if destination == &"Blocked":
        return 0.08
    if destination == &"Slide":
        return 0.12
    if destination == &"Vault" or destination == &"Mantle" or destination == &"WallRun" or destination == &"RailRun":
        return 0.10
    if destination == &"Air" or source == &"Air":
        return 0.12
    if destination == &"Landing":
        return 0.14
    return 0.18


func _build_leg_ik() -> void:
    var targets: Node3D = Node3D.new()
    targets.name = "FootIKTargets"
    add_child(targets)
    _left_foot_target = _make_foot_target(targets, "LeftFootTarget", Vector3(-0.12, -0.82, -0.02))
    _right_foot_target = _make_foot_target(targets, "RightFootTarget", Vector3(0.12, -0.82, -0.02))

    _left_ik = _make_leg_solver("LeftLegIK", &"LeftUpperLeg", &"LeftFoot", _left_foot_target, Vector3(-0.22, -0.45, 0.35))
    _right_ik = _make_leg_solver("RightLegIK", &"RightUpperLeg", &"RightFoot", _right_foot_target, Vector3(0.22, -0.45, 0.35))


func _make_foot_target(parent: Node3D, target_name: String, local_position: Vector3) -> Node3D:
    var target: Node3D = Node3D.new()
    target.name = target_name
    target.position = local_position
    parent.add_child(target)
    return target


func _make_leg_solver(
    solver_name: String,
    root_bone: StringName,
    tip_bone: StringName,
    target: Node3D,
    pole: Vector3
) -> SkeletonIK3D:
    var solver: SkeletonIK3D = SkeletonIK3D.new()
    solver.name = solver_name
    solver.root_bone = String(root_bone)
    solver.tip_bone = String(tip_bone)
    solver.magnet = pole
    solver.use_magnet = true
    solver.influence = 0.75
    solver.max_iterations = 8
    solver.min_distance = 0.01
    _skeleton.add_child(solver)
    solver.target_node = solver.get_path_to(target)
    solver.start()
    return solver


func _update_foot_targets(on_floor: bool) -> void:
    if _left_foot_target == null or _right_foot_target == null:
        return
    if not on_floor:
        _left_foot_target.position.y = -0.82
        _right_foot_target.position.y = -0.82
        return
    _probe_foot(_left_foot_target, Vector3(-0.12, -0.55, -0.02))
    _probe_foot(_right_foot_target, Vector3(0.12, -0.55, -0.02))


func _probe_foot(target: Node3D, local_origin: Vector3) -> void:
    var origin: Vector3 = global_transform * local_origin + Vector3.UP * foot_probe_height
    var destination: Vector3 = origin + Vector3.DOWN * foot_probe_distance
    var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, destination, foot_collision_mask)
    var parent_body: CollisionObject3D = get_parent() as CollisionObject3D
    if parent_body != null:
        query.exclude = [parent_body.get_rid()]
    var world: World3D = get_world_3d()
    if world == null:
        return
    var hit: Dictionary = world.direct_space_state.intersect_ray(query)
    if hit.is_empty():
        target.position.y = -0.86
        return
    var hit_position: Vector3 = Vector3(hit["position"])
    var local_hit: Vector3 = global_transform.affine_inverse() * hit_position
    target.position.y = clampf(local_hit.y + 0.13, -0.90, -0.72)
    target.position.x = local_origin.x
    target.position.z = local_origin.z
