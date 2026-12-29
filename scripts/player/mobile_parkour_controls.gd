extends Control
class_name MobileParkourControls

signal action_button_changed(action: StringName, pressed: bool)
signal movement_vector_changed(direction: Vector2)
signal control_feedback(message: String)

const JOYSTICK_RADIUS: float = 64.0
const BUTTON_RADIUS: float = 38.0
const BUTTON_TOUCH_RADIUS: float = BUTTON_RADIUS * 1.18

var _joystick_index: int = -1
var _joystick_origin: Vector2 = Vector2.ZERO
var _joystick_vector: Vector2 = Vector2.ZERO
var _button_touches: Dictionary[int, StringName] = {}
var _button_centers: Dictionary[StringName, Vector2] = {}
var _font: Font
var _player: Node3D
var _debug_refresh: float = 0.0
var _speed_ratio: float = 0.0
var _interaction_hint: String = ""


func _notification(what: int) -> void:
    if (
        what == NOTIFICATION_APPLICATION_FOCUS_OUT
        or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT
    ):
        _release_all_controls()


func _exit_tree() -> void:
    _release_all_controls()


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _font = ThemeDB.fallback_font
    _player = get_node_or_null("../../Player") as Node3D
    _update_button_layout()
    get_viewport().size_changed.connect(_update_button_layout)
    queue_redraw()


func _process(delta: float) -> void:
    _debug_refresh += delta
    if _debug_refresh >= 0.08:
        _debug_refresh = 0.0
        if _player != null:
            if _player.has_method("get_camera_speed_ratio"):
                _speed_ratio = float(_player.call("get_camera_speed_ratio"))
            if _player.has_method("get_interaction_hint"):
                _interaction_hint = String(_player.call("get_interaction_hint"))
        queue_redraw()


