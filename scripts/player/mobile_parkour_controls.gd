extends Control
class_name MobileParkourControls

const JOYSTICK_RADIUS: float = 58.0
const BUTTON_RADIUS: float = 34.0
const JOYSTICK_DEADZONE: float = 0.08

var _joystick_index: int = -1
var _joystick_origin: Vector2 = Vector2.ZERO
var _joystick_vector: Vector2 = Vector2.ZERO
var _button_touches: Dictionary[int, StringName] = {}
var _button_centers: Dictionary[StringName, Vector2] = {}
var _font: Font


func _notification(what: int) -> void:
    if (
        what == NOTIFICATION_APPLICATION_FOCUS_OUT
        or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT
    ):
        _release_all_controls()


func _exit_tree() -> void:
    _release_all_controls()


func _ready() -> void:
    # Recebe toques diretamente, sem depender do hit-test do Control.
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _font = ThemeDB.fallback_font
    _update_button_layout()
    get_viewport().size_changed.connect(_update_button_layout)
    queue_redraw()


func _update_button_layout() -> void:
    var size: Vector2 = get_viewport_rect().size
    _button_centers = {
        &"jump": Vector2(size.x - 82.0, size.y - 108.0),
        &"sprint": Vector2(size.x - 174.0, size.y - 82.0),
        &"slide": Vector2(size.x - 174.0, size.y - 166.0),
        &"parkour": Vector2(size.x - 82.0, size.y - 198.0)
    }
    queue_redraw()


func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        var touch: InputEventScreenTouch = event as InputEventScreenTouch
        if touch.pressed:
            _handle_touch_press(touch.index, touch.position)
        else:
            _handle_touch_release(touch.index)
    elif event is InputEventScreenDrag:
        var drag: InputEventScreenDrag = event as InputEventScreenDrag
        if drag.index == _joystick_index:
            _update_joystick(drag.position)
            get_viewport().set_input_as_handled()
        elif _button_touches.has(drag.index):
            get_viewport().set_input_as_handled()


func _handle_touch_press(index: int, position: Vector2) -> void:
    var size: Vector2 = get_viewport_rect().size
    if position.x < size.x * 0.43 and position.y > size.y * 0.48:
        if _joystick_index == -1:
            _joystick_index = index
            _joystick_origin = position
            _update_joystick(position)
            get_viewport().set_input_as_handled()
        return

    for action: StringName in _button_centers:
        if position.distance_to(_button_centers[action]) <= BUTTON_RADIUS * 1.65:
            _button_touches[index] = action
            Input.action_press(action)
            get_viewport().set_input_as_handled()
            queue_redraw()
            return


func _handle_touch_release(index: int) -> void:
    if index == _joystick_index:
        _joystick_index = -1
        _joystick_vector = Vector2.ZERO
        _release_movement_actions()
        get_viewport().set_input_as_handled()
    elif _button_touches.has(index):
        var action: StringName = _button_touches[index]
        _button_touches.erase(index)
        if not _is_action_still_pressed(action):
            Input.action_release(action)
        get_viewport().set_input_as_handled()
        queue_redraw()


func _update_joystick(position: Vector2) -> void:
    var offset: Vector2 = position - _joystick_origin
    _joystick_vector = offset.limit_length(JOYSTICK_RADIUS) / JOYSTICK_RADIUS
    _set_axis_action(&"move_left", maxf(-_joystick_vector.x, 0.0))
    _set_axis_action(&"move_right", maxf(_joystick_vector.x, 0.0))
    _set_axis_action(&"move_forward", maxf(-_joystick_vector.y, 0.0))
    _set_axis_action(&"move_back", maxf(_joystick_vector.y, 0.0))
    get_viewport().set_input_as_handled()
    queue_redraw()


func _set_axis_action(action: StringName, strength: float) -> void:
    if strength > JOYSTICK_DEADZONE:
        Input.action_press(action, strength)
    else:
        Input.action_release(action)


func _release_movement_actions() -> void:
    for action: StringName in [&"move_left", &"move_right", &"move_forward", &"move_back"]:
        if InputMap.has_action(action):
            Input.action_release(action)


func _release_all_controls() -> void:
    for action: StringName in [
        &"move_left", &"move_right", &"move_forward", &"move_back",
        &"jump", &"sprint", &"slide", &"parkour"
    ]:
        if InputMap.has_action(action):
            Input.action_release(action)
    _joystick_index = -1
    _joystick_origin = Vector2.ZERO
    _joystick_vector = Vector2.ZERO
    _button_touches.clear()
    if is_inside_tree():
        queue_redraw()


func _is_action_still_pressed(action: StringName) -> bool:
    for pressed_action: StringName in _button_touches.values():
        if pressed_action == action:
            return true
    return false


func _draw() -> void:
    if not OS.has_feature("mobile"):
        return

    var size: Vector2 = get_viewport_rect().size
    var joystick_center: Vector2 = _joystick_origin
    if _joystick_index == -1:
        joystick_center = Vector2(112.0, size.y - 112.0)

    draw_circle(joystick_center, JOYSTICK_RADIUS, Color(0.08, 0.10, 0.14, 0.22))
    draw_arc(joystick_center, JOYSTICK_RADIUS, 0.0, TAU, 48, Color(0.85, 0.9, 1.0, 0.55), 3.0)
    var knob_center: Vector2 = joystick_center + _joystick_vector * JOYSTICK_RADIUS
    draw_circle(knob_center, 23.0, Color(0.78, 0.86, 1.0, 0.55))

    for action: StringName in _button_centers:
        var pressed: bool = _button_touches.values().has(action)
        var center: Vector2 = _button_centers[action]
        var fill: Color = Color(0.12, 0.16, 0.23, 0.58)
        if pressed:
            fill = Color(0.25, 0.58, 0.9, 0.8)
        draw_circle(center, BUTTON_RADIUS, fill)
        draw_arc(center, BUTTON_RADIUS, 0.0, TAU, 40, Color(0.9, 0.94, 1.0, 0.8), 2.5)
        draw_string(
            _font,
            center + Vector2(-BUTTON_RADIUS * 0.55, 5.0),
            _get_action_label(action),
            HORIZONTAL_ALIGNMENT_CENTER,
            BUTTON_RADIUS * 1.1,
            16,
            Color.WHITE
        )


func _get_action_label(action: StringName) -> String:
    match action:
        &"jump":
            return "PULO"
        &"sprint":
            return "CORRER"
        &"slide":
            return "SLIDE"
        &"parkour":
            return "AÇÃO"
        _:
            return "?"
