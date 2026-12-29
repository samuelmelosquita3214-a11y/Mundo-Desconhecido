extends CanvasLayer
class_name MobileControls

@export var control_size: Vector2 = Vector2(64.0, 64.0)
@export var edge_margin: float = 22.0

var _player: ExplorationPlayer
var _root_control: Control

func _ready() -> void:
    _player = get_parent().get_node_or_null("Player") as ExplorationPlayer
    if not OS.has_feature("mobile"):
        return
    _build_touch_interface()

func _build_touch_interface() -> void:
    _root_control = Control.new()
    _root_control.name = "TouchInterface"
    _root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _root_control.mouse_filter = Control.MOUSE_FILTER_PASS
    _root_control.gui_input.connect(_on_touch_input)
    add_child(_root_control)

    _create_action_button("◀", &"move_left", Vector2(0.0, 1.0), Vector2(edge_margin + control_size.x, -edge_margin - control_size.y * 1.1))
    _create_action_button("▶", &"move_right", Vector2(0.0, 1.0), Vector2(edge_margin + control_size.x * 2.15, -edge_margin - control_size.y * 1.1))
    _create_action_button("▲", &"move_forward", Vector2(0.0, 1.0), Vector2(edge_margin + control_size.x * 1.58, -edge_margin - control_size.y * 2.15))
    _create_action_button("▼", &"move_back", Vector2(0.0, 1.0), Vector2(edge_margin + control_size.x * 1.58, -edge_margin - edge_margin * 0.4))

    _create_action_button("PULAR", &"jump", Vector2(1.0, 1.0), Vector2(-edge_margin - control_size.x, -edge_margin - control_size.y * 1.2), Vector2(78.0, 68.0))
    _create_action_button("CORRER", &"sprint", Vector2(1.0, 1.0), Vector2(-edge_margin - control_size.x * 2.15, -edge_margin - control_size.y * 0.25))
    _create_action_button("ROLAR", &"roll", Vector2(1.0, 1.0), Vector2(-edge_margin - control_size.x * 2.15, -edge_margin - control_size.y * 1.45))

func _create_action_button(
    button_text: String,
    action: StringName,
    anchor: Vector2,
    offset: Vector2,
    size: Vector2 = Vector2.ZERO
) -> void:
    var button := Button.new()
    button.name = "Touch_" + String(action)
    button.text = button_text
    button.anchor_left = anchor.x
    button.anchor_right = anchor.x
    button.anchor_top = anchor.y
    button.anchor_bottom = anchor.y
    button.offset_left = offset.x
    button.offset_top = offset.y
    var final_size: Vector2 = size if size != Vector2.ZERO else control_size
    button.offset_right = offset.x + final_size.x
    button.offset_bottom = offset.y + final_size.y
    button.focus_mode = Control.FOCUS_NONE
    button.add_theme_font_size_override("font_size", 15)
    button.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
    button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.055, 0.075, 0.11, 0.66)
    normal.border_color = Color(0.55, 0.68, 0.86, 0.75)
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(14)
    button.add_theme_stylebox_override("normal", normal)
    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = Color(0.12, 0.34, 0.62, 0.9)
    button.add_theme_stylebox_override("pressed", pressed)
    button.button_down.connect(_press_action.bind(action))
    button.button_up.connect(_release_action.bind(action))
    _root_control.add_child(button)

func _press_action(action: StringName) -> void:
    Input.action_press(action)

func _release_action(action: StringName) -> void:
    Input.action_release(action)

func _on_touch_input(event: InputEvent) -> void:
    if _player == null:
        return
    if event is InputEventScreenDrag:
        var drag: InputEventScreenDrag = event as InputEventScreenDrag
        if drag.position.x > get_viewport().get_visible_rect().size.x * 0.42:
            _player.apply_touch_camera_motion(drag.relative)
            _root_control.accept_event()

func _exit_tree() -> void:
    for action: StringName in [&"move_left", &"move_right", &"move_forward", &"move_back", &"jump", &"sprint", &"roll"]:
        Input.action_release(action)
