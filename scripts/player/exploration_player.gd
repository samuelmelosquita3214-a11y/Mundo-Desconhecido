extends CharacterBody3D
class_name ExplorationPlayer

signal landed(impact_strength: float)
signal movement_state_changed(previous_state: MovementState, new_state: MovementState)

enum MovementState {
    IDLE,
    WALK,
    RUN,
    JUMP,
    FALL,
    LAND
}

@export_group("Movimento")
@export var walk_speed: float = 4.2
@export var run_speed: float = 7.0
@export var ground_acceleration: float = 25.0
@export var ground_deceleration: float = 30.0
@export var air_acceleration: float = 8.0
@export var air_deceleration: float = 3.5
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.72
@export var rotation_smoothing: float = 14.0

@export_group("Salto")
@export var jump_velocity: float = 6.0
@export_range(0.0, 0.3, 0.01) var coyote_time: float = 0.13
@export_range(0.0, 0.3, 0.01) var jump_buffer_time: float = 0.15
@export_range(0.1, 1.0, 0.05) var jump_release_multiplier: float = 0.48
@export var maximum_fall_speed: float = 22.0

@export_group("Câmera")
@export var mouse_sensitivity: float = 0.0025
@export var minimum_camera_pitch: float = -0.82
@export var maximum_camera_pitch: float = 0.42

@onready var camera_pivot: Node3D = get_node_or_null("CameraPivot") as Node3D

var movement_state: MovementState = MovementState.IDLE
var landing_impact: float = 0.0
var movement_speed_ratio: float = 0.0
var jump_preparation: float = 0.0
var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
var _camera_yaw: float = 0.0
var _camera_pitch: float = -0.12
var _coyote_remaining: float = 0.0
var _jump_buffer_remaining: float = 0.0
var _fall_speed: float = 0.0
var _landing_state_time: float = 0.0

func _ready() -> void:
    floor_snap_length = 0.25
    floor_stop_on_slope = true
    floor_constant_speed = false
    if not OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _camera_yaw = rotation.y
    _sync_camera_rotation()

func apply_touch_camera_motion(relative_motion: Vector2) -> void:
    _camera_yaw -= relative_motion.x * mouse_sensitivity
    _camera_pitch = clampf(
        _camera_pitch - relative_motion.y * mouse_sensitivity,
        minimum_camera_pitch,
        maximum_camera_pitch
    )
    _sync_camera_rotation()

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and camera_pivot != null:
        var motion: InputEventMouseMotion = event as InputEventMouseMotion
        apply_touch_camera_motion(motion.relative)
    elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _physics_process(delta: float) -> void:
    var on_floor_before_move: bool = is_on_floor()
    _update_jump_timers(delta, on_floor_before_move)
    _apply_vertical_movement(delta, on_floor_before_move)
    _apply_horizontal_movement(delta, on_floor_before_move)
    _rotate_toward_movement(delta)
    _sync_camera_rotation()
    move_and_slide()
    _detect_landing(on_floor_before_move)
    _update_movement_state()
    landing_impact = move_toward(landing_impact, 0.0, delta * 2.8)
    jump_preparation = move_toward(jump_preparation, 0.0, delta * 5.0)
    _landing_state_time = maxf(0.0, _landing_state_time - delta)

func _update_jump_timers(delta: float, on_floor: bool) -> void:
    if Input.is_action_just_pressed("jump"):
        _jump_buffer_remaining = jump_buffer_time
        jump_preparation = 1.0
    else:
        _jump_buffer_remaining = maxf(0.0, _jump_buffer_remaining - delta)

    if on_floor:
        _coyote_remaining = coyote_time
    else:
        _coyote_remaining = maxf(0.0, _coyote_remaining - delta)

func _apply_vertical_movement(delta: float, on_floor: bool) -> void:
    if not on_floor:
        velocity.y = maxf(velocity.y - _gravity * delta, -maximum_fall_speed)
        _fall_speed = minf(_fall_speed, velocity.y)
    elif velocity.y < 0.0:
        velocity.y = 0.0
        _fall_speed = 0.0

    if _jump_buffer_remaining > 0.0 and _coyote_remaining > 0.0:
        velocity.y = jump_velocity
        _jump_buffer_remaining = 0.0
        _coyote_remaining = 0.0
        _fall_speed = 0.0
    elif velocity.y > 0.0 and Input.is_action_just_released("jump"):
        velocity.y *= jump_release_multiplier

func _apply_horizontal_movement(delta: float, on_floor: bool) -> void:
    var input_vector: Vector2 = Input.get_vector(
        "move_left",
        "move_right",
        "move_forward",
        "move_back"
    )
    var camera_basis: Basis = Basis(Vector3.UP, _camera_yaw)
    var direction: Vector3 = camera_basis * Vector3(input_vector.x, 0.0, input_vector.y)
    direction.y = 0.0
    direction = direction.normalized()

    var sprinting: bool = Input.is_action_pressed("sprint") and input_vector.length_squared() > 0.01
    var target_speed: float = run_speed if sprinting else walk_speed
    var target_velocity: Vector3 = direction * target_speed
    var acceleration_rate: float = ground_acceleration if on_floor else air_acceleration * air_control
    var deceleration_rate: float = ground_deceleration if on_floor else air_deceleration
    var rate_x: float = acceleration_rate if absf(target_velocity.x) > 0.01 else deceleration_rate
    var rate_z: float = acceleration_rate if absf(target_velocity.z) > 0.01 else deceleration_rate
    velocity.x = move_toward(velocity.x, target_velocity.x, rate_x * delta)
    velocity.z = move_toward(velocity.z, target_velocity.z, rate_z * delta)
    movement_speed_ratio = clampf(
        Vector2(velocity.x, velocity.z).length() / maxf(run_speed, 0.1),
        0.0,
        1.0
    )

func _rotate_toward_movement(delta: float) -> void:
    var horizontal_velocity: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
    if horizontal_velocity.length_squared() < 0.06:
        return
    var target_angle: float = atan2(-horizontal_velocity.x, -horizontal_velocity.z)
    var blend: float = 1.0 - exp(-rotation_smoothing * delta)
    global_rotation.y = lerp_angle(global_rotation.y, target_angle, blend)

func _sync_camera_rotation() -> void:
    if camera_pivot == null:
        return
    camera_pivot.rotation.y = wrapf(_camera_yaw - global_rotation.y, -PI, PI)
    camera_pivot.rotation.x = _camera_pitch

func _detect_landing(on_floor_before_move: bool) -> void:
    if not on_floor_before_move and is_on_floor():
        landing_impact = clampf(absf(_fall_speed) / 13.0, 0.0, 1.0)
        landed.emit(landing_impact)
        _fall_speed = 0.0
        _landing_state_time = 0.16
        _set_movement_state(MovementState.LAND)

func _update_movement_state() -> void:
    if _landing_state_time > 0.0:
        _set_movement_state(MovementState.LAND)
    elif not is_on_floor():
        _set_movement_state(MovementState.JUMP if velocity.y > 0.0 else MovementState.FALL)
    else:
        var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
        if horizontal_speed < 0.18:
            _set_movement_state(MovementState.IDLE)
        elif Input.is_action_pressed("sprint"):
            _set_movement_state(MovementState.RUN)
        else:
            _set_movement_state(MovementState.WALK)

func _set_movement_state(new_state: MovementState) -> void:
    if movement_state == new_state:
        return
    var previous_state: MovementState = movement_state
    movement_state = new_state
    movement_state_changed.emit(previous_state, new_state)
