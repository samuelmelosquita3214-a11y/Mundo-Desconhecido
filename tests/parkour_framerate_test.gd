extends SceneTree

var _failures: int = 0


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var original_physics_ticks: int = Engine.physics_ticks_per_second
    var original_max_fps: int = Engine.max_fps

    var distance_30: float = await _simulate_forward_distance(30)
    var distance_60: float = await _simulate_forward_distance(60)
    var distance_120: float = await _simulate_forward_distance(120)

    Engine.physics_ticks_per_second = original_physics_ticks
    Engine.max_fps = original_max_fps
    Input.action_release("move_forward")

    _expect(distance_30 > 0.0, "A simulação física a 30 Hz deve mover o jogador.")
    _expect(distance_60 > 0.0, "A simulação física a 60 Hz deve mover o jogador.")
    _expect(distance_120 > 0.0, "A simulação física a 120 Hz deve mover o jogador.")
    _expect(
        absf(distance_30 - distance_60) < 0.08,
        "A distância em um segundo a 30 e 60 Hz físicos deve permanecer equivalente."
    )
    _expect(
        absf(distance_60 - distance_120) < 0.08,
        "A distância em um segundo a 60 e 120 Hz físicos deve permanecer equivalente."
    )

    if _failures == 0:
        print(
            "PARKOUR PHYSICS TICK TESTS: PASS | 30 Hz=", distance_30,
            " | 60 Hz=", distance_60,
            " | 120 Hz=", distance_120
        )
        quit(0)
    else:
        push_error("PARKOUR PHYSICS TICK TESTS: %d falha(s)." % _failures)
        quit(1)


func _simulate_forward_distance(tick_rate: int) -> float:
    Engine.physics_ticks_per_second = tick_rate
    Engine.max_fps = maxi(Engine.max_fps, tick_rate)
    Input.action_release("move_forward")

    var world: Node3D = Node3D.new()
    root.add_child(world)

    var floor_body: StaticBody3D = StaticBody3D.new()
    floor_body.position = Vector3(0.0, -0.5, 0.0)
    var floor_collision: CollisionShape3D = CollisionShape3D.new()
    var floor_shape: BoxShape3D = BoxShape3D.new()
    floor_shape.size = Vector3(30.0, 1.0, 30.0)
    floor_collision.shape = floor_shape
    floor_body.add_child(floor_collision)
    world.add_child(floor_body)

    var player_script: Script = load("res://scripts/player/exploration_player.gd") as Script
    var player: CharacterBody3D = CharacterBody3D.new()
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
    world.add_child(player)
    await process_frame

    for _frame: int in range(4):
        await physics_frame

    var start_position: Vector3 = player.global_position
    Input.action_press("move_forward")
    for _frame: int in range(tick_rate):
        await physics_frame
    Input.action_release("move_forward")

    var final_position: Vector3 = player.global_position
    var distance: float = Vector2(
        final_position.x - start_position.x,
        final_position.z - start_position.z
    ).length()
    world.queue_free()
    await process_frame
    return distance


func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)
