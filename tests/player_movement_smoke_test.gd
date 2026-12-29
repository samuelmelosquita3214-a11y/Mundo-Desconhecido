extends SceneTree

var _failures: int = 0

func _initialize() -> void:
    call_deferred("_run_tests")

func _run_tests() -> void:
    _prepare_input_actions()

    var floor_body := StaticBody3D.new()
    floor_body.name = "TestFloor"
    var floor_collision := CollisionShape3D.new()
    var floor_shape := BoxShape3D.new()
    floor_shape.size = Vector3(40.0, 1.0, 40.0)
    floor_collision.shape = floor_shape
    floor_body.add_child(floor_collision)
    floor_body.position = Vector3(0.0, -0.5, 0.0)
    root.add_child(floor_body)

    var player_script: Script = load("res://scripts/player/exploration_player.gd") as Script
    _expect(player_script != null, "O script do personagem deve carregar.")
    if player_script == null:
        quit(1)
        return

    var player := CharacterBody3D.new()
    player.name = "TestPlayer"
    player.position = Vector3(0.0, 1.0, 0.0)
    player.set_script(player_script)

    var player_collision := CollisionShape3D.new()
    var player_shape := CapsuleShape3D.new()
    player_shape.radius = 0.35
    player_shape.height = 1.8
    player_collision.shape = player_shape
    player.add_child(player_collision)

    var visual := Node3D.new()
    visual.name = "Visual"
    player.add_child(visual)

    var camera_pivot := Node3D.new()
    camera_pivot.name = "CameraPivot"
    player.add_child(camera_pivot)
    root.add_child(player)

    for _frame in range(20):
        await physics_frame
    _expect(player.is_on_floor(), "O personagem deve reconhecer o chão antes dos testes.")

    Input.action_press("move_forward")
    for _frame in range(30):
        await physics_frame
    Input.action_release("move_forward")
    var normal_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
    _expect(normal_speed > 4.0, "O personagem deve atingir velocidade de caminhada.")

    player.position = Vector3(0.0, 1.0, 0.0)
    player.velocity = Vector3.ZERO
    for _frame in range(20):
        await physics_frame
    Input.action_press("move_forward")
    Input.action_press("sprint")
    for _frame in range(30):
        await physics_frame
    Input.action_release("move_forward")
    Input.action_release("sprint")
    var sprint_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
    _expect(
        sprint_speed > normal_speed * 1.2,
        "A corrida deve produzir velocidade maior que a caminhada."
    )

    player.position = Vector3(0.0, 1.0, 0.0)
    player.velocity = Vector3.ZERO
    camera_pivot.rotation = Vector3.ZERO
    for _frame in range(20):
        await physics_frame
    Input.action_press("move_forward")
    Input.action_press("move_right")
    for _frame in range(30):
        await physics_frame
    Input.action_release("move_forward")
    Input.action_release("move_right")
    var diagonal_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
    _expect(
        absf(diagonal_speed - normal_speed) < 0.5,
        "A movimentação diagonal não deve ser mais rápida que a caminhada reta."
    )
    for _frame in range(30):
        await physics_frame
    var stopped_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
    _expect(
        stopped_speed < 0.2,
        "O personagem deve desacelerar até parar depois que o comando é solto."
    )

    player.position = Vector3(0.0, 1.0, 0.0)
    player.velocity = Vector3.ZERO
    camera_pivot.rotation.y = PI * 0.5
    for _frame in range(20):
        await physics_frame
    Input.action_press("move_forward")
    for _frame in range(20):
        await physics_frame
    Input.action_release("move_forward")
    _expect(
        player.velocity.x < -2.0 and absf(player.velocity.z) < 2.0,
        "A direção para frente deve acompanhar a rotação horizontal da câmera."
    )

    player.position = Vector3(0.0, 1.0, 0.0)
    player.velocity = Vector3.ZERO
    camera_pivot.rotation = Vector3.ZERO
    for _frame in range(20):
        await physics_frame
    Input.action_press("jump")
    await physics_frame
    await physics_frame
    Input.action_release("jump")
    _expect(player.velocity.y > 0.0, "O comando de salto deve gerar velocidade vertical positiva.")

    player.position = Vector3(0.0, 1.12, 0.0)
    player.velocity = Vector3(0.0, -3.0, 0.0)
    await physics_frame
    Input.action_press("jump")
    for _frame in range(6):
        await physics_frame
    Input.action_release("jump")
    _expect(
        player.velocity.y > 0.0,
        "O salto deve ser executado se o botão for pressionado pouco antes de aterrissar."
    )

    player.position = Vector3(0.0, 1.0, -18.8)
    player.velocity = Vector3.ZERO
    for _frame in range(20):
        await physics_frame
    _expect(player.is_on_floor(), "O personagem deve estar apoiado antes do teste de tolerância de borda.")
    player.position = Vector3(0.0, 1.0, -21.5)
    await physics_frame
    _expect(not player.is_on_floor(), "O personagem deve sair da borda antes do teste de tolerância.")
    var coyote_remaining: float = float(player.get("_coyote_remaining"))
    _expect(
        coyote_remaining > 0.0,
        "A janela de tolerância de salto deve permanecer ativa logo após sair da borda."
    )
    Input.action_press("jump")
    await physics_frame
    var coyote_velocity_after_jump: float = player.velocity.y
    var coyote_timer_after_jump: float = float(player.get("_coyote_remaining"))
    var jump_buffer_after_coyote: float = float(player.get("_jump_buffer_remaining"))
    print("COYOTE DIAGNOSTIC: velocity_y=", coyote_velocity_after_jump, " coyote_remaining=", coyote_timer_after_jump, " jump_buffer_remaining=", jump_buffer_after_coyote)
    Input.action_release("jump")
    _expect(
        coyote_velocity_after_jump > 0.0,
        "O personagem deve conseguir saltar por um breve instante após sair da borda."
    )

    Input.action_release("move_left")
    Input.action_release("move_right")
    Input.action_release("move_forward")
    Input.action_release("move_back")
    Input.action_release("sprint")
    Input.action_release("jump")
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    if _failures == 0:
        print("PLAYER MOVEMENT TESTS: PASS")
        quit(0)
    else:
        push_error("PLAYER MOVEMENT TESTS: %d falha(s)." % _failures)
        quit(1)

func _prepare_input_actions() -> void:
    var action_names: Array[StringName] = [
        "move_left",
        "move_right",
        "move_forward",
        "move_back",
        "sprint",
        "jump"
    ]
    for action_name: StringName in action_names:
        if not InputMap.has_action(action_name):
            InputMap.add_action(action_name)

func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)
