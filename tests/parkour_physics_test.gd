extends SceneTree

var _failures: int = 0
var _observed_states: Array[StringName] = []


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var world: Node3D = Node3D.new()
    world.name = "ParkourPhysicsTestWorld"
    root.add_child(world)

    var floor_body: StaticBody3D = StaticBody3D.new()
    floor_body.position = Vector3(0.0, -0.5, 0.0)
    var floor_collision: CollisionShape3D = CollisionShape3D.new()
    var floor_shape: BoxShape3D = BoxShape3D.new()
    floor_shape.size = Vector3(40.0, 1.0, 40.0)
    floor_collision.shape = floor_shape
    floor_body.add_child(floor_collision)
    world.add_child(floor_body)

    var player_script: Script = load("res://scripts/player/exploration_player.gd") as Script
    var detector_script: Script = load("res://scripts/player/traversal_detector.gd") as Script
    _expect(player_script != null, "O script do jogador precisa carregar.")
    _expect(detector_script != null, "O detector de parkour precisa carregar.")
    if player_script == null or detector_script == null:
        quit(1)
        return

    var player: CharacterBody3D = CharacterBody3D.new()
    player.name = "Player"
    player.position = Vector3(0.0, 0.9, 0.0)
    player.set_script(player_script)

    var capsule: CapsuleShape3D = CapsuleShape3D.new()
    capsule.radius = 0.42
    capsule.height = 1.8
    var player_collision: CollisionShape3D = CollisionShape3D.new()
    player_collision.name = "CollisionShape3D"
    player_collision.shape = capsule
    player.add_child(player_collision)

    var visual: Node3D = Node3D.new()
    visual.name = "Visual"
    player.add_child(visual)

    var camera_pivot: Node3D = Node3D.new()
    camera_pivot.name = "CameraPivot"
    player.add_child(camera_pivot)

    var detector: Node3D = Node3D.new()
    detector.name = "TraversalDetector"
    detector.set_script(detector_script)
    player.add_child(detector)

    world.add_child(player)
    await process_frame
    player.connect("movement_state_changed", Callable(self, "_on_state_changed"))

    for _frame: int in range(4):
        await physics_frame
    _expect(player.is_on_floor(), "O jogador deve reconhecer o chão após a estabilização inicial.")

    _expect(InputMap.has_action("jump"), "A ação de salto deve estar registrada para o salto manual e o buffer.")
    _expect(InputMap.has_action("sprint"), "A ação de sprint deve estar registrada.")
    _expect(InputMap.has_action("walk"), "A ação de caminhada precisa estar registrada.")
    _expect(not InputMap.has_action("parkour"), "O parkour contextual não deve depender de um botão manual.")

    Input.action_press("move_forward")
    Input.action_press("walk")
    for _walk_frame: int in range(18):
        await physics_frame
    _expect(_observed_states.has(&"walk"), "O jogador deve entrar em WALK quando a tecla de caminhada estiver pressionada.")
    var walk_velocity: Vector2 = Vector2(player.velocity.x, player.velocity.z)
    _expect(
        walk_velocity.length() >= 2.5 and walk_velocity.length() <= 3.5,
        "A velocidade efetiva de WALK deve ficar próxima de 3,0 m/s."
    )
    Input.action_release("walk")
    Input.action_press("move_forward", 0.5)
    for _analog_frame: int in range(12):
        await physics_frame
    _expect(
        _observed_states.has(&"walk"),
        "A inclinação leve do analógico deve selecionar WALK sem exigir botão adicional."
    )
    var analog_velocity: Vector2 = Vector2(player.velocity.x, player.velocity.z)
    _expect(
        analog_velocity.length() >= 3.5 and analog_velocity.length() <= 5.5,
        "A inclinação intermediária do analógico deve produzir velocidade entre WALK e RUN."
    )
    Input.action_release("walk")
    Input.action_press("move_forward", 1.0)
    for _run_frame: int in range(18):
        await physics_frame
    _expect(_observed_states.has(&"run"), "O jogador deve entrar em RUN quando a direção estiver em intensidade normal.")
    var run_velocity: Vector2 = Vector2(player.velocity.x, player.velocity.z)
    _expect(
        run_velocity.length() >= 5.5,
        "A velocidade efetiva de RUN deve superar claramente a caminhada."
    )

    Input.action_press("sprint")
    for _sprint_frame: int in range(20):
        await physics_frame
    _expect(_observed_states.has(&"sprint"), "O botão de corrida deve entrar no estado SPRINT.")
    var sprint_velocity: Vector2 = Vector2(player.velocity.x, player.velocity.z)
    _expect(
        sprint_velocity.length() >= 8.5,
        "A velocidade efetiva de SPRINT deve superar a corrida normal."
    )
    Input.action_release("sprint")
    Input.action_press("jump")
    await physics_frame
    Input.action_release("jump")
    _expect(
        player.velocity.y > 0.0,
        "O salto deve responder ao buffer de entrada e iniciar com impulso vertical positivo."
    )
    for _jump_frame: int in range(50):
        await physics_frame
    Input.action_press("slide")
    await physics_frame
    Input.action_release("slide")
    _expect(_observed_states.has(&"slide"), "O comando de deslizar deve entrar no estado Slide.")
    var active_shape: Shape3D = player_collision.shape
    _expect(
        active_shape is CapsuleShape3D and (active_shape as CapsuleShape3D).height < capsule.height,
        "O Slide deve reduzir a cápsula de colisão."
    )

    for _frame: int in range(70):
        await physics_frame
    _expect(
        is_equal_approx((player_collision.shape as CapsuleShape3D).height, capsule.height),
        "A cápsula deve retornar à altura normal quando houver espaço livre."
    )

    player.set("_wall_run_normal", Vector3.RIGHT)
    player.set("_wall_run_direction", Vector3.FORWARD)
    player.set("_wall_run_remaining", 1.0)
    player.call("_set_state", ExplorationPlayer.MovementState.WALL_RUN)
    Input.action_press("jump")
    await physics_frame
    Input.action_release("jump")
    _expect(
        player.velocity.x > 0.0 and player.velocity.y > 0.0,
        "O salto na parede deve impulsionar o jogador para longe da parede e para cima."
    )
    _expect(
        player.get_debug_state_name() == "jump",
        "O salto na parede deve retornar ao estado de salto."
    )
    for _wall_jump_frame: int in range(50):
        await physics_frame

    Input.action_release("move_forward")
    player.velocity = Vector3.ZERO
    var wall: StaticBody3D = StaticBody3D.new()
    wall.position = player.global_position + Vector3(0.0, 1.0, -1.3)
    var wall_collision: CollisionShape3D = CollisionShape3D.new()
    var wall_shape: BoxShape3D = BoxShape3D.new()
    wall_shape.size = Vector3(5.0, 2.0, 0.5)
    wall_collision.shape = wall_shape
    wall.add_child(wall_collision)
    world.add_child(wall)
    await physics_frame

    Input.action_press("move_forward")
    for _frame: int in range(40):
        await physics_frame
    Input.action_release("move_forward")
    _expect(
        player.global_position.z > wall.global_position.z,
        "O jogador não pode atravessar uma parede sólida."
    )
    wall.queue_free()
    await physics_frame

    Input.action_release("sprint")
    Input.action_release("slide")

    # Testa a mesma detecção aproximando-se pelas quatro faces e diagonais.
    # A rotação mantém a face abordada perpendicular à direção.
    var typed_detector: TraversalDetector = detector as TraversalDetector
    var approach_directions: Array[Vector3] = [
        Vector3.FORWARD,
        Vector3.BACK,
        Vector3.LEFT,
        Vector3.RIGHT,
        Vector3(1.0, 0.0, 1.0).normalized(),
        Vector3(-1.0, 0.0, 1.0).normalized(),
        Vector3(1.0, 0.0, -1.0).normalized(),
        Vector3(-1.0, 0.0, -1.0).normalized()
    ]
    for approach_direction: Vector3 in approach_directions:
        player.global_position = Vector3(0.0, 0.9, 0.0)
        player.velocity = Vector3.ZERO
        var test_obstacle: StaticBody3D = StaticBody3D.new()
        test_obstacle.position = approach_direction * 1.5 + Vector3.UP * 0.45
        test_obstacle.rotation.y = atan2(-approach_direction.x, -approach_direction.z)
        var test_collision: CollisionShape3D = CollisionShape3D.new()
        var test_shape: BoxShape3D = BoxShape3D.new()
        test_shape.size = Vector3(2.8, 0.9, 0.55)
        test_collision.shape = test_shape
        test_obstacle.add_child(test_collision)
        world.add_child(test_obstacle)
        await physics_frame
        var side_candidate: Dictionary = typed_detector.get_traversal_candidate(approach_direction)
        var side_type: int = int(side_candidate.get("type", TraversalDetector.ObstacleType.NONE))
        _expect(
            side_type == TraversalDetector.ObstacleType.VAULT
                or side_type == TraversalDetector.ObstacleType.MANTLE,
            "A detecção e subida devem funcionar pela direção %s." % str(approach_direction)
        )
        test_obstacle.queue_free()
        await physics_frame

    if _failures == 0:
        print("PARKOUR PHYSICS TESTS: PASS")
        quit(0)
    else:
        push_error("PARKOUR PHYSICS TESTS: %d falha(s)." % _failures)
        quit(1)


func _on_state_changed(_previous_state: StringName, current_state: StringName) -> void:
    _observed_states.append(current_state)


func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)
