extends Control
class_name VirtualJoystick

signal vector_changed(value: Vector2)

@export_range(48.0, 120.0, 1.0) var outer_radius: float = 76.0
@export_range(12.0, 36.0, 1.0) var knob_radius: float = 28.0
@export_range(0.0, 0.5, 0.01) var dead_zone: float = 0.16

var _touch_index: int = -1
var _mouse_active: bool = false
var _input_vector: Vector2 = Vector2.ZERO
var _knob_offset: Vector2 = Vector2.ZERO

func _ready() -> void:
    custom_minimum_size = Vector2.ONE * outer_radius * 2.0
    mouse_filter = Control.MOUSE_FILTER_STOP
    focus_mode = Control.FOCUS_NONE
    queue_redraw()

func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        var touch: InputEventScreenTouch = event as InputEventScreenTouch
        if touch.pressed and _touch_index == -1 and _mouse_active == false:
            _touch_index = touch.index
            _set_stick_position(_viewport_to_local(touch.position))
            accept_event()
        elif not touch.pressed and touch.index == _touch_index:
            _touch_index = -1
            _reset_stick()
            accept_event()
    elif event is InputEventScreenDrag:
        var drag: InputEventScreenDrag = event as InputEventScreenDrag
        if drag.index == _touch_index:
            _set_stick_position(_viewport_to_local(drag.position))
            accept_event()
    elif event is InputEventMouseButton:
        var mouse_button: InputEventMouseButton = event as InputEventMouseButton
        if mouse_button.button_index == MOUSE_BUTTON_LEFT:
            _mouse_active = mouse_button.pressed
            if _mouse_active:
                _set_stick_position(_viewport_to_local(mouse_button.position))
            else:
                _reset_stick()
            accept_event()
    elif event is InputEventMouseMotion and _mouse_active:
        var mouse_motion: InputEventMouseMotion = event as InputEventMouseMotion
        _set_stick_position(_viewport_to_local(mouse_motion.position))
        accept_event()

func _viewport_to_local(viewport_position: Vector2) -> Vector2:
    return get_global_transform_with_canvas().affine_inverse() * viewport_position

func _set_stick_position(pointer_position: Vector2) -> void:
    var center: Vector2 = size * 0.5
    var offset: Vector2 = pointer_position - center
    var radius: float = maxf(outer_radius, 1.0)
    _knob_offset = offset.limit_length(radius)
    var raw_vector: Vector2 = _knob_offset / radius
    var strength: float = raw_vector.length()
    if strength <= dead_zone:
        _input_vector = Vector2.ZERO
    else:
        var scaled_strength: float = inverse_lerp(dead_zone, 1.0, minf(strength, 1.0))
        _input_vector = raw_vector.normalized() * scaled_strength
    _apply_movement_actions()
    vector_changed.emit(_input_vector)
    queue_redraw()

func _apply_movement_actions() -> void:
    _set_action_strength(&"move_left", maxf(-_input_vector.x, 0.0))
    _set_action_strength(&"move_right", maxf(_input_vector.x, 0.0))
    _set_action_strength(&"move_forward", maxf(-_input_vector.y, 0.0))
    _set_action_strength(&"move_back", maxf(_input_vector.y, 0.0))

func _release_movement_actions() -> void:
    for action_name: StringName in [
        &"move_left",
        &"move_right",
        &"move_forward",
        &"move_back"
    ]:
        if InputMap.has_action(action_name):
            Input.action_release(action_name)

func _set_action_strength(action_name: StringName, strength: float) -> void:
    if not InputMap.has_action(action_name):
        InputMap.add_action(action_name)
    if strength > 0.001:
        Input.action_press(action_name, strength)
    else:
        Input.action_release(action_name)

func _reset_stick() -> void:
    _input_vector = Vector2.ZERO
    _knob_offset = Vector2.ZERO
    _release_movement_actions()
    vector_changed.emit(Vector2.ZERO)
    queue_redraw()

func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        _touch_index = -1
        _mouse_active = false
        _reset_stick()
    elif what == NOTIFICATION_PREDELETE:
        _input_vector = Vector2.ZERO
        _release_movement_actions()

func _draw() -> void:
    var center: Vector2 = size * 0.5
    draw_circle(center, outer_radius, Color(0.08, 0.10, 0.14, 0.42))
    draw_arc(center, outer_radius, 0.0, TAU, 48, Color(0.82, 0.88, 0.96, 0.62), 3.0, true)
    draw_circle(center + _knob_offset, knob_radius, Color(0.82, 0.88, 0.96, 0.78))
    draw_arc(center + _knob_offset, knob_radius, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.8), 2.0, true)
