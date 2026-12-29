extends SceneTree

var _failures: int = 0


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var rig_script: Script = load("res://scripts/player/skeletal_parkour_rig.gd") as Script
    _expect(rig_script != null, "O script do rig esquelético deve carregar.")
    if rig_script == null:
        quit(1)
        return

    var rig: Node3D = Node3D.new()
    rig.set_script(rig_script)
    root.add_child(rig)
    await process_frame
    await process_frame

    var skeleton: Skeleton3D = rig.get_node_or_null("Skeleton3D") as Skeleton3D
    var player: AnimationPlayer = rig.get_node_or_null("AnimationPlayer") as AnimationPlayer
    var tree: AnimationTree = rig.get_node_or_null("AnimationTree") as AnimationTree
    _expect(skeleton != null, "O rig deve construir um Skeleton3D.")
    _expect(skeleton != null and skeleton.get_bone_count() >= 17, "A hierarquia deve conter os ossos do tronco, braços e pernas.")
    _expect(rig.has_node("Skeleton3D/LeftDeltoid"), "O ombro esquerdo deve conectar o tronco ao braço.")
    _expect(rig.has_node("Skeleton3D/RightDeltoid"), "O ombro direito deve conectar o tronco ao braço.")
    _expect(rig.has_node("Skeleton3D/LeftHandMesh"), "A mão esquerda deve existir para poses de contato.")
    _expect(rig.has_node("Skeleton3D/RightHandMesh"), "A mão direita deve existir para poses de contato.")
    _expect(rig.has_node("Skeleton3D/LeftHandIK"), "A mão esquerda deve possuir solver de IK.")
    _expect(rig.has_node("Skeleton3D/RightHandIK"), "A mão direita deve possuir solver de IK.")
    _expect(player != null, "O rig deve construir um AnimationPlayer.")
    var required_animations: Array[StringName] = [
        &"parkour/idle",
        &"parkour/walk",
        &"parkour/run",
        &"parkour/sprint",
        &"parkour/slide",
        &"parkour/jump",
        &"parkour/fall",
        &"parkour/vault",
        &"parkour/mantle",
        &"parkour/wall_run",
        &"parkour/rail_run",
        &"parkour/landing",
        &"parkour/blocked"
    ]
    var action_animation_names: Array[StringName] = [
        &"parkour/slide",
        &"parkour/jump",
        &"parkour/fall",
        &"parkour/vault",
        &"parkour/mantle",
        &"parkour/wall_run",
        &"parkour/rail_run",
        &"parkour/landing",
        &"parkour/blocked"
    ]
    for action_name: StringName in action_animation_names:
        if player == null or not player.has_animation(action_name):
            continue
        var action_animation: Animation = player.get_animation(action_name)
        _expect(
            action_animation.get_track_count() >= 10,
            "%s deve animar tronco, membros e pelve, não apenas uma pose estática." % String(action_name)
        )
        var expected_interpolation: int = (
            Animation.INTERPOLATION_LINEAR
            if action_animation.loop_mode == Animation.LOOP_LINEAR
            else Animation.INTERPOLATION_CUBIC
        )
        var has_chest_track: bool = false
        var has_head_track: bool = false
        for track_index: int in range(action_animation.get_track_count()):
            _expect(
                action_animation.track_get_key_count(track_index) == 5,
                "%s deve ter cinco fases de movimento para transições mais orgânicas." % String(action_name)
            )
            _expect(
                action_animation.track_get_interpolation_type(track_index) == expected_interpolation,
                "%s deve usar interpolação suave em ações e interpolação leve nos ciclos." % String(action_name)
            )
            var track_path: String = String(action_animation.track_get_path(track_index))
            has_chest_track = has_chest_track or track_path == "Skeleton3D:Chest"
            has_head_track = has_head_track or track_path == "Skeleton3D:Head"
        _expect(has_chest_track, "%s deve transmitir movimento do tronco ao tórax." % String(action_name))
        _expect(has_head_track, "%s deve manter a cabeça integrada à ação." % String(action_name))

    if player != null:
        var fall_animation: Animation = player.get_animation(&"parkour/fall")
        var wall_animation: Animation = player.get_animation(&"parkour/wall_run")
        var rail_animation: Animation = player.get_animation(&"parkour/rail_run")
        _expect(fall_animation.loop_mode == Animation.LOOP_LINEAR, "A queda deve manter uma pose cíclica suave.")
        _expect(wall_animation.loop_mode == Animation.LOOP_LINEAR, "Wall Run deve repetir o ciclo de passadas.")
        _expect(rail_animation.loop_mode == Animation.LOOP_LINEAR, "Rail Run deve repetir o ciclo de equilíbrio.")
        for loop_animation: Animation in [fall_animation, wall_animation, rail_animation]:
            for track_index: int in range(loop_animation.get_track_count()):
                var first_pose: Variant = loop_animation.track_get_key_value(track_index, 0)
                var last_pose: Variant = loop_animation.track_get_key_value(
                    track_index,
                    loop_animation.track_get_key_count(track_index) - 1
                )
                _expect(
                    first_pose == last_pose,
                    "Ciclos de Fall/Wall Run/Rail Run devem fechar sem salto entre último e primeiro quadro."
                )
        for one_shot_name: StringName in [
            &"parkour/slide",
            &"parkour/jump",
            &"parkour/vault",
            &"parkour/mantle",
            &"parkour/landing",
            &"parkour/blocked"
        ]:
            var one_shot: Animation = player.get_animation(one_shot_name)
            _expect(
                one_shot.loop_mode == Animation.LOOP_NONE,
                "%s deve terminar sem reiniciar abruptamente." % String(one_shot_name)
            )
        var slide_animation: Animation = player.get_animation(&"parkour/slide")
        var vault_animation: Animation = player.get_animation(&"parkour/vault")
        var mantle_animation: Animation = player.get_animation(&"parkour/mantle")
        var movement_config: PlayerMovementConfig = PlayerMovementConfig.new()
        var landing_animation: Animation = player.get_animation(&"parkour/landing")
        var blocked_animation: Animation = player.get_animation(&"parkour/blocked")
        _expect(
            is_equal_approx(slide_animation.length, movement_config.slide_duration),
            "A animação Slide deve durar o mesmo que o estado físico de deslizamento."
        )
        _expect(
            is_equal_approx(vault_animation.length, movement_config.traversal_duration),
            "A animação Vault deve terminar junto com a trajetória física."
        )
        _expect(
            is_equal_approx(mantle_animation.length, 0.95),
            "A animação Mantle deve reservar tempo para o apoio e a puxada."
        )
        _expect(
            is_equal_approx(landing_animation.length, movement_config.landing_recovery_duration),
            "O estado de aterrissagem deve permanecer ativo até o fim do clipe."
        )
        _expect(
            is_equal_approx(blocked_animation.length, movement_config.blocked_reaction_duration),
            "A reação visual de bloqueio deve acompanhar o tempo de parada do controlador."
        )
        var slide_spine_track: int = -1
        var vault_spine_track: int = -1
        var mantle_spine_track: int = -1
        for track_index: int in range(slide_animation.get_track_count()):
            if String(slide_animation.track_get_path(track_index)) == "Skeleton3D:Spine":
                slide_spine_track = track_index
        for track_index: int in range(vault_animation.get_track_count()):
            if String(vault_animation.track_get_path(track_index)) == "Skeleton3D:Spine":
                vault_spine_track = track_index
        for track_index: int in range(mantle_animation.get_track_count()):
            if String(mantle_animation.track_get_path(track_index)) == "Skeleton3D:Spine":
                mantle_spine_track = track_index
        _expect(
            slide_spine_track >= 0 and vault_spine_track >= 0 and mantle_spine_track >= 0,
            "Slide, Vault e Mantle precisam de trilhas próprias para o tronco."
        )
        if slide_spine_track >= 0 and vault_spine_track >= 0 and mantle_spine_track >= 0:
            var slide_pose: Quaternion = slide_animation.track_get_key_value(slide_spine_track, 2)
            var vault_pose: Quaternion = vault_animation.track_get_key_value(vault_spine_track, 2)
            var mantle_pose: Quaternion = mantle_animation.track_get_key_value(mantle_spine_track, 2)
            _expect(
                absf(slide_pose.dot(vault_pose)) < 0.995
                and absf(vault_pose.dot(mantle_pose)) < 0.995,
                "Slide, Vault e Mantle não podem reutilizar a mesma pose central."
            )
        var mantle_left_arm_track: int = -1
        var mantle_right_arm_track: int = -1
        for track_index: int in range(mantle_animation.get_track_count()):
            var track_path: String = String(mantle_animation.track_get_path(track_index))
            if track_path == "Skeleton3D:LeftUpperArm":
                mantle_left_arm_track = track_index
            elif track_path == "Skeleton3D:RightUpperArm":
                mantle_right_arm_track = track_index
        _expect(
            mantle_left_arm_track >= 0 and mantle_right_arm_track >= 0,
            "Mantle deve animar os dois braços para apoiar a subida."
        )
        if mantle_left_arm_track >= 0 and mantle_right_arm_track >= 0:
            var mantle_left_reach: Quaternion = mantle_animation.track_get_key_value(mantle_left_arm_track, 2)
            var mantle_right_reach: Quaternion = mantle_animation.track_get_key_value(mantle_right_arm_track, 2)
            _expect(
                absf(mantle_left_reach.dot(mantle_right_reach)) > 0.999,
                "Os dois braços devem alcançar a borda juntos durante o Mantle."
            )
        var fall_animation: Animation = player.get_animation(&"parkour/fall")
        var fall_left_shoulder_track: int = -1
        var fall_right_shoulder_track: int = -1
        for track_index: int in range(fall_animation.get_track_count()):
            var track_path: String = String(fall_animation.track_get_path(track_index))
            if track_path == "Skeleton3D:LeftShoulder":
                fall_left_shoulder_track = track_index
            elif track_path == "Skeleton3D:RightShoulder":
                fall_right_shoulder_track = track_index
        _expect(
            fall_left_shoulder_track >= 0 and fall_right_shoulder_track >= 0,
            "Fall deve abrir os ombros para estabilizar a pose aérea."
        )
        if fall_left_shoulder_track >= 0 and fall_right_shoulder_track >= 0:
            var fall_left_rotation: Quaternion = fall_animation.track_get_key_value(fall_left_shoulder_track, 2)
            var fall_right_rotation: Quaternion = fall_animation.track_get_key_value(fall_right_shoulder_track, 2)
            var fall_left_direction: Vector3 = fall_left_rotation * Vector3.DOWN
            var fall_right_direction: Vector3 = fall_right_rotation * Vector3.DOWN
            _expect(
                fall_left_direction.x < 0.0 and fall_right_direction.x > 0.0,
                "Fall deve abrir os braços para fora, não deixá-los cruzados à frente do corpo."
            )
    var skeleton_node: Node3D = player.get_node_or_null("../Skeleton3D") as Node3D if player != null else null
    _expect(skeleton_node != null, "O Skeleton3D deve ser acessível a partir do AnimationPlayer.")

    for animation_name: StringName in required_animations:
        _expect(
            player != null and player.has_animation(animation_name),
            "A animação %s deve estar registrada." % String(animation_name)
        )
    _expect(tree != null and tree.active, "O AnimationTree deve estar ativo.")
    if rig.has_method("_get_locomotion_blend_speed"):
        _expect(
            is_equal_approx(float(rig.call("_get_locomotion_blend_speed", 3.0)), 0.8),
            "A velocidade de caminhada deve selecionar o ponto walk do BlendSpace."
        )
        _expect(
            is_equal_approx(float(rig.call("_get_locomotion_blend_speed", 6.5)), 1.8),
            "A velocidade normal do personagem deve selecionar o ponto run do BlendSpace."
        )
        _expect(
            is_equal_approx(float(rig.call("_get_locomotion_blend_speed", 9.5)), 3.0),
            "A velocidade de sprint deve selecionar o ponto sprint do BlendSpace."
        )
    else:
        _expect(false, "O rig deve disponibilizar o mapeamento de velocidade de locomoção.")
    if player != null and skeleton != null:
        for animation_name: StringName in required_animations:
            if not player.has_animation(animation_name):
                continue
            var animation: Animation = player.get_animation(animation_name)
            for track_index: int in range(animation.get_track_count()):
                var track_path: NodePath = animation.track_get_path(track_index)
                var track_names: PackedStringArray = track_path.get_concatenated_names()
                _expect(
                    track_names.size() >= 1 and track_names[0] == "Skeleton3D",
                    "A trilha %s deve apontar para Skeleton3D a partir da raiz do AnimationPlayer." % String(track_path)
                )
                var track_subnames: PackedStringArray = track_path.get_concatenated_subnames()
                _expect(
                    track_subnames.size() > 0 and skeleton.find_bone(StringName(track_subnames[0])) >= 0,
                    "A trilha %s deve referenciar um osso existente." % String(track_path)
                )
    var state_machine: AnimationNodeStateMachine = tree.tree_root as AnimationNodeStateMachine if tree != null else null
    var locomotion: AnimationNodeBlendSpace1D = state_machine.get_node("Locomotion") as AnimationNodeBlendSpace1D if state_machine != null else null
    _expect(locomotion != null, "O BlendSpace de locomoção deve existir.")
    _expect(
        locomotion != null and is_equal_approx(locomotion.min_space, 0.0) and is_equal_approx(locomotion.max_space, 3.0),
        "O BlendSpace deve aceitar velocidades de 0 a 3 sem sair dos limites."
    )
    var air_blend: AnimationNodeBlendSpace1D = state_machine.get_node("Air") as AnimationNodeBlendSpace1D if state_machine != null else null
    _expect(
        air_blend != null and is_equal_approx(air_blend.min_space, -1.0) and is_equal_approx(air_blend.max_space, 1.0),
        "O BlendSpace aéreo deve aceitar os valores negativos e positivos do salto e da queda."
    )
    _expect(rig.get_node_or_null("Skeleton3D/LeftLegIK") is SkeletonIK3D, "A perna esquerda deve ter solver IK.")
    _expect(rig.get_node_or_null("Skeleton3D/RightLegIK") is SkeletonIK3D, "A perna direita deve ter solver IK.")
    _expect(rig.get_node_or_null("Skeleton3D/LeftHandIK") is SkeletonIK3D, "A mão esquerda deve ter solver IK.")
    _expect(rig.get_node_or_null("Skeleton3D/RightHandIK") is SkeletonIK3D, "A mão direita deve ter solver IK.")
    var left_solver: SkeletonIK3D = rig.get_node_or_null("Skeleton3D/LeftLegIK") as SkeletonIK3D
    var right_solver: SkeletonIK3D = rig.get_node_or_null("Skeleton3D/RightLegIK") as SkeletonIK3D
    _expect(left_solver != null and left_solver.is_running(), "O solver IK esquerdo deve estar ativo.")
    _expect(right_solver != null and right_solver.is_running(), "O solver IK direito deve estar ativo.")
    if skeleton != null:
        var left_lower_leg: int = skeleton.find_bone(&"LeftLowerLeg")
        var left_foot: int = skeleton.find_bone(&"LeftFoot")
        var right_lower_leg: int = skeleton.find_bone(&"RightLowerLeg")
        var right_foot: int = skeleton.find_bone(&"RightFoot")
        _expect(
            left_lower_leg >= 0 and is_equal_approx(skeleton.get_bone_rest(left_lower_leg).origin.y, -0.48),
            "A canela esquerda deve ter comprimento suficiente para alcançar a altura do tornozelo."
        )
        _expect(
            left_foot >= 0 and is_equal_approx(skeleton.get_bone_rest(left_foot).origin.y, -0.34),
            "O pé esquerdo deve completar o comprimento funcional da perna."
        )
        _expect(
            right_lower_leg >= 0 and is_equal_approx(skeleton.get_bone_rest(right_lower_leg).origin.y, -0.48),
            "A canela direita deve manter o mesmo comprimento da esquerda."
        )
        _expect(
            right_foot >= 0 and is_equal_approx(skeleton.get_bone_rest(right_foot).origin.y, -0.34),
            "O pé direito deve manter o mesmo comprimento do esquerdo."
        )
    var foot_targets: Node3D = rig.get_node_or_null("FootIKTargets") as Node3D
    var left_target: Node3D = foot_targets.get_node_or_null("LeftFootTarget") as Node3D if foot_targets != null else null
    var right_target: Node3D = foot_targets.get_node_or_null("RightFootTarget") as Node3D if foot_targets != null else null
    _expect(
        left_target != null and right_target != null
        and is_equal_approx(left_target.position.y, -0.82)
        and is_equal_approx(right_target.position.y, -0.82),
        "Os alvos iniciais do IK devem ficar próximos da altura do tornozelo, dentro do alcance das pernas."
    )
    if left_solver != null and right_solver != null:
        for _run_iteration: int in range(24):
            rig.call("update_animation", 1.0 / 60.0, &"run", Vector3(0.0, 0.0, -6.5), true)
        _expect(
            left_solver.influence < 0.02 and right_solver.influence < 0.02,
            "O IK deve liberar os pés durante a corrida para preservar o ciclo de passada."
        )
        for _walk_iteration: int in range(24):
            rig.call("update_animation", 1.0 / 60.0, &"walk", Vector3(0.0, 0.0, -3.0), true)
        _expect(
            left_solver.influence < 0.02 and right_solver.influence < 0.02,
            "O IK deve permanecer desligado durante a caminhada."
        )
        for _sprint_iteration: int in range(24):
            rig.call("update_animation", 1.0 / 60.0, &"sprint", Vector3(0.0, 0.0, -9.5), true)
        _expect(
            left_solver.influence < 0.02 and right_solver.influence < 0.02,
            "O IK deve permanecer desligado durante o sprint."
        )
        for _air_iteration: int in range(24):
            rig.call("update_animation", 1.0 / 60.0, &"fall", Vector3(0.0, -4.0, 0.0), false)
        _expect(
            left_solver.influence < 0.02 and right_solver.influence < 0.02,
            "O IK deve permanecer desligado durante a queda."
        )
        var action_states: Array[StringName] = [
            &"slide", &"jump", &"vault", &"mantle",
            &"wall_run", &"rail_run", &"landing", &"blocked"
        ]
        for action_state: StringName in action_states:
            for _action_iteration: int in range(24):
                rig.call(
                    "update_animation",
                    1.0 / 60.0,
                    action_state,
                    Vector3(0.0, 0.0, -5.0),
                    action_state == &"slide" or action_state == &"landing" or action_state == &"blocked"
                )
            _expect(
                left_solver.influence < 0.02 and right_solver.influence < 0.02,
                "O IK não pode sobrescrever a pose da ação %s." % String(action_state)
            )
        for _idle_iteration: int in range(24):
            rig.call("update_animation", 1.0 / 60.0, &"idle", Vector3.ZERO, true)
        _expect(
            left_solver.influence > 0.70 and right_solver.influence > 0.70,
            "O IK deve voltar a assentar os dois pés quando o personagem estiver parado."
        )
    _expect(
        left_solver != null and left_solver.magnet.z > 0.0
        and right_solver != null and right_solver.magnet.z > 0.0,
        "Os pole vectors do IK devem apontar para trás (+Z), oposto à frente do personagem (-Z)."
    )
    _expect(
        left_solver != null and left_solver.magnet.y < -0.2
        and right_solver != null and right_solver.magnet.y < -0.2,
        "Os pole vectors devem ficar na altura aproximada dos joelhos, não acima da pelve."
    )

    if player != null:
        var idle_animation: Animation = player.get_animation(&"parkour/idle")
        var walk_animation: Animation = player.get_animation(&"parkour/walk")
        var run_animation: Animation = player.get_animation(&"parkour/run")
        for track_index: int in range(run_animation.get_track_count()):
            _expect(
                run_animation.track_get_interpolation_type(track_index) == Animation.INTERPOLATION_LINEAR,
                "Locomoção deve manter interpolação linear para reduzir custo no dispositivo móvel."
            )
        _expect(
            is_equal_approx(idle_animation.length, 3.2),
            "O ciclo de repouso deve respirar lentamente, sem oscilar como uma passada."
        )
        var chest_breath_track: int = -1
        for track_index: int in range(idle_animation.get_track_count()):
            if (
                String(idle_animation.track_get_path(track_index)) == "Skeleton3D:Chest"
                and idle_animation.track_get_type(track_index) == Animation.TYPE_POSITION_3D
            ):
                chest_breath_track = track_index
                break
        _expect(chest_breath_track >= 0, "O repouso deve incluir respiração sutil no tórax.")
        if chest_breath_track >= 0:
            var chest_rest: Vector3 = idle_animation.track_get_key_value(chest_breath_track, 0)
            var chest_inhale: Vector3 = idle_animation.track_get_key_value(chest_breath_track, 2)
            _expect(
                chest_inhale.y > chest_rest.y,
                "A animação idle deve elevar discretamente o tórax na inspiração."
            )
        _expect(
            is_equal_approx(walk_animation.length, 1.05),
            "A caminhada deve ter ciclo mais lento que a corrida."
        )
        _expect(
            is_equal_approx(run_animation.length, 0.68),
            "A corrida deve usar ciclo mais rápido que a caminhada."
        )
        var left_knee_track: int = -1
        var left_thigh_track: int = -1
        var left_arm_track: int = -1
        var left_foot_track: int = -1
        var left_foot_lift_track: int = -1
        var right_foot_lift_track: int = -1
        var pelvis_position_track: int = -1
        for track_index: int in range(run_animation.get_track_count()):
            var track_path: String = String(run_animation.track_get_path(track_index))
            if track_path == "Skeleton3D:LeftLowerLeg":
                left_knee_track = track_index
            elif track_path == "Skeleton3D:LeftUpperLeg":
                left_thigh_track = track_index
            elif track_path == "Skeleton3D:LeftUpperArm":
                left_arm_track = track_index
            elif track_path == "Skeleton3D:LeftFoot":
                if run_animation.track_get_type(track_index) == Animation.TYPE_ROTATION_3D:
                    left_foot_track = track_index
                elif run_animation.track_get_type(track_index) == Animation.TYPE_POSITION_3D:
                    left_foot_lift_track = track_index
            elif track_path == "Skeleton3D:RightFoot":
                if run_animation.track_get_type(track_index) == Animation.TYPE_POSITION_3D:
                    right_foot_lift_track = track_index
            elif track_path == "Skeleton3D:Hips":
                if run_animation.track_get_type(track_index) == Animation.TYPE_POSITION_3D:
                    pelvis_position_track = track_index
        _expect(left_knee_track >= 0, "A corrida deve animar a flexão do joelho esquerdo.")
        if left_knee_track >= 0:
            var knee_rotation: Quaternion = run_animation.track_get_key_value(left_knee_track, 1)
            var shin_direction: Vector3 = knee_rotation * Vector3.DOWN
            _expect(
                shin_direction.z > 0.0,
                "A flexão do joelho deve direcionar a canela para trás (+Z), nunca para a frente."
            )
            _expect(
                knee_rotation.get_angle() >= deg_to_rad(70.0)
                and knee_rotation.get_angle() <= deg_to_rad(135.0),
                "A corrida deve flexionar o joelho de forma suficiente, sem ultrapassar 135 graus."
            )
            var sprint_animation: Animation = player.get_animation(&"parkour/sprint")
            var sprint_knee_track: int = -1
            for track_index: int in range(sprint_animation.get_track_count()):
                if String(sprint_animation.track_get_path(track_index)) == "Skeleton3D:LeftLowerLeg":
                    sprint_knee_track = track_index
                    break
            _expect(sprint_knee_track >= 0, "O sprint deve animar o joelho esquerdo.")
            if sprint_knee_track >= 0:
                var sprint_knee: Quaternion = sprint_animation.track_get_key_value(sprint_knee_track, 1)
                _expect(
                    sprint_knee.get_angle() <= deg_to_rad(135.0),
                    "O sprint também deve respeitar o limite articular de 135 graus."
                )
        _expect(
            left_thigh_track >= 0 and left_arm_track >= 0,
            "A corrida deve animar coxa e braço em contra-movimento."
        )
        if left_thigh_track >= 0 and left_arm_track >= 0:
            var thigh_rotation: Quaternion = run_animation.track_get_key_value(left_thigh_track, 1)
            var arm_rotation: Quaternion = run_animation.track_get_key_value(left_arm_track, 1)
            var thigh_direction: Vector3 = thigh_rotation * Vector3.DOWN
            var arm_direction: Vector3 = arm_rotation * Vector3.DOWN
            _expect(
                thigh_direction.z < 0.0 and arm_direction.z > 0.0,
                "Quando a perna esquerda avança, o braço esquerdo deve recuar."
            )
        _expect(
            left_foot_track >= 0,
            "A corrida deve animar o tornozelo e o pé."
        )
        _expect(
            left_foot_lift_track >= 0 and right_foot_lift_track >= 0,
            "A corrida deve elevar os pés alternadamente durante a fase de balanço."
        )
        if left_foot_lift_track >= 0 and right_foot_lift_track >= 0:
            var left_swing: Vector3 = run_animation.track_get_key_value(left_foot_lift_track, 1)
            var right_swing: Vector3 = run_animation.track_get_key_value(right_foot_lift_track, 3)
            var left_support: Vector3 = run_animation.track_get_key_value(left_foot_lift_track, 3)
            var right_support: Vector3 = run_animation.track_get_key_value(right_foot_lift_track, 1)
            _expect(
                left_swing.y >= 0.12 and right_swing.y >= 0.12,
                "A altura de balanço deve ser suficiente para reduzir a passagem do pé pelo chão."
            )
            _expect(
                is_zero_approx(left_support.y) and is_zero_approx(right_support.y),
                "Os pés devem voltar à altura de apoio em fases alternadas."
            )
        if left_foot_track >= 0:
            var heel_contact: Quaternion = run_animation.track_get_key_value(left_foot_track, 0)
            var toe_off: Quaternion = run_animation.track_get_key_value(left_foot_track, 2)
            var heel_contact_toe: Vector3 = heel_contact * Vector3(0.0, 0.0, -1.0)
            var toe_off_direction: Vector3 = toe_off * Vector3(0.0, 0.0, -1.0)
            _expect(
                heel_contact_toe.y > 0.0 and toe_off_direction.y < 0.0,
                "O pé deve levantar a ponta no contato de calcanhar e apontá-la para baixo na propulsão."
            )
        _expect(
            pelvis_position_track >= 0,
            "A corrida deve incluir oscilação vertical da pelve."
        )
        if pelvis_position_track >= 0:
            var pelvis_passing: Vector3 = run_animation.track_get_key_value(pelvis_position_track, 1)
            var pelvis_double_support: Vector3 = run_animation.track_get_key_value(pelvis_position_track, 0)
            _expect(
                pelvis_passing.y > pelvis_double_support.y,
                "A pelve deve subir suavemente durante a fase de passing."
            )
    if player != null:
        var gait_names: Array[StringName] = [&"parkour/walk", &"parkour/run", &"parkour/sprint"]
        var knee_bones: Array[StringName] = [&"LeftLowerLeg", &"RightLowerLeg"]
        for gait_name: StringName in gait_names:
            var gait_animation: Animation = player.get_animation(gait_name)
            for knee_bone: StringName in knee_bones:
                var knee_path: String = "Skeleton3D:" + String(knee_bone)
                var found_knee_track: bool = false
                for track_index: int in range(gait_animation.get_track_count()):
                    if String(gait_animation.track_get_path(track_index)) != knee_path:
                        continue
                    found_knee_track = true
                    for key_index: int in range(gait_animation.track_get_key_count(track_index)):
                        var knee_key: Quaternion = gait_animation.track_get_key_value(track_index, key_index)
                        var posterior_direction: Vector3 = knee_key * Vector3.DOWN
                        _expect(
                            posterior_direction.z >= -0.0001
                            and knee_key.get_angle() <= deg_to_rad(135.0),
                            "%s/%s não pode inverter nem hiperestender o joelho." % [
                                String(gait_name),
                                String(knee_bone)
                            ]
                        )
                _expect(
                    found_knee_track,
                    "%s deve conter a trilha %s." % [String(gait_name), String(knee_bone)]
                )

    _expect(
        state_machine != null and state_machine.has_node("RailRun"),
        "O AnimationTree deve possuir um estado específico para Rail Run."
    )

    var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/playback") as AnimationNodeStateMachinePlayback if tree != null else null
    _expect(playback != null, "O AnimationTree deve disponibilizar o controle de reprodução.")
    if playback != null:
        rig.call("update_animation", 1.0 / 60.0, &"run", Vector3(0.0, 0.0, -5.0), true)
        await process_frame
        rig.call("update_animation", 1.0 / 60.0, &"vault", Vector3(0.0, 1.0, -5.0), false)
        await process_frame
        rig.call("update_animation", 1.0 / 60.0, &"rail_run", Vector3(0.0, 0.0, -7.0), false)
        await process_frame
        _expect(
            playback.get_current_node() == &"RailRun",
            "O controlador deve realmente trocar para a animação Rail Run."
        )
        rig.call("update_animation", 1.0 / 60.0, &"fall", Vector3(0.0, -4.0, 0.0), false)
        await process_frame
        var state_cases: Array[Dictionary] = [
            {"input": &"slide", "expected": &"Slide", "on_floor": true},
            {"input": &"jump", "expected": &"Air", "on_floor": false},
            {"input": &"fall", "expected": &"Air", "on_floor": false},
            {"input": &"vault", "expected": &"Vault", "on_floor": false},
            {"input": &"mantle", "expected": &"Mantle", "on_floor": false},
            {"input": &"wall_run", "expected": &"WallRun", "on_floor": false},
            {"input": &"rail_run", "expected": &"RailRun", "on_floor": false},
            {"input": &"landing", "expected": &"Landing", "on_floor": true},
            {"input": &"blocked", "expected": &"Blocked", "on_floor": true},
            {"input": &"idle", "expected": &"Locomotion", "on_floor": true}
        ]
        for state_case: Dictionary in state_cases:
            var input_state: StringName = StringName(state_case["input"])
            var expected_node: StringName = StringName(state_case["expected"])
            var state_on_floor: bool = bool(state_case["on_floor"])
            var vertical_speed: float = 4.0 if input_state == &"jump" else (-4.0 if input_state == &"fall" else 0.0)
            rig.call(
                "update_animation",
                1.0 / 60.0,
                input_state,
                Vector3(0.0, vertical_speed, -5.0),
                state_on_floor
            )
            await process_frame
            _expect(
                playback.get_current_node() == expected_node,
                "O estado %s deve selecionar o nó de animação %s." % [
                    String(input_state),
                    String(expected_node)
                ]
            )

        var spine_bone: int = skeleton.find_bone(&"Spine") if skeleton != null else -1
        _expect(spine_bone >= 0, "O rig deve possuir o osso Spine para avaliar a pose aplicada.")
        rig.call("update_animation", 1.0 / 60.0, &"vault", Vector3(0.0, 1.0, -5.0), false)
        await create_timer(0.22).timeout
        if spine_bone >= 0:
            var applied_spine_rotation: Quaternion = skeleton.get_bone_pose_rotation(spine_bone)
            _expect(
                applied_spine_rotation.get_angle() > 0.04,
                "O AnimationTree deve aplicar a pose Vault ao esqueleto, não apenas trocar o nome do estado."
            )

    rig.queue_free()
    await process_frame
    if _failures == 0:
        print("SKELETAL PARKOUR RIG TESTS: PASS")
        quit(0)
    else:
        push_error("SKELETAL PARKOUR RIG TESTS: %d falha(s)." % _failures)
        quit(1)


func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)
