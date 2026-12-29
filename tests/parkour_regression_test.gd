extends SceneTree

var _failures: int = 0


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var world: Node3D = Node3D.new()
    root.add_child(world)

    var floor_body: StaticBody3D = _create_box_body(
        world,
        Vector3(0.0, -0.5, 0.0),
        Vector3(30.0, 1.0, 30.0),
        "TestFloor"
    )

    var player_script: Script = load("res://scripts/player/exploration_player.gd") as Script
    var detector_script: Script = load("res://scripts/player/traversal_detector.gd") as Script
    _expect(player_script != null, "O controlador deve carregar.")
    _expect(detector_script != null, "O detector deve carregar.")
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
    var collision: CollisionShape3D = CollisionShape3D.new()
    collision.name = "CollisionShape3D"
    collision.shape = capsule
    player.add_child(collision)

    var camera_pivot: Node3D = Node3D.new()
    camera_pivot.name = "CameraPivot"
    player.add_child(camera_pivot)

    var detector: Node3D = Node3D.new()
    detector.name = "TraversalDetector"
    detector.set_script(detector_script)
    player.add_child(detector)

    world.add_child(player)
    await process_frame
    for _frame: int in range(4):
        await physics_frame

    _expect(player.is_on_floor(), "O jogador deve estabilizar sobre o piso.")
    _expect(
        absf(float(detector.call("get_player_foot_height"))) < 0.08,
        "A altura dos pés deve ser calculada a partir da cápsula, não da origem do CharacterBody3D."
    )

    var vault_obstacle: StaticBody3D = _create_box_body(
        world,
        Vector3(0.0, 0.5, -0.9),
        Vector3(2.0, 1.0, 0.5),
        "VaultObstacle"
    )
    await physics_frame
    var vault_candidate: Dictionary = detector.call(
        "get_traversal_candidate",
        Vector3(0.0, 0.0, -1.0)
    )
    _expect(
        int(vault_candidate.get("type", 0)) == 2,
        "Um obstáculo de 1 metro deve ser classificado como Vault."
    )
    _expect(
        float(vault_candidate.get("height", 0.0)) > 0.9,
        "A altura do obstáculo deve ser medida a partir dos pés."
    )
    vault_obstacle.queue_free()
    await physics_frame

    var slide_obstacle: StaticBody3D = _create_box_body(
        world,
        Vector3(0.0, 1.45, -0.9),
        Vector3(2.0, 0.7, 0.5),
        "SlideObstacle"
    )
    await physics_frame
    var slide_candidate: Dictionary = detector.call(
        "get_traversal_candidate",
        Vector3(0.0, 0.0, -1.0)
    )
    _expect(
        int(slide_candidate.get("type", 0)) == 1,
        "Uma barreira elevada com espaço inferior deve ser classificada como Slide."
    )
    slide_obstacle.queue_free()
    await physics_frame

    var side_wall: StaticBody3D = _create_box_body(
        world,
        Vector3(0.9, 0.9, 0.0),
        Vector3(0.5, 2.0, 4.0),
        "WallRunWall"
    )
    await physics_frame
    var wall_hit: Dictionary = detector.call("get_wall_on_side", 1.0)
    _expect(not wall_hit.is_empty(), "O detector deve localizar uma parede à direita da câmera.")
    if not wall_hit.is_empty():
        var wall_normal: Vector3 = Vector3(wall_hit.get("normal", Vector3.ZERO))
        _expect(wall_normal.x < -0.8, "A normal da parede deve apontar para fora da superfície.")
    side_wall.queue_free()
    await physics_frame

    var low_ceiling: StaticBody3D = _create_box_body(
        world,
        Vector3(0.0, 1.35, 0.0),
        Vector3(4.0, 0.3, 4.0),
        "LowCeiling"
    )
    player.call("_begin_slide", Vector3(0.0, 0.0, -1.0))
    var restored_under_ceiling: bool = bool(player.call("_restore_standing_collision"))
    _expect(
        not restored_under_ceiling,
        "A cápsula normal não deve ser restaurada enquanto houver teto baixo."
    )
    _expect(
        (collision.shape as CapsuleShape3D).height < capsule.height,
        "O jogador deve permanecer com a cápsula reduzida sob o teto."
    )

    player.global_position = Vector3(0.0, 0.9, 5.0)
    await physics_frame
    _expect(
        is_equal_approx((collision.shape as CapsuleShape3D).height, capsule.height),
        "A restauração da cápsula deve ser tentada novamente quando o teto deixar de bloquear."
    )

    low_ceiling.queue_free()
    floor_body.queue_free()
    world.queue_free()
    await process_frame

    if _failures == 0:
        print("PARKOUR REGRESSION TESTS: PASS")
        quit(0)
    else:
        push_error("PARKOUR REGRESSION TESTS: %d falha(s)." % _failures)
        quit(1)


func _create_box_body(
    parent: Node3D,
    body_position: Vector3,
    box_size: Vector3,
    node_name: String
) -> StaticBody3D:
    var body: StaticBody3D = StaticBody3D.new()
    body.name = node_name
    body.position = body_position
    var collision: CollisionShape3D = CollisionShape3D.new()
    var shape: BoxShape3D = BoxShape3D.new()
    shape.size = box_size
    collision.shape = shape
    body.add_child(collision)
    parent.add_child(body)
    return body


func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)
