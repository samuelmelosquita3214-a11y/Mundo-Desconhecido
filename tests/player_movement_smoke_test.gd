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
    _expect(
        StringName(player.get("_movement_state")) == &"move",
        "O personagem deve entrar no estado de caminhada durante o movimento."
    )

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

    player.position = Vector3(100.0, 10.0, 0.0)
    player.velocity = Vector3.ZERO
    camera_pivot.rotation = Vector3.ZERO
    for _frame in range(2):
        await physics_frame
    Input.action_press("move_forward")
    for _frame in range(10):
        await physics_frame
    Input.action_release("move_forward")
    var air_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
    _expect(
        air_speed > 1.0 and air_speed < 2.5,
        "O controle no ar deve acelerar de forma limitada, abaixo da aceleração no chão."
    )

    player.position = Vector3(0.0, 1.0, 0.0)
    player.velocity = Vector3.ZERO
    camera_pivot.rotation = Vector3.ZERO
    for _frame in range(20):
        await physics_frame
    var root_rotation_before_look: float = player.global_rotation.y
    player.call("_apply_camera_look", Vector2(0.0, -10000.0))
    _expect(
        is_equal_approx(camera_pivot.rotation.x, 0.45),
        "A inclinação da câmera deve respeitar o limite vertical superior."
    )
    player.call("_apply_camera_look", Vector2(0.0, 10000.0))
    _expect(
        is_equal_approx(camera_pivot.rotation.x, -0.85),
        "A inclinação da câmera deve respeitar o limite vertical inferior."
    )
    _expect(
        is_equal_approx(player.global_rotation.y, root_rotation_before_look),
        "Olhar ao redor não deve girar a raiz física do personagem."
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

    var viewport_width: float = player.get_viewport().get_visible_rect().size.x
    var left_drag := InputEventScreenDrag.new()
    left_drag.position = Vector2(viewport_width * 0.2, 100.0)
    left_drag.screen_relative = Vector2(40.0, 0.0)
    player.call("_unhandled_input", left_drag)
    _expect(
        is_zero_approx(camera_pivot.rotation.y),
        "Arrastar no lado esquerdo não deve girar a câmera."
    )

    var right_drag := InputEventScreenDrag.new()
    right_drag.position = Vector2(viewport_width * 0.8, 100.0)
    right_drag.screen_relative = Vector2(40.0, 0.0)
    player.call("_unhandled_input", right_drag)
    _expect(
        camera_pivot.rotation.y < 0.0,
        "Arrastar no lado direito deve girar a câmera no celular."
    )
    camera_pivot.rotation = Vector3.ZERO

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
    _expect(
        StringName(player.get("_movement_state")) == &"jump_rise",
        "A animação deve mudar para o estado de subida durante o salto."
    )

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

    var edge_platform := StaticBody3D.new()
    edge_platform.name = "CoyoteTestPlatform"
    edge_platform.position = Vector3(22.0, -0.25, 0.0)
    var edge_collision := CollisionShape3D.new()
    var edge_shape := BoxShape3D.new()
    edge_shape.size = Vector3(4.0, 0.5, 4.0)
    edge_collision.shape = edge_shape
    edge_platform.add_child(edge_collision)
    root.add_child(edge_platform)

    player.position = Vector3(22.0, 1.0, 0.0)
    player.velocity = Vector3.ZERO
    camera_pivot.rotation = Vector3.ZERO
    for _frame in range(20):
        await physics_frame
    _expect(player.is_on_floor(), "O personagem deve estar apoiado antes de caminhar para fora da borda.")
    Input.action_press("move_forward")
    var left_platform: bool = false
    for _frame in range(90):
        await physics_frame
        if not player.is_on_floor():
            left_platform = true
            break
    Input.action_release("move_forward")
    _expect(left_platform, "O personagem deve conseguir sair da plataforma caminhando.")
    var coyote_remaining: float = float(player.get("_coyote_remaining"))
    _expect(
        coyote_remaining > 0.0,
        "A janela de tolerância de salto deve permanecer ativa logo após sair da borda."
    )
    player.set("_jump_buffer_remaining", 0.12)
    player.call("_update_jump_timers", 1.0 / 60.0)
    _expect(
        player.velocity.y > 0.0,
        "O personagem deve conseguir saltar por um breve instante após sair da borda."
    )

    player.velocity.y = 0.0
    player.set("_coyote_remaining", 0.01)
    player.set("_jump_buffer_remaining", 0.12)
    player.call("_update_jump_timers", 0.02)
    _expect(
        is_zero_approx(player.velocity.y)
        and is_zero_approx(float(player.get("_coyote_remaining"))),
        "O salto não deve ser permitido depois que a janela de tolerância expirar."
    )

    var slope_body := StaticBody3D.new()
    slope_body.name = "MovementTestSlope"
    slope_body.position = Vector3(50.0, 0.0, 0.0)
    slope_body.rotation.x = 0.20
    var slope_collision := CollisionShape3D.new()
    var slope_shape := BoxShape3D.new()
    slope_shape.size = Vector3(8.0, 0.5, 8.0)
    slope_collision.shape = slope_shape
    slope_body.add_child(slope_collision)
    root.add_child(slope_body)

    player.position = Vector3(50.0, 2.0, 1.5)
    player.velocity = Vector3.ZERO
    player.set("_jump_buffer_remaining", 0.0)
    player.set("_coyote_remaining", 0.0)
    camera_pivot.rotation = Vector3.ZERO
    for _frame in range(60):
        await physics_frame
    _expect(player.is_on_floor(), "O personagem deve reconhecer uma rampa suave como chão.")
    Input.action_press("move_forward")
    for _frame in range(45):
        await physics_frame
    Input.action_release("move_forward")
    _expect(
        player.is_on_floor(),
        "O personagem deve permanecer apoiado ao subir uma rampa suave."
    )
    _expect(
        player.position.z < 0.5,
        "O personagem deve conseguir avançar pela rampa sem ficar preso."
    )

    player.position = Vector3(0.0, 6.0, 0.0)
    player.velocity = Vector3.ZERO
    camera_pivot.rotation = Vector3.ZERO
    var observed_landing: bool = false
    for _frame in range(120):
        await physics_frame
        if StringName(player.get("_movement_state")) == &"land":
            observed_landing = true
            break
    _expect(
        observed_landing,
        "A aterrissagem deve disparar uma transição visual própria."
    )
    _expect(
        player.is_on_floor(),
        "O personagem deve recuperar o contato com o chão após a queda."
    )

    var step_body := StaticBody3D.new()
    step_body.name = "StepAssistTestObstacle"
    step_body.position = Vector3(0.0, 0.2, -3.0)
    var step_collision := CollisionShape3D.new()
    var step_shape := BoxShape3D.new()
    step_shape.size = Vector3(4.0, 0.4, 1.2)
    step_collision.shape = step_shape
    step_body.add_child(step_collision)
    root.add_child(step_body)

    player.position = Vector3(0.0, 1.0, 0.0)
    player.velocity = Vector3.ZERO
    camera_pivot.rotation = Vector3.ZERO
    for _frame in range(20):
        await physics_frame
    var previous_step_count: int = int(player.get("_step_assist_count"))
    Input.action_press("move_forward")
    for _frame in range(90):
        await physics_frame
    Input.action_release("move_forward")
    _expect(
        int(player.get("_step_assist_count")) > previous_step_count,
        "O sistema deve reconhecer e iniciar a subida de um obstáculo baixo."
    )
    _expect(
        player.position.z < -3.8,
        "O personagem deve conseguir atravessar o obstáculo baixo."
    )

    var ledge_platform := StaticBody3D.new()
    ledge_platform.name = "LedgeTraversalTestPlatform"
    ledge_platform.position = Vector3(100.0, 1.5, -2.75)
    var ledge_collision := CollisionShape3D.new()
    var ledge_shape := BoxShape3D.new()
    ledge_shape.size = Vector3(4.0, 3.0, 2.0)
    ledge_collision.shape = ledge_shape
    ledge_platform.add_child(ledge_collision)
    root.add_child(ledge_platform)

    player.position = Vector3(100.0, 2.0, -0.8)
    player.velocity = Vector3(0.0, -1.0, 0.0)
    camera_pivot.rotation = Vector3.ZERO
    for _frame in range(3):
        await physics_frame
    var grabbed_ledge: bool = bool(
        player.call("_try_grab_ledge", Vector3.FORWARD)
    )
    print("LEDGE GRABBED: ", grabbed_ledge, " HANG POS: ", player.global_position)
    _expect(grabbed_ledge, "O personagem deve detectar e agarrar uma borda alcançável.")
    _expect(
        bool(player.get("_is_hanging")),
        "Agarrar uma borda deve ativar o estado de suspensão."
    )

    var ledge_ceiling := StaticBody3D.new()
    ledge_ceiling.name = "LedgeTraversalTestCeiling"
    ledge_ceiling.position = Vector3(100.0, 4.9, -2.75)
    var ceiling_collision := CollisionShape3D.new()
    var ceiling_shape := BoxShape3D.new()
    ceiling_shape.size = Vector3(4.0, 0.5, 4.0)
    ceiling_collision.shape = ceiling_shape
    ledge_ceiling.add_child(ceiling_collision)
    root.add_child(ledge_ceiling)
    await physics_frame
    Input.action_press("jump")
    await physics_frame
    Input.action_release("jump")
    _expect(
        bool(player.get("_is_hanging")) and not bool(player.get("_pull_up_active")),
        "A subida deve ser bloqueada quando houver teto impedindo a passagem."
    )

    ledge_ceiling.queue_free()
    await physics_frame
    Input.action_press("jump")
    for _frame in range(90):
        await physics_frame
    Input.action_release("jump")
    _expect(
        not bool(player.get("_is_hanging")) and not bool(player.get("_pull_up_active")),
        "A subida deve concluir e sair do estado de suspensão quando houver espaço livre."
    )
    _expect(
        player.global_position.y > 3.7 and player.global_position.z < -1.8,
        "A subida deve posicionar o personagem sobre a plataforma."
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
