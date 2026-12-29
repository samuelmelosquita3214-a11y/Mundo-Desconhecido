extends CanvasLayer
class_name MobileControls

@export var force_visible_for_testing: bool = false

var _controls_root: Control
var _actions: Array[StringName] = [
    &"move_left",
    &"move_right",
    &"move_forward",
    &"move_back",
    &"jump",
    &"sprint"
]

func _ready() -> void:
    if not OS.has_feature("mobile") and not force_visible_for_testing:
        return

    _ensure_actions()
    _build_controls()

func _exit_tree() -> void:
    _release_all_actions()

func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        _release_all_actions()

func _ensure_actions() -> void:
    for action_name: StringName in _actions:
        if not InputMap.has_action(action_name):
            InputMap.add_action(action_name)

func _build_controls() -> void:
    _controls_root = Control.new()
    _controls_root.name = "TouchControls"
    _controls_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _controls_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_controls_root)

    var viewport_size: Vector2 = get_viewport().get_visible_rect().size
    var button_scale: float = clampf(minf(viewport_size.x, viewport_size.y) * 0.14 / 76.0, 0.74, 1.0)

    _add_action_button("◀", &"move_left", false, 24.0, -100.0, button_scale)
    _add_action_button("▶", &"move_right", false, 176.0, -100.0, button_scale)
    _add_action_button("▲", &"move_forward", false, 100.0, -176.0, button_scale)
    _add_action_button("▼", &"move_back", false, 100.0, -24.0, button_scale)
    _add_action_button("PULAR", &"jump", true, -24.0, -112.0, button_scale)
    _add_action_button("CORRER", &"sprint", true, -24.0, -24.0, button_scale)

func _add_action_button(
    label: String,
    action_name: StringName,
    align_right: bool,
    horizontal_offset: float,
    bottom_offset: float,
    button_scale: float
) -> void:
    var button := Button.new()
    var scaled_size: float = 76.0 * button_scale
    button.name = "Action_" + String(action_name)
    button.text = label
    button.custom_minimum_size = Vector2(scaled_size, scaled_size)
    button.size = Vector2(scaled_size, scaled_size)
    button.focus_mode = Control.FOCUS_NONE
    button.modulate = Color(1.0, 1.0, 1.0, 0.78)
    button.anchor_top = 1.0
    button.anchor_bottom = 1.0

    if align_right:
        button.anchor_left = 1.0
        button.anchor_right = 1.0
        button.offset_left = (horizontal_offset - 76.0) * button_scale
        button.offset_right = horizontal_offset * button_scale
    else:
        button.anchor_left = 0.0
        button.anchor_right = 0.0
        button.offset_left = horizontal_offset * button_scale
        button.offset_right = (horizontal_offset + 76.0) * button_scale

    button.offset_top = (bottom_offset - 76.0) * button_scale
    button.offset_bottom = bottom_offset * button_scale
    button.button_down.connect(_press_action.bind(action_name))
    button.button_up.connect(_release_action.bind(action_name))
    _controls_root.add_child(button)

func _press_action(action_name: StringName) -> void:
    if InputMap.has_action(action_name):
        Input.action_press(action_name)

func _release_action(action_name: StringName) -> void:
    if InputMap.has_action(action_name):
        Input.action_release(action_name)

func _release_all_actions() -> void:
    for action_name: StringName in _actions:
        if InputMap.has_action(action_name):
            Input.action_release(action_name)
