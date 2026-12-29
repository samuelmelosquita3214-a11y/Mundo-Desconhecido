extends SceneTree

var _failures: int = 0


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var main_scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
    _expect(main_scene != null, "A cena principal deve carregar.")
    if main_scene == null:
        quit(1)
        return

    var main: Node3D = main_scene.instantiate() as Node3D
    root.add_child(main)
    await physics_frame

    var player: ExplorationPlayer = main.get_node_or_null("Player") as ExplorationPlayer
    _expect(player != null, "O controlador do jogador deve existir.")

    var flow_tracker: ParkourFlowTracker = main.get_node_or_null("RunTracker") as ParkourFlowTracker
    _expect(flow_tracker != null, "O sistema de pontuação e cronômetro deve estar ativo na cena principal.")
    _expect(
        get_nodes_in_group("run_start").size() == 1
        and get_nodes_in_group("run_finish").size() == 1,
        "A arena deve possuir exatamente um portal de início e um portal final."
    )
    if player == null:
        quit(1)
        return

    var camera: Camera3D = player.get_node_or_null("CameraPivot/Camera3D") as Camera3D
    _expect(camera != null and camera.current, "A câmera deve estar ativa diretamente no pivô de primeira pessoa.")
    if camera != null:
        _expect(
            camera.get_node_or_null("FirstPersonInteractor") is FirstPersonInteractor,
            "A câmera deve possuir o componente de interação em primeira pessoa."
        )
    _expect(main.get_node_or_null("TestSandbox/DemoSwitch") != null, "A arena deve conter um interruptor interativo.")
    _expect(main.get_node_or_null("TestSandbox/DemoDoor") != null, "A arena deve conter uma porta interativa.")
    _expect(main.get_node_or_null("TestSandbox/DemoTerminal") != null, "A arena deve conter um terminal de ativação.")
    _expect(main.get_node_or_null("TestSandbox/DemoCarryCrate") != null, "A arena deve conter um objeto que possa ser pego e solto.")
    _expect(
        player.get_node_or_null("CameraPivot/SpringArm3D") == null,
        "A câmera não deve depender de SpringArm de terceira pessoa."
    )
    _expect(
        player.get_node_or_null("Visual") == null,
        "O rig esquelético de terceira pessoa não deve ser instanciado na cena principal."
    )
    if camera != null:
        _expect(
            camera.global_position.y > 1.45 and camera.global_position.y < 1.8,
            "A câmera deve ficar na altura aproximada dos olhos do personagem."
        )

    if camera != null:
        var viewmodel: FirstPersonViewmodel = camera.get_node_or_null("FirstPersonViewmodel") as FirstPersonViewmodel
        _expect(viewmodel != null, "O modelo leve de braços em primeira pessoa deve existir.")
        if viewmodel != null:
            var interactor: FirstPersonInteractor = camera.get_node_or_null("FirstPersonInteractor") as FirstPersonInteractor
            _expect(
                interactor != null and interactor.interaction_completed.is_connected(Callable(viewmodel, "_on_interaction_completed")),
                "A interação concluída deve acionar a animação das mãos em primeira pessoa."
            )
            viewmodel.call("_on_interaction_completed", null)
            _expect(
                float(viewmodel.get("_interaction_remaining")) > 0.0,
                "A interação deve iniciar a animação curta de alcance das mãos."
            )
            _expect(
                viewmodel.get_node_or_null("LeftArm") != null
                and viewmodel.get_node_or_null("RightArm") != null,
                "Os dois braços devem estar disponíveis para animações de pulo, slide e travessia."
            )
            var left_hand: Node3D = viewmodel.get_node_or_null("LeftArm/Hand") as Node3D
            _expect(
                left_hand != null
                and left_hand.get_node_or_null("Palm") != null
                and left_hand.get_node_or_null("Finger0") != null
                and left_hand.get_node_or_null("Finger3") != null
                and left_hand.get_node_or_null("Thumb") != null,
                "As mãos devem ter palma, quatro dedos e polegar, sem formato esférico simples."
            )
            _expect(
                viewmodel.get_node_or_null("LeftLeg") != null
                and viewmodel.get_node_or_null("RightLeg") != null,
                "O modelo de primeira pessoa deve possuir pernas para os movimentos aéreos."
            )
            viewmodel.call("_update_leg_pose", "jump", 1.0 / 60.0)
            var left_leg: Node3D = viewmodel.get_node_or_null("LeftLeg") as Node3D
            var right_leg: Node3D = viewmodel.get_node_or_null("RightLeg") as Node3D
            _expect(
                left_leg != null and right_leg != null and left_leg.visible and right_leg.visible,
                "As pernas devem aparecer durante o salto."
            )
            viewmodel.call("_update_leg_pose", "idle", 1.0 / 60.0)
            _expect(
                left_leg != null and right_leg != null and not left_leg.visible and not right_leg.visible,
                "As pernas devem sair da tela quando o personagem volta ao chão."
            )

    _expect(InputMap.has_action("jump"), "A ação de pulo deve estar registrada.")
    _expect(InputMap.has_action("slide"), "A ação de slide deve estar registrada.")
    _expect(InputMap.has_action("interact"), "A tecla E deve estar registrada como ação de interação.")

    var scene_interactor: FirstPersonInteractor
    if camera != null:
        scene_interactor = camera.get_node_or_null("FirstPersonInteractor") as FirstPersonInteractor
    var demo_switch: WorldInteractable = main.get_node_or_null("TestSandbox/DemoSwitch") as WorldInteractable
    if scene_interactor != null and demo_switch != null:
        scene_interactor.call("_set_target", demo_switch)
        player.call("_on_mobile_action_button_changed", &"interact", true)
        _expect(demo_switch.is_active, "O botão USAR do touchscreen deve acionar o objeto selecionado.")
        player.call("_on_mobile_action_button_changed", &"interact", false)
        _expect(demo_switch.is_active, "Soltar USAR não deve executar a interação uma segunda vez.")

    # A direção de parkour acompanha o movimento do jogador, não a frente fixa
    # do personagem. Isso permite abordar objetos pelos quatro lados.
    Input.action_press(&"move_forward")
    var forward_direction: Vector3 = player.call("_get_movement_direction")
    Input.action_release(&"move_forward")
    _expect(forward_direction.z < -0.9, "A aproximação frontal deve produzir direção correta.")

    Input.action_press(&"move_back")
    var back_direction: Vector3 = player.call("_get_movement_direction")
    Input.action_release(&"move_back")
    _expect(back_direction.z > 0.9, "A aproximação por trás deve produzir direção correta.")

    Input.action_press(&"move_left")
    var left_direction: Vector3 = player.call("_get_movement_direction")
    Input.action_release(&"move_left")
    _expect(left_direction.x < -0.9, "A aproximação pela esquerda deve produzir direção correta.")

    Input.action_press(&"move_right")
    var right_direction: Vector3 = player.call("_get_movement_direction")
    Input.action_release(&"move_right")
    _expect(right_direction.x > 0.9, "A aproximação pela direita deve produzir direção correta.")

    var detector: TraversalDetector = player.get_node_or_null("TraversalDetector") as TraversalDetector
    _expect(detector != null, "O detector de travessia deve existir.")
    if detector != null:
        var climbable_parent: Node3D = Node3D.new()
        climbable_parent.add_to_group("parkour_climbable")
        var collision_child: Node3D = Node3D.new()
        collision_child.name = "CollisionOwner"
        climbable_parent.add_child(collision_child)
        root.add_child(climbable_parent)
        _expect(
            String(detector.call("_get_parkour_profile", collision_child)) == "climbable",
            "O perfil escalável deve ser herdado pelo nó de colisão filho."
        )

        var slide_object: Node3D = Node3D.new()
        slide_object.add_to_group("parkour_slide")
        root.add_child(slide_object)
        _expect(
            String(detector.call("_get_parkour_profile", slide_object)) == "slide",
            "O perfil de passagem baixa deve ser reconhecido pelo grupo."
        )

        var custom_object: Node3D = Node3D.new()
        custom_object.set_meta("parkour_type", "vaultable")
        root.add_child(custom_object)
        _expect(
            String(detector.call("_get_parkour_profile", custom_object)) == "vaultable",
            "O perfil de parkour também deve aceitar metadados."
        )

    main.queue_free()
    await process_frame
    if _failures == 0:
        print("FIRST PERSON INTERACTION TESTS: PASS")
        quit(0)
    else:
        push_error("FIRST PERSON INTERACTION TESTS: %d falha(s)." % _failures)
        quit(1)


func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)
