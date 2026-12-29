extends SceneTree

var _failures: int = 0
var _last_action: StringName = &""
var _last_pressed: bool = false
var _last_direction: Vector2 = Vector2.ZERO
var _action_states: Dictionary = {}
var _action_events: int = 0
var _movement_events: int = 0


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var controls_script: Script = load("res://scripts/player/mobile_parkour_controls.gd") as Script
    _expect(controls_script != null, "O script dos controles mobile precisa carregar.")
    if controls_script == null:
        quit(1)
        return

    var controls: Control = Control.new()
    controls.set_script(controls_script)
    root.add_child(controls)
    await process_frame
    controls.connect("action_button_changed", Callable(self, "_on_action_changed"))
    controls.connect("movement_vector_changed", Callable(self, "_on_movement_changed"))

    var viewport_size: Vector2 = root.get_viewport().get_visible_rect().size
    var button_centers: Dictionary = controls.get("_button_centers")
    _expect(button_centers.size() == 4, "A interface deve exibir PULAR, SLIDE, CORRER e USAR.")
    _expect(button_centers.has(&"jump"), "O botão PULAR deve existir.")
    _expect(button_centers.has(&"slide"), "O botão SLIDE deve existir.")
    _expect(button_centers.has(&"sprint"), "O botão CORRER deve existir.")
    _expect(button_centers.has(&"interact"), "O botão USAR deve existir para interagir com objetos.")
    var control_constants: Dictionary = controls_script.get_script_constant_map()
    _expect(float(control_constants.get("BUTTON_RADIUS", 0.0)) >= 38.0, "Os botões touchscreen devem ter área visual ampliada.")
    _expect(float(control_constants.get("JOYSTICK_RADIUS", 0.0)) >= 64.0, "O analógico touchscreen deve ter área visual ampliada.")
    var jump_center: Vector2 = button_centers.get(&"jump", Vector2.ZERO)
    var slide_center: Vector2 = button_centers.get(&"slide", Vector2.ZERO)
    var sprint_center: Vector2 = button_centers.get(&"sprint", Vector2.ZERO)
    var interact_center: Vector2 = button_centers.get(&"interact", Vector2.ZERO)
    _expect(
        sprint_center.distance_to(jump_center) > 80.3
        and sprint_center.distance_to(slide_center) > 80.3,
        "O botão CORRER deve ter área de toque separada dos demais."
    )
    _expect(
        interact_center.distance_to(sprint_center) > 80.3
        and interact_center.distance_to(slide_center) > 80.3,
        "O botão USAR deve ter área de toque separada dos demais."
    )
    _expect(not button_centers.has(&"reset_test"), "O botão RESET não deve ocupar a interface.")
    _expect(
        jump_center.distance_to(slide_center) > 80.3,
        "As áreas de toque de PULAR e SLIDE não podem se sobrepor."
    )

    controls.call("_handle_touch_press", 1, jump_center)
    _expect(_last_action == &"jump" and _last_pressed, "O toque em PULAR deve emitir pressionado.")
    controls.call("_handle_touch_release", 1)
    _expect(_last_action == &"jump" and not _last_pressed, "Soltar PULAR deve emitir liberado.")

    var slide_center: Vector2 = button_centers.get(&"slide", Vector2.ZERO)
    controls.call("_handle_touch_press", 2, slide_center)
    _expect(_last_action == &"slide" and _last_pressed, "O toque em SLIDE deve emitir pressionado.")
    controls.call("_handle_touch_release", 2)
    _expect(_last_action == &"slide" and not _last_pressed, "Soltar SLIDE deve emitir liberado.")

    controls.call("_handle_touch_press", 7, sprint_center)
    _expect(_last_action == &"sprint" and _last_pressed, "O toque em CORRER deve emitir pressionado.")
    controls.call("_handle_touch_release", 7)
    _expect(_last_action == &"sprint" and not _last_pressed, "Soltar CORRER deve emitir liberado.")

    controls.call("_handle_touch_press", 8, interact_center)
    _expect(_last_action == &"interact" and _last_pressed, "O toque em USAR deve emitir interação pressionada.")
    controls.call("_handle_touch_release", 8)
    _expect(_last_action == &"interact" and not _last_pressed, "Soltar USAR deve emitir liberado.")

    var joystick_origin: Vector2 = Vector2(viewport_size.x * 0.1, viewport_size.y * 0.8)
    controls.call("_handle_touch_press", 3, joystick_origin)
    controls.call("_update_joystick", joystick_origin + Vector2(29.0, 0.0))
    _expect(
        _last_direction.x > 0.45 and _last_direction.x < 0.55,
        "O analógico deve preservar a inclinação parcial para controlar a velocidade de caminhada."
    )
    controls.call("_update_joystick", joystick_origin + Vector2(64.0, 0.0))
    _expect(_last_direction.x > 0.95, "O analógico deve emitir direção horizontal positiva em inclinação máxima.")
    controls.call("_handle_touch_release", 3)
    _expect(_last_direction == Vector2.ZERO, "Soltar o analógico deve zerar a direção.")

    controls.call("_handle_touch_press", 4, jump_center)
    controls.call("_handle_touch_press", 5, jump_center)
    controls.call("_handle_touch_release", 4)
    _expect(
        _action_states.get(&"jump", false),
        "Um segundo dedo mantendo PULAR pressionado deve impedir a liberação prematura."
    )
    controls.call("_handle_touch_release", 5)
    _expect(
        not _action_states.get(&"jump", true),
        "Soltar o último dedo deve liberar PULAR."
    )

    controls.call("_handle_touch_press", 6, slide_center)
    controls.call("_release_all_controls")
    _expect(
        not _action_states.get(&"slide", true),
        "Perder o foco deve liberar uma ação que estava pressionada."
    )
    _expect(_last_direction == Vector2.ZERO, "Perder o foco deve zerar o analógico.")

    controls.queue_free()
    await process_frame
    if _failures == 0:
        print("MOBILE CONTROLS TESTS: PASS | action_events=", _action_events, " | movement_events=", _movement_events)
        quit(0)
    else:
        push_error("MOBILE CONTROLS TESTS: %d falha(s)." % _failures)
        quit(1)


func _on_action_changed(action: StringName, pressed: bool) -> void:
    _last_action = action
    _last_pressed = pressed
    _action_states[action] = pressed
    _action_events += 1


func _on_movement_changed(direction: Vector2) -> void:
    _last_direction = direction
    _movement_events += 1


func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)
