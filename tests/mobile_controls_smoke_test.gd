extends SceneTree

var _failures: int = 0

func _initialize() -> void:
    call_deferred("_run_tests")

func _run_tests() -> void:
    var action_names: Array[StringName] = [
        &"move_left",
        &"move_right",
        &"move_forward",
        &"move_back",
        &"jump",
        &"sprint"
    ]
    for action_name: StringName in action_names:
        if not InputMap.has_action(action_name):
            InputMap.add_action(action_name)

    var mobile_script: Script = load("res://scripts/player/mobile_controls.gd") as Script
    _expect(mobile_script != null, "O script dos controles móveis deve carregar.")
    if mobile_script == null:
        quit(1)
        return

    var controls := CanvasLayer.new()
    controls.set_script(mobile_script)
    controls.set("force_visible_for_testing", true)
    root.add_child(controls)
    await process_frame

    var controls_root: Control = controls.get_node_or_null("TouchControls") as Control
    _expect(controls_root != null, "A interface de toque deve ser criada.")
    if controls_root != null:
        _expect(
            controls_root.get_child_count() == 3,
            "A interface deve criar um joystick analógico, salto e corrida."
        )

    var joystick: Control = controls.get("_joystick") as Control
    _expect(joystick != null, "O joystick analógico deve estar conectado à interface.")
    if joystick != null:
        var local_right_position: Vector2 = Vector2(150.0, 80.0)
        var viewport_right_position: Vector2 = (
            joystick.get_global_transform_with_canvas() * local_right_position
        )
        var converted_position: Vector2 = joystick.call(
            "_viewport_to_local",
            viewport_right_position
        ) as Vector2
        _expect(
            converted_position.distance_to(local_right_position) < 0.1,
            "O joystick deve converter coordenadas da tela para suas coordenadas locais."
        )
        joystick.call("_set_stick_position", converted_position)
        _expect(
            Input.is_action_pressed("move_right"),
            "Mover o joystick para a direita deve ativar o comando de movimento correspondente."
        )
        joystick.call("_reset_stick")
        joystick.call("_set_stick_position", Vector2(80.0, 0.0))
        _expect(
            Input.is_action_pressed("move_forward"),
            "Mover o joystick para cima deve ativar o comando de avanço."
        )
        joystick.call("_reset_stick")

    controls.call("_press_action", &"jump")
    controls.call("_press_action", &"move_forward")
    _expect(
        Input.is_action_pressed("jump") and Input.is_action_pressed("move_forward"),
        "Dois comandos de toque devem poder ficar ativos ao mesmo tempo."
    )

    controls.call("_release_action", &"jump")
    _expect(
        not Input.is_action_pressed("jump")
        and Input.is_action_pressed("move_forward"),
        "Soltar um botão não deve cancelar outro comando ativo."
    )

    controls.call("_press_action", &"sprint")
    if joystick != null:
        joystick.call("_set_stick_position", Vector2(160.0, 80.0))
    controls.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
    _expect(
        not Input.is_action_pressed("move_forward")
        and not Input.is_action_pressed("sprint"),
        "Perder o foco do aplicativo deve liberar todos os comandos presos."
    )

    controls.queue_free()
    await process_frame
    for action_name: StringName in action_names:
        _expect(
            not Input.is_action_pressed(action_name),
            "A saída da interface deve liberar todos os comandos de toque."
        )

    if _failures == 0:
        print("MOBILE CONTROLS TESTS: PASS")
        quit(0)
    else:
        push_error("MOBILE CONTROLS TESTS: %d falha(s)." % _failures)
        quit(1)

func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)
