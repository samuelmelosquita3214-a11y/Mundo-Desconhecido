extends SceneTree

var _failures: int = 0

func _initialize() -> void:
    call_deferred("_run_tests")

func _run_tests() -> void:
    var player_script: Script = load("res://scripts/player/exploration_player.gd") as Script
    var rig_script: Script = load("res://scripts/player/articulated_character.gd") as Script
    var mobile_script: Script = load("res://scripts/ui/mobile_controls.gd") as Script
    _expect(player_script != null, "O controlador do personagem deve carregar.")
    _expect(rig_script != null, "O rig articulado deve carregar.")
    _expect(mobile_script != null, "Os controles móveis devem carregar.")

    for action: StringName in [
        &"move_left",
        &"move_right",
        &"move_forward",
        &"move_back",
        &"jump",
        &"sprint",
        &"roll"
    ]:
        _expect(InputMap.has_action(action), "A ação de entrada deve existir: " + String(action))

    var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
    _expect(main_packed != null, "A cena principal deve carregar.")
    if main_packed == null:
        quit(1)
        return

    var main_scene: Node = main_packed.instantiate()
    root.add_child(main_scene)
    await process_frame

    var player: CharacterBody3D = main_scene.get_node_or_null("Player") as CharacterBody3D
    _expect(player != null, "A cena principal deve conter o personagem.")
    if player != null:
        _expect(player.get_node_or_null("CollisionShape3D") != null, "O personagem deve manter a colisão física.")
        _expect(player.get_node_or_null("ArticulatedCharacter") != null, "O personagem deve conter o rig articulado.")
        _expect(player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") != null, "A câmera de terceira pessoa deve estar conectada.")
        player.call("_set_movement_state", 2)
        _expect(int(player.get("movement_state")) == 2, "O controlador deve aceitar a transição para corrida.")

    _expect(main_scene.get_node_or_null("MobileControls") != null, "A cena deve conter o sistema de controles móveis.")
    var starting_region: Node3D = main_scene.get_node_or_null("Region_0_0") as Node3D
    _expect(starting_region != null, "A região inicial deve carregar.")
    if starting_region != null:
        for obstacle_index: int in range(1, 5):
            _expect(
                starting_region.get_node_or_null("ParkourObstacle_%d" % obstacle_index) != null,
                "O percurso inicial deve conter o obstáculo %d." % obstacle_index
            )
    main_scene.queue_free()
    await process_frame

    if _failures == 0:
        print("PLAYER CONTROLLER TESTS: PASS")
        quit(0)
    else:
        push_error("PLAYER CONTROLLER TESTS: %d falha(s)." % _failures)
        quit(1)

func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)