func _update_button_layout() -> void:
    var size: Vector2 = get_viewport_rect().size
    _button_centers = {
        &"jump": Vector2(size.x - 112.0, size.y - 122.0),
        &"slide": Vector2(size.x - 112.0, size.y - 222.0),
        &"sprint": Vector2(size.x - 210.0, size.y - 122.0),
        &"interact": Vector2(size.x - 210.0, size.y - 222.0)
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
        if position.distance_to(_button_centers[action]) <= BUTTON_TOUCH_RADIUS:
            _button_touches[index] = action
            action_button_changed.emit(action, true)
            control_feedback.emit("Botão %s pressionado" % _get_action_label(action))
            get_viewport().set_input_as_handled()
            queue_redraw()
            return


func _handle_touch_release(index: int) -> void:
    if index == _joystick_index:
        _joystick_index = -1
        _joystick_vector = Vector2.ZERO
        movement_vector_changed.emit(Vector2.ZERO)
        _release_movement_actions()
        get_viewport().set_input_as_handled()
    elif _button_touches.has(index):
        var action: StringName = _button_touches[index]
        _button_touches.erase(index)
        if not _is_action_still_pressed(action):
            action_button_changed.emit(action, false)
            control_feedback.emit("Botão %s liberado" % _get_action_label(action))
        get_viewport().set_input_as_handled()
        queue_redraw()


func _update_joystick(position: Vector2) -> void:
    var offset: Vector2 = position - _joystick_origin
    _joystick_vector = offset.limit_length(JOYSTICK_RADIUS) / JOYSTICK_RADIUS
    movement_vector_changed.emit(_joystick_vector)
    get_viewport().set_input_as_handled()
    queue_redraw()


func _release_movement_actions() -> void:
    for action: StringName in [&"move_left", &"move_right", &"move_forward", &"move_back"]:
        if InputMap.has_action(action):
            Input.action_release(action)


func _release_all_controls() -> void:
    var active_actions: Array[StringName] = []
    for action_value: Variant in _button_touches.values():
        var action: StringName = StringName(action_value)
        if not active_actions.has(action):
            active_actions.append(action)
    for action: StringName in active_actions:
        action_button_changed.emit(action, false)
    movement_vector_changed.emit(Vector2.ZERO)
    _joystick_index = -1
    _joystick_origin = Vector2.ZERO
    _joystick_vector = Vector2.ZERO
    _button_touches.clear()
    if is_inside_tree():
        queue_redraw()


func _is_action_still_pressed(action: StringName) -> bool:
    for touch_index: int in _button_touches:
        if _button_touches[touch_index] == action:
            return true
    return false


func _draw() -> void:
    var size: Vector2 = get_viewport_rect().size
    var center: Vector2 = size * 0.5
    var reticle_color: Color = Color(1.0, 1.0, 1.0, 0.82)
    draw_line(center + Vector2(-7.0, 0.0), center + Vector2(-2.0, 0.0), reticle_color, 1.5)
    draw_line(center + Vector2(2.0, 0.0), center + Vector2(7.0, 0.0), reticle_color, 1.5)
    draw_line(center + Vector2(0.0, -7.0), center + Vector2(0.0, -2.0), reticle_color, 1.5)
    draw_line(center + Vector2(0.0, 2.0), center + Vector2(0.0, 7.0), reticle_color, 1.5)

    var effect_strength: float = clampf((_speed_ratio - 0.48) / 0.8, 0.0, 0.55)
    if effect_strength > 0.01:
        var effect_color: Color = Color(0.78, 0.9, 1.0, effect_strength)
        for index: int in range(5):
            var offset_y: float = 70.0 + float(index) * 48.0
            var spread: float = 18.0 + float(index) * 13.0
            draw_line(
                Vector2(0.0, offset_y),
                Vector2(spread, offset_y - 22.0),
                effect_color,
                2.0
            )
            draw_line(
                Vector2(size.x, offset_y),
                Vector2(size.x - spread, offset_y - 22.0),
                effect_color,
                2.0
            )
            draw_line(
                Vector2(0.0, size.y - offset_y),
                Vector2(spread, size.y - offset_y + 22.0),
                effect_color,
                2.0
            )
            draw_line(
                Vector2(size.x, size.y - offset_y),
                Vector2(size.x - spread, size.y - offset_y + 22.0),
                effect_color,
                2.0
            )

    if not _interaction_hint.is_empty():
        draw_string(
            _font,
            center + Vector2(0.0, -28.0),
            _interaction_hint,
            HORIZONTAL_ALIGNMENT_CENTER,
            360.0,
            16,
            Color(1.0, 1.0, 1.0, 0.92)
        )

    if not OS.has_feature("mobile"):
        return

    draw_string(
        _font,
        Vector2(16.0, 26.0),
        "FPS %d" % Engine.get_frames_per_second(),
        HORIZONTAL_ALIGNMENT_LEFT,
        -1.0,
        16,
        Color(1.0, 1.0, 1.0, 0.9)
    )
    var joystick_center: Vector2 = _joystick_origin
    if _joystick_index == -1:
        joystick_center = Vector2(122.0, size.y - 122.0)

    draw_circle(joystick_center, JOYSTICK_RADIUS, Color(0.08, 0.10, 0.14, 0.22))
    draw_arc(joystick_center, JOYSTICK_RADIUS, 0.0, TAU, 48, Color(0.85, 0.9, 1.0, 0.55), 3.0)
    var knob_center: Vector2 = joystick_center + _joystick_vector * JOYSTICK_RADIUS
    draw_circle(knob_center, 23.0, Color(0.78, 0.86, 1.0, 0.55))

    for action: StringName in _button_centers:
        var pressed: bool = _is_action_still_pressed(action)
        var button_center: Vector2 = _button_centers[action]
        var fill: Color = Color(0.12, 0.16, 0.23, 0.58)
        if pressed:
            fill = Color(0.25, 0.58, 0.9, 0.8)
        draw_circle(button_center, BUTTON_RADIUS, fill)
        draw_arc(button_center, BUTTON_RADIUS, 0.0, TAU, 40, Color(0.9, 0.94, 1.0, 0.8), 2.5)
        draw_string(
            _font,
            button_center + Vector2(-36.0, 5.0),
            _get_action_label(action),
            HORIZONTAL_ALIGNMENT_CENTER,
            72.0,
            16,
            Color.WHITE
        )


func _get_action_label(action: StringName) -> String:
    match action:
        &"jump":
            return "PULAR"
        &"slide":
            return "SLIDE"
        &"sprint":
            return "CORRER"
        &"interact":
            return "USAR"
        _:
            return "?"
