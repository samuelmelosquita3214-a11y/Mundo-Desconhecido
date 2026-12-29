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
    var floor_root: Node3D = main.get_node_or_null("TestSandbox/TestFloor") as Node3D
    _expect(floor_root != null, "A arena deve criar o piso principal.")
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
                    floor_mesh.size.distance_to(Vector3(24.0, 1.0, 34.0)) < 0.001,
                    "A arena deve permanecer compacta em 24 x 34 metros."
                )

    _expect(main.get_node_or_null("TestSandbox/VaultObstacle") != null, "A arena deve conter o obstáculo de Vault.")
    _expect(main.get_node_or_null("TestSandbox/MantlePlatform") != null, "A arena deve conter a plataforma de Mantle.")
    _expect(main.get_node_or_null("TestSandbox/WallRunWall") != null, "A arena deve conter a parede de Wall Run.")
    _expect(main.get_node_or_null("TestSandbox/ParkourRail") != null, "A arena deve conter o trilho de Rail Run.")
    _expect(main.get_node_or_null("TestSandbox/SlideGateTop") != null, "A arena deve conter a passagem de Slide.")
    _expect(main.get_node_or_null("TestSandbox/JumpStepTwo") != null, "A arena deve conter plataformas de salto.")

    var player: ExplorationPlayer = main.get_node_or_null("Player") as ExplorationPlayer
    _expect(player != null, "A cena deve instanciar o controlador do jogador.")
    if player != null:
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

    var mobile_overlay: Control = main.get_node_or_null("MobileControls/Overlay") as Control
    _expect(mobile_overlay != null, "A cena deve incluir a camada de controles touchscreen.")

    var visual_rig: Node3D = main.get_node_or_null("Player/Visual") as Node3D
    _expect(visual_rig != null and visual_rig.has_node("Hips/Torso"), "O personagem deve carregar o rig articulado.")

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
