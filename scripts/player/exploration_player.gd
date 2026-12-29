extends CharacterBody3D
class_name ExplorationPlayer

@export_group("Movimentação")
@export var move_speed: float = 6.5
@export var sprint_multiplier: float = 1.45
@export var acceleration: float = 18.0
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.65
@export var rotation_speed: float = 12.0

@export_group("Salto")
@export var jump_velocity: float = 5.8
@export_range(0.0, 0.3, 0.01) var jump_buffer_seconds: float = 0.12
@export_range(0.0, 0.3, 0.01) var coyote_time_seconds: float = 0.10

@export_group("Câmera")
@export var mouse_sensitivity: float = 0.0025
@export var minimum_camera_pitch: float = -0.85
@export var maximum_camera_pitch: float = 0.45

@onready var camera_pivot: Node3D = get_node_or_null("CameraPivot") as Node3D
@onready var visual: Node3D = get_node_or_null("Visual") as Node3D

var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
var _jump_buffer_remaining: float = 0.0
var _coyote_remaining: float = 0.0

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        var mouse_button: InputEventMouseButton = event as InputEventMouseButton
        if (
            not OS.has_feature("mobile")
            and mouse_button.button_index == MOUSE_BUTTON_LEFT
            and mouse_button.pressed
        ):
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

    if event is InputEventMouseMotion and camera_pivot != null:
        if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
            var motion: InputEventMouseMotion = event as InputEventMouseMotion
            _apply_camera_look(motion.screen_relative)

    if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _physics_process(delta: float) -> void:
    _update_jump_timers(delta)
    _apply_vertical_movement(delta)
    _apply_horizontal_movement(delta)
    move_and_slide()

func _apply_camera_look(relative_motion: Vector2) -> void:
    if camera_pivot == null:
        return

    camera_pivot.rotate_y(-relative_motion.x * mouse_sensitivity)
    camera_pivot.rotation.x = clampf(
        camera_pivot.rotation.x - relative_motion.y * mouse_sensitivity,
        minimum_camera_pitch,
        maximum_camera_pitch
    )

func _update_jump_timers(delta: float) -> void:
    if Input.is_action_just_pressed("jump"):
        _jump_buffer_remaining = jump_buffer_seconds
    else:
        _jump_buffer_remaining = maxf(_jump_buffer_remaining - delta, 0.0)

    if is_on_floor():
        _coyote_remaining = coyote_time_seconds
        if velocity.y < 0.0:
            velocity.y = -0.5
    else:
        _coyote_remaining = maxf(_coyote_remaining - delta, 0.0)

    if _jump_buffer_remaining > 0.0 and _coyote_remaining > 0.0:
        velocity.y = jump_velocity
        _jump_buffer_remaining = 0.0
        _coyote_remaining = 0.0

func _apply_vertical_movement(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= _gravity * delta

func _apply_horizontal_movement(delta: float) -> void:
    var input_vector: Vector2 = Input.get_vector(
        "move_left",
        "move_right",
        "move_forward",
        "move_back"
    )
    var movement_basis: Basis = camera_pivot.global_basis if camera_pivot != null else global_basis
    var camera_right: Vector3 = movement_basis.x
    var camera_forward: Vector3 = -movement_basis.z
    camera_right.y = 0.0
    camera_forward.y = 0.0
    camera_right = camera_right.normalized()
    camera_forward = camera_forward.normalized()

    var direction: Vector3 = (
        camera_right * input_vector.x
        + camera_forward * -input_vector.y
    ).normalized()

    var speed_multiplier: float = (
        sprint_multiplier if Input.is_action_pressed("sprint") else 1.0
    )
    var target_velocity: Vector3 = direction * move_speed * speed_multiplier
    var control_factor: float = 1.0 if is_on_floor() else air_control
    var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
    horizontal_velocity = horizontal_velocity.move_toward(
        target_velocity,
        acceleration * control_factor * delta
    )
    velocity.x = horizontal_velocity.x
    velocity.z = horizontal_velocity.z

    if visual != null and direction.length_squared() > 0.001:
        var target_angle: float = atan2(-direction.x, -direction.z)
        visual.global_rotation.y = lerp_angle(
            visual.global_rotation.y,
            target_angle,
            clampf(rotation_speed * delta, 0.0, 1.0)
        )
