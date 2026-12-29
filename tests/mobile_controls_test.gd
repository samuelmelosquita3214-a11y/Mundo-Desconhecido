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
    var button_names: Array[StringName] = [&"sprint", &"slide", &"reset_test"]
    _expect(button_centers.size() == 3, "A interface deve exibir CORRER, SLIDE e RESET.")
    _expect(button_centers.has(&"sprint"), "O botão CORRER deve existir.")
    _expect(button_centers.has(&"slide"), "O botão SLIDE deve existir.")
    _expect(button_centers.has(&"reset_test"), "O botão RESET deve existir.")
    for first_index: int in range(button_names.size()):
        for second_index: int in range(first_index + 1, button_names.size()):
            var first_center: Vector2 = button_centers.get(button_names[first_index], Vector2.ZERO)
            var second_center: Vector2 = button_centers.get(button_names[second_index], Vector2.ZERO)
            _expect(
                first_center.distance_to(second_center) > 80.3,
                "As áreas de toque dos dois botões não podem se sobrepor."
            )

    var sprint_center: Vector2 = button_centers.get(&"sprint", Vector2.ZERO)
    controls.call("_handle_touch_press", 1, sprint_center)
    _expect(_last_action == &"sprint" and _last_pressed, "O toque em CORRER deve emitir pressionado.")
    controls.call("_handle_touch_release", 1)
    _expect(_last_action == &"sprint" and not _last_pressed, "Soltar CORRER deve emitir liberado.")

    var slide_center: Vector2 = button_centers.get(&"slide", Vector2.ZERO)
    controls.call("_handle_touch_press", 2, slide_center)
    _expect(_last_action == &"slide" and _last_pressed, "O toque em SLIDE deve emitir pressionado.")
    controls.call("_handle_touch_release", 2)
    _expect(_last_action == &"slide" and not _last_pressed, "Soltar SLIDE deve emitir liberado.")

    var reset_center: Vector2 = button_centers.get(&"reset_test", Vector2.ZERO)
    controls.call("_handle_touch_press", 7, reset_center)
    _expect(_last_action == &"reset_test" and _last_pressed, "O toque em RESET deve emitir pressionado.")
    controls.call("_handle_touch_release", 7)
    _expect(_last_action == &"reset_test" and not _last_pressed, "Soltar RESET deve emitir liberado.")

    var joystick_origin: Vector2 = Vector2(viewport_size.x * 0.1, viewport_size.y * 0.8)
    controls.call("_handle_touch_press", 3, joystick_origin)
    controls.call("_update_joystick", joystick_origin + Vector2(29.0, 0.0))
    _expect(
        _last_direction.x > 0.45 and _last_direction.x < 0.55,
        "O analógico deve preservar a inclinação parcial para controlar a velocidade de caminhada."
    )
    controls.call("_update_joystick", joystick_origin + Vector2(58.0, 0.0))
    _expect(_last_direction.x > 0.95, "O analógico deve emitir direção horizontal positiva em inclinação máxima.")
    controls.call("_handle_touch_release", 3)
    _expect(_last_direction == Vector2.ZERO, "Soltar o analógico deve zerar a direção.")

    controls.call("_handle_touch_press", 4, sprint_center)
    controls.call("_handle_touch_press", 5, sprint_center)
    controls.call("_handle_touch_release", 4)
    _expect(
        _action_states.get(&"sprint", false),
        "Um segundo dedo mantendo CORRER pressionado deve impedir a liberação prematura."
    )
    controls.call("_handle_touch_release", 5)
    _expect(
        not _action_states.get(&"sprint", true),
        "Soltar o último dedo deve liberar CORRER."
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
