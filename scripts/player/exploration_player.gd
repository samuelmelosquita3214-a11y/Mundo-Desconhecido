extends CharacterBody3D
class_name ExplorationPlayer

signal landed(impact_strength: float)

@export_group("Movimento")
@export var move_speed: float = 6.5
@export var ground_acceleration: float = 24.0
@export var ground_deceleration: float = 28.0
@export var air_acceleration: float = 8.0
@export var air_deceleration: float = 3.5
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.72

@export_group("Salto")
@export var jump_velocity: float = 5.8
@export_range(0.0, 0.3, 0.01) var coyote_time: float = 0.12
@export_range(0.0, 0.3, 0.01) var jump_buffer_time: float = 0.14
@export_range(0.1, 1.0, 0.05) var jump_release_multiplier: float = 0.48

@export_group("Câmera")
@export var mouse_sensitivity: float = 0.0025
@export var rotation_smoothing: float = 12.0

@onready var camera_pivot: Node3D = get_node_or_null("CameraPivot") as Node3D

var landing_impact: float = 0.0
var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
var _coyote_remaining: float = 0.0
var _jump_buffer_remaining: float = 0.0
var _fall_speed: float = 0.0

func _ready() -> void:
    floor_snap_length = 0.22
    floor_stop_on_slope = true
    floor_constant_speed = true

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and camera_pivot != null:
        var motion: InputEventMouseMotion = event as InputEventMouseMotion
        rotate_y(-motion.relative.x * mouse_sensitivity)
        camera_pivot.rotate_x(-motion.relative.y * mouse_sensitivity)
        camera_pivot.rotation.x = clampf(camera_pivot.rotation.x, -0.85, 0.45)
    if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _physics_process(delta: float) -> void:
    var on_floor_before_move: bool = is_on_floor()
    _update_jump_timers(delta, on_floor_before_move)
    _apply_vertical_movement(delta, on_floor_before_move)
    _apply_horizontal_movement(delta, on_floor_before_move)
    _rotate_toward_movement(delta)
    move_and_slide()
    _detect_landing(on_floor_before_move)
    landing_impact = move_toward(landing_impact, 0.0, delta * 3.8)

func _update_jump_timers(delta: float, on_floor: bool) -> void:
    if Input.is_action_just_pressed("jump"):
        _jump_buffer_remaining = jump_buffer_time
    else:
        _jump_buffer_remaining = maxf(0.0, _jump_buffer_remaining - delta)

    if on_floor:
        _coyote_remaining = coyote_time
    else:
        _coyote_remaining = maxf(0.0, _coyote_remaining - delta)

func _apply_vertical_movement(delta: float, on_floor: bool) -> void:
    if not on_floor:
        velocity.y -= _gravity * delta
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
    var input_vector: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var direction: Vector3 = (transform.basis * Vector3(input_vector.x, 0.0, input_vector.y)).normalized()
    var target_velocity: Vector3 = direction * move_speed

    var acceleration_rate: float = ground_acceleration if on_floor else air_acceleration * air_control
    var deceleration_rate: float = ground_deceleration if on_floor else air_deceleration
    var rate_x: float = acceleration_rate if not is_zero_approx(target_velocity.x) else deceleration_rate
    var rate_z: float = acceleration_rate if not is_zero_approx(target_velocity.z) else deceleration_rate
    velocity.x = move_toward(velocity.x, target_velocity.x, rate_x * delta)
    velocity.z = move_toward(velocity.z, target_velocity.z, rate_z * delta)

func _rotate_toward_movement(delta: float) -> void:
    var horizontal_velocity: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
    if horizontal_velocity.length_squared() < 0.04:
        return
    var local_direction: Vector3 = global_basis.inverse() * horizontal_velocity.normalized()
    var target_angle: float = atan2(-local_direction.x, -local_direction.z)
    var blend: float = 1.0 - exp(-rotation_smoothing * delta)
    rotation.y = lerp_angle(rotation.y, rotation.y + target_angle, blend)

func _detect_landing(on_floor_before_move: bool) -> void:
    var on_floor_after_move: bool = is_on_floor()
    if not on_floor_before_move and on_floor_after_move:
        landing_impact = clampf(absf(_fall_speed) / 12.0, 0.0, 1.0)
        landed.emit(landing_impact)
        _fall_speed = 0.0
