extends CanvasLayer
class_name MobileControls

@export var force_visible_for_testing: bool = false
@export_range(0.6, 1.4, 0.05) var control_scale: float = 1.0

var _controls_root: Control
var _joystick: Control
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

    _add_virtual_joystick()
    _add_action_button("PULAR", &"jump", -28.0, -112.0)
    _add_action_button("CORRER", &"sprint", -28.0, -28.0)

func _add_virtual_joystick() -> void:
    var joystick_script: Script = load("res://scripts/player/virtual_joystick.gd") as Script
    if joystick_script == null:
        push_error("Não foi possível carregar o joystick virtual.")
        return

    _joystick = Control.new()
    _joystick.name = "VirtualJoystick"
    _joystick.set_script(joystick_script)
    var joystick_size: float = 160.0 * control_scale
    _joystick.custom_minimum_size = Vector2.ONE * joystick_size
    _joystick.size = Vector2.ONE * joystick_size
    _joystick.anchor_left = 0.0
    _joystick.anchor_right = 0.0
    _joystick.anchor_top = 1.0
    _joystick.anchor_bottom = 1.0
    _joystick.offset_left = 24.0 * control_scale
    _joystick.offset_right = (24.0 + 160.0) * control_scale
    _joystick.offset_top = -(184.0 * control_scale)
    _joystick.offset_bottom = -(24.0 * control_scale)
    _controls_root.add_child(_joystick)

func _add_action_button(
    label: String,
    action_name: StringName,
    horizontal_offset: float,
    bottom_offset: float
) -> void:
    var button: Button = Button.new()
    var scaled_size: float = 76.0 * control_scale
    button.name = "Action_" + String(action_name)
    button.text = label
    button.custom_minimum_size = Vector2.ONE * scaled_size
    button.size = Vector2.ONE * scaled_size
    button.focus_mode = Control.FOCUS_NONE
    button.mouse_filter = Control.MOUSE_FILTER_STOP
    button.modulate = Color(1.0, 1.0, 1.0, 0.82)
    button.anchor_left = 1.0
    button.anchor_right = 1.0
    button.anchor_top = 1.0
    button.anchor_bottom = 1.0
    button.offset_left = (horizontal_offset - 76.0) * control_scale
    button.offset_right = horizontal_offset * control_scale
    button.offset_top = (bottom_offset - 76.0) * control_scale
    button.offset_bottom = bottom_offset * control_scale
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
    if is_instance_valid(_joystick):
        _joystick.call("_reset_stick")
