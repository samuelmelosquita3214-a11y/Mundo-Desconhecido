extends SceneTree

var _failures: int = 0


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var packed_scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
    _expect(packed_scene != null, "A cena principal de teste deve carregar.")
    if packed_scene == null:
        quit(1)
        return

    var main: Node = packed_scene.instantiate()
    root.add_child(main)
    await process_frame
    await physics_frame

    _expect(main.get_script() == null, "A raiz da cena de teste não deve executar o WorldManager procedural.")
    var floor_root: Node3D = main.get_node_or_null("TestSandbox/FloorLeft") as Node3D
    _expect(floor_root != null, "A arena deve criar os segmentos de piso.")
    _expect(main.get_node_or_null("TestSandbox/FloorRight") != null, "O piso deve manter a faixa lateral direita.")
    _expect(main.get_node_or_null("TestSandbox/FloorFront") != null, "O piso deve manter a área inicial.")
    _expect(main.get_node_or_null("TestSandbox/FloorBack") != null, "O piso deve manter a área após o vão.")
    if floor_root != null:
        var floor_visual: MeshInstance3D = floor_root.get_node_or_null("Visual") as MeshInstance3D
        var floor_collision: CollisionShape3D = floor_root.get_node_or_null("CollisionBody/CollisionShape3D") as CollisionShape3D
        _expect(floor_visual != null, "O piso deve possuir visual.")
        _expect(floor_collision != null, "O piso deve possuir colisão.")
        if floor_visual != null:
            var floor_mesh: BoxMesh = floor_visual.mesh as BoxMesh
            _expect(floor_mesh != null, "O piso deve usar geometria simples.")
            if floor_mesh != null:
                _expect(
                    floor_mesh.size.distance_to(Vector3(17.6, 1.0, 34.0)) < 0.001,
                    "O segmento lateral deve manter geometria compacta."
                )

    _expect(main.get_node_or_null("TestSandbox/VaultObstacle") != null, "A arena deve conter o obstáculo de Vault.")
    _expect(main.get_node_or_null("TestSandbox/MantlePlatform") != null, "A arena deve conter a plataforma de Mantle.")
    _expect(main.get_node_or_null("TestSandbox/WallRunWall") != null, "A arena deve conter a parede de Wall Run.")
    _expect(main.get_node_or_null("TestSandbox/ParkourRail") != null, "A arena deve conter o trilho de Rail Run.")
    var rail_detector_player: ExplorationPlayer = main.get_node_or_null("Player") as ExplorationPlayer
    if rail_detector_player != null:
        var rail_detector: TraversalDetector = rail_detector_player.get_node_or_null("TraversalDetector") as TraversalDetector
        if rail_detector != null:
            var rail_node: Node3D = main.get_node_or_null("TestSandbox/ParkourRail") as Node3D
            var rail_run_height: float = rail_detector.get_rail_run_height(rail_node)
            _expect(
                rail_run_height > rail_detector_player.global_position.y + 1.0,
                "A altura do Rail Run deve posicionar o jogador acima do piso."
            )
    _expect(main.get_node_or_null("TestSandbox/SlideGateTop") != null, "A arena deve conter a passagem de Slide.")
    _expect(main.get_node_or_null("TestSandbox/JumpLandingTwo") != null, "A arena deve conter uma plataforma de aterrissagem após o vão.")

    var player: ExplorationPlayer = main.get_node_or_null("Player") as ExplorationPlayer
    _expect(player != null, "A cena deve instanciar o controlador do jogador.")
    if player != null:
        var visual_rig: SkeletalParkourRig = player.get_node_or_null("Visual") as SkeletalParkourRig
        _expect(visual_rig != null, "O jogador deve possuir o rig esquelético.")
        if visual_rig != null and player.movement_config != null:
            _expect(
                is_equal_approx(visual_rig.walk_speed, player.movement_config.walk_speed)
                and is_equal_approx(visual_rig.run_speed, player.movement_config.run_speed)
                and is_equal_approx(visual_rig.sprint_speed, player.movement_config.sprint_speed),
                "O BlendSpace do rig deve usar as mesmas velocidades do controlador."
            )
        var camera: Camera3D = player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
        _expect(camera != null and camera.current, "A câmera de exploração deve estar ativa.")
        _expect(player.global_position.distance_to(Vector3(0.0, 0.95, 2.5)) < 0.05, "O jogador deve iniciar no ponto de teste.")
        var start_position: Vector3 = player.global_position
        Input.action_press(&"move_forward")
        for _frame: int in range(24):
            await physics_frame
        Input.action_release(&"move_forward")
        _expect(player.global_position.z < start_position.z - 0.1, "O jogador deve conseguir se mover para frente na arena.")
        player.reset_test_position()
        _expect(player.global_position.distance_to(Vector3(0.0, 0.95, 2.5)) < 0.05, "O reset deve devolver o jogador ao spawn.")
        _expect(player.collision_shape.shape == player.get("_standing_shape"), "O reset deve restaurar a colisão em pé.")
        _expect(not InputMap.has_action("jump"), "O jogo não deve exigir botão manual de pulo.")
        _expect(not InputMap.has_action("parkour"), "O jogo não deve exigir botão manual de ação de parkour.")

        player.global_position = Vector3(7.0, 1.15, -4.7)
        await physics_frame
        var detector: TraversalDetector = player.get_node_or_null("TraversalDetector") as TraversalDetector
        _expect(detector != null, "O jogador deve possuir detector de travessia.")
        if detector != null:
            _expect(
                is_equal_approx(detector.vault_max_height, player.movement_config.vault_max_height)
                and is_equal_approx(detector.mantle_max_height, player.movement_config.mantle_max_height)
                and is_equal_approx(detector.traversal_duration, player.movement_config.traversal_duration),
                "O detector deve respeitar os limites configurados no recurso de movimento."
            )
            player.global_position = Vector3(0.0, 0.95, 2.5)
            await physics_frame
            _expect(
                not detector.has_gap_ahead(Vector3(0.0, 0.0, -1.0)),
                "O detector não deve iniciar salto quando o piso continua à frente."
            )
            player.global_position = Vector3(7.0, 1.15, -4.7)
            await physics_frame
            _expect(
                detector.has_gap_ahead(Vector3(0.0, 0.0, -1.0)),
                "O detector deve reconhecer o vão quando há uma plataforma segura do outro lado."
            )
            Input.action_press("move_forward")
            player.velocity = Vector3(0.0, 0.0, -6.0)
            var automatic_jump_started: bool = bool(player.call("_try_automatic_parkour"))
            _expect(automatic_jump_started, "O parkour deve iniciar o salto automaticamente diante do vão.")
            _expect(player.velocity.y > 0.0, "O salto automático deve aplicar impulso vertical.")
            Input.action_release("move_forward")

            player.velocity = Vector3.ZERO
            player.global_position = Vector3(0.0, 0.95, -2.7)
            await physics_frame
            var near_vault_candidate: Dictionary = detector.get_traversal_candidate(Vector3(0.0, 0.0, -1.0))
            _expect(
                int(near_vault_candidate.get("type", TraversalDetector.ObstacleType.NONE)) == TraversalDetector.ObstacleType.VAULT,
                "A sondagem do topo deve funcionar mesmo quando o obstáculo está mais próximo do jogador."
            )
            player.global_position = Vector3(0.0, 0.95, -1.9)
            await physics_frame
            var vault_candidate: Dictionary = detector.get_traversal_candidate(Vector3(0.0, 0.0, -1.0))
            _expect(
                int(vault_candidate.get("type", TraversalDetector.ObstacleType.NONE)) == TraversalDetector.ObstacleType.VAULT,
                "O obstáculo baixo deve ser reconhecido como Vault."
            )
            if int(vault_candidate.get("type", TraversalDetector.ObstacleType.NONE)) == TraversalDetector.ObstacleType.VAULT:
                player.call(
                    "_begin_traversal",
                    ExplorationPlayer.MovementState.VAULT,
                    Vector3(vault_candidate.get("target", Vector3.ZERO)),
                    float(vault_candidate.get("duration", 0.42)),
                    float(vault_candidate.get("height", 0.0))
                )
                _expect(
                    player.get_debug_state_name() == "vault",
                    "A trajetória do Vault deve encontrar altura livre para a cápsula."
                )
            player.reset_test_position()

            player.velocity = Vector3.ZERO
            player.global_position = Vector3(0.0, 0.95, -5.7)
            await physics_frame
            var mantle_candidate: Dictionary = detector.get_traversal_candidate(Vector3(0.0, 0.0, -1.0))
            _expect(
                int(mantle_candidate.get("type", TraversalDetector.ObstacleType.NONE)) == TraversalDetector.ObstacleType.MANTLE,
                "A plataforma elevada deve ser reconhecida como Mantle."
            )
            var mantle_target: Vector3 = Vector3(mantle_candidate.get("target", Vector3.ZERO))
            _expect(
                mantle_target.y > 2.6,
                "O destino do Mantle deve ficar sobre a plataforma, não no chão depois dela."
            )
            if int(mantle_candidate.get("type", TraversalDetector.ObstacleType.NONE)) == TraversalDetector.ObstacleType.MANTLE:
                player.call(
                    "_begin_traversal",
                    ExplorationPlayer.MovementState.MANTLE,
                    Vector3(mantle_candidate.get("target", Vector3.ZERO)),
                    float(mantle_candidate.get("duration", 0.95)),
                    float(mantle_candidate.get("height", 0.0)),
                    Vector3(mantle_candidate.get("contact_point", Vector3.ZERO)),
                    Vector3(mantle_candidate.get("surface_normal", Vector3.FORWARD))
                )
                _expect(
                    player.get_debug_state_name() == "mantle",
                    "A trajetória do Mantle deve alcançar o topo sem atravessar a plataforma."
                )
                _expect(
                    float(mantle_candidate.get("duration", 0.0)) >= 0.95,
                    "O Mantle deve reservar tempo para apoiar as mãos e puxar o corpo."
                )
                var mantle_start_position: Vector3 = player.global_position
                for _mantle_frame: int in range(24):
                    await physics_frame
                _expect(
                    player.global_position.y > mantle_start_position.y + 0.05,
                    "O personagem deve elevar o tronco gradualmente durante a puxada."
                )
                var mantle_rig: SkeletalParkourRig = player.get_node_or_null("Visual") as SkeletalParkourRig
                if mantle_rig != null:
                    var left_hand_ik: SkeletonIK3D = mantle_rig.get_node_or_null("Skeleton3D/LeftHandIK") as SkeletonIK3D
                    var right_hand_ik: SkeletonIK3D = mantle_rig.get_node_or_null("Skeleton3D/RightHandIK") as SkeletonIK3D
                    _expect(
                        left_hand_ik != null and right_hand_ik != null
                        and left_hand_ik.influence > 0.5 and right_hand_ik.influence > 0.5,
                        "As duas mãos devem permanecer apoiadas na borda durante a puxada."
                    )
                for _finish_frame: int in range(33):
                    await physics_frame
                _expect(
                    player.get_debug_state_name() == "landing"
                    and player.global_position.distance_to(mantle_target) < 0.12,
                    "O personagem deve concluir a subida apoiado sobre o objeto, sem teleportar."
                )
            player.reset_test_position()

            # Regressão: o estado LANDING não pode bloquear a detecção do
            # próximo obstáculo quando o personagem ainda conserva velocidade.
            player.global_position = Vector3(0.0, 0.95, -5.7)
            player.velocity = Vector3(0.0, 0.0, -6.0)
            player.set("_auto_parkour_probe_remaining", 1.0)
            player.set("_auto_parkour_cooldown", 1.0)
            Input.action_press("move_forward")
            await physics_frame
            player.call("_set_state", ExplorationPlayer.MovementState.LANDING)
            player.set("_landing_remaining", 0.18)
            player.set("_auto_parkour_probe_remaining", 0.0)
            player.set("_auto_parkour_cooldown", 0.0)
            var chained_parkour: bool = bool(player.call("_try_automatic_parkour"))
            _expect(
                chained_parkour and player.get_debug_state_name() == "mantle",
                "A aterrissagem não deve impedir a entrada automática no próximo Mantle."
            )
            Input.action_release("move_forward")
            player.reset_test_position()

            player.velocity = Vector3.ZERO
            player.global_position = Vector3(-7.0, 0.95, -3.5)
            await physics_frame
            var slide_candidate: Dictionary = detector.get_traversal_candidate(Vector3(0.0, 0.0, -1.0))
            _expect(
                int(slide_candidate.get("type", TraversalDetector.ObstacleType.NONE)) == TraversalDetector.ObstacleType.SLIDE,
                "A passagem baixa deve ser classificada como Slide, não Mantle."
            )

            player.velocity = Vector3.ZERO
            player.global_position = Vector3(0.0, 0.95, -19.5)
            await physics_frame
            var rail_candidate: Dictionary = detector.find_rail(Vector3(0.0, 0.0, -1.0))
            _expect(not rail_candidate.is_empty(), "O jogador deve detectar o trilho antes de alcançá-lo.")
            if not rail_candidate.is_empty():
                player.velocity = Vector3(0.0, 0.0, -7.0)
                player.call("_begin_rail_run", rail_candidate, Vector3(0.0, 0.0, -1.0))
                _expect(
                    player.get_debug_state_name() == "rail_run",
                    "A entrada no Rail Run deve alterar o estado de movimentação."
                )
                for _frame: int in range(20):
                    await physics_frame
                _expect(
                    player.global_position.y > 2.0,
                    "O personagem deve subir suavemente até a altura do trilho."
                )
                _expect(
                    player.get_debug_state_name() == "rail_run",
                    "O personagem deve permanecer no Rail Run após alcançar a altura do trilho."
                )
        player.reset_test_position()

    var mobile_overlay: Control = main.get_node_or_null("MobileControls/Overlay") as Control
    _expect(mobile_overlay != null, "A cena deve incluir a camada de controles touchscreen.")
    if mobile_overlay != null:
        var mobile_buttons: Dictionary = mobile_overlay.get("_button_centers")
        _expect(mobile_buttons.size() == 3, "O HUD mobile deve exibir CORRER, SLIDE e RESET.")
        _expect(
            mobile_buttons.has(&"sprint")
            and mobile_buttons.has(&"slide")
            and mobile_buttons.has(&"reset_test"),
            "Os três botões touchscreen devem estar disponíveis."
        )

    var visual_rig: Node3D = main.get_node_or_null("Player/Visual") as Node3D
    _expect(visual_rig != null, "O personagem deve possuir um nó visual.")
    if visual_rig != null:
        _expect(
            visual_rig.get_node_or_null("Skeleton3D") is Skeleton3D,
            "O personagem deve construir o Skeleton3D procedural."
        )
        _expect(
            visual_rig.get_node_or_null("AnimationPlayer") is AnimationPlayer,
            "O rig deve possuir o AnimationPlayer."
        )
        _expect(
            visual_rig.get_node_or_null("AnimationTree") is AnimationTree,
            "O rig deve possuir o AnimationTree."
        )
        _expect(
            visual_rig.get_node_or_null("Skeleton3D/LeftHandIK") is SkeletonIK3D
            and visual_rig.get_node_or_null("Skeleton3D/RightHandIK") is SkeletonIK3D,
            "O rig deve possuir IK independente para apoiar as duas mãos na borda."
        )

    if _failures == 0:
        print("PARKOUR SANDBOX TESTS: PASS")
        quit(0)
    else:
        push_error("PARKOUR SANDBOX TESTS: %d falha(s)." % _failures)
        quit(1)


func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)
