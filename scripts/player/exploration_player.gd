extends CharacterBody3D
class_name ExplorationPlayer

signal landed(impact_strength: float)
signal movement_state_changed(previous_state: MovementState, new_state: MovementState)
signal parkour_started(parkour_type: StringName)

enum MovementState {
    IDLE,
    WALK,
    RUN,
    JUMP,
    FALL,
    LAND,
    VAULT,
    MANTLE,
    ROLL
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

@export_group("Parkour")
@export var parkour_forward_distance: float = 1.15
@export var vault_min_height: float = 0.32
@export var vault_max_height: float = 0.92
@export var mantle_max_height: float = 1.65
@export var vault_duration: float = 0.46
@export var mantle_duration: float = 0.68
@export var roll_duration: float = 0.62
@export var roll_speed: float = 8.2

@export_group("Câmera")
@export var mouse_sensitivity: float = 0.0025
@export var minimum_camera_pitch: float = -0.82
@export var maximum_camera_pitch: float = 0.42

@onready var camera_pivot: Node3D = get_node_or_null("CameraPivot") as Node3D

var movement_state: MovementState = MovementState.IDLE
var landing_impact: float = 0.0
var movement_speed_ratio: float = 0.0
var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
var _camera_yaw: float = 0.0
var _camera_pitch: float = -0.12
var _coyote_remaining: float = 0.0
var _jump_buffer_remaining: float = 0.0
var _fall_speed: float = 0.0
var _landing_state_time: float = 0.0
var _parkour_time: float = 0.0
var _parkour_duration: float = 0.0
var _parkour_start: Vector3 = Vector3.ZERO
var _parkour_target: Vector3 = Vector3.ZERO
var _parkour_clearance_height: float = 0.0
var _parkour_kind: StringName = &""
var _roll_remaining: float = 0.0
var _roll_direction: Vector3 = Vector3.ZERO
var _last_horizontal_velocity: Vector3 = Vector3.ZERO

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
    if movement_state == MovementState.VAULT or movement_state == MovementState.MANTLE:
        _update_parkour_motion(delta)
        _update_landing_timer(delta)
        return
    if movement_state == MovementState.ROLL:
        _update_roll_motion(delta)
        _update_landing_timer(delta)
        return

    var on_floor_before_move: bool = is_on_floor()
    _update_jump_timers(delta, on_floor_before_move)

    if Input.is_action_just_pressed("roll") and on_floor_before_move:
        _start_roll()
        return

    if Input.is_action_just_pressed("jump"):
        if _try_start_parkour():
            return

    _apply_vertical_movement(delta, on_floor_before_move)
    _apply_horizontal_movement(delta, on_floor_before_move)
    _rotate_toward_movement(delta)
    _sync_camera_rotation()
    move_and_slide()
    _detect_landing(on_floor_before_move)
    _update_movement_state()
    landing_impact = move_toward(landing_impact, 0.0, delta * 2.8)
    _update_landing_timer(delta)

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

func _try_start_parkour() -> bool:
    if not is_on_floor():
        return false

    var forward: Vector3 = Vector3(-sin(_camera_yaw), 0.0, -cos(_camera_yaw))
    var ray_origin: Vector3 = global_position - Vector3.UP * 0.65
    var ray_end: Vector3 = ray_origin + forward * parkour_forward_distance
    var obstacle_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
        ray_origin,
        ray_end
    )
    obstacle_query.exclude = [get_rid()]
    obstacle_query.collision_mask = collision_mask
    var obstacle_hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(obstacle_query)
    if obstacle_hit.is_empty():
        return false

    var obstacle_position: Vector3 = obstacle_hit["position"]
    var top_origin: Vector3 = obstacle_position + forward * 0.45 + Vector3.UP * mantle_max_height + Vector3.UP * 0.45
    var top_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
        top_origin,
        top_origin - Vector3.UP * (mantle_max_height + 1.2)
    )
    top_query.exclude = [get_rid()]
    top_query.collision_mask = collision_mask
    var top_hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(top_query)
    if top_hit.is_empty():
        return false

    var top_normal: Vector3 = top_hit["normal"]
    if top_normal.dot(Vector3.UP) < 0.68:
        return false

    var top_position: Vector3 = top_hit["position"]
    var feet_height: float = global_position.y - 0.9
    var obstacle_height: float = top_position.y - feet_height
    if obstacle_height < vault_min_height or obstacle_height > mantle_max_height:
        return false

    var destination: Vector3 = top_position + forward * 1.75 + Vector3.UP * 0.92
    _jump_buffer_remaining = 0.0
    _parkour_start = global_position
    _parkour_target = destination
    _parkour_time = 0.0
    _parkour_kind = &"vault" if obstacle_height <= vault_max_height else &"mantle"
    _parkour_duration = vault_duration if _parkour_kind == &"vault" else mantle_duration
    _parkour_clearance_height = top_position.y + 0.98
    _set_movement_state(
        MovementState.VAULT if _parkour_kind == &"vault" else MovementState.MANTLE
    )
    velocity = Vector3.ZERO
    parkour_started.emit(_parkour_kind)
    return true

func _update_parkour_motion(delta: float) -> void:
    _parkour_time = minf(_parkour_time + delta, _parkour_duration)
    var progress: float = clampf(_parkour_time / maxf(_parkour_duration, 0.01), 0.0, 1.0)
    var desired_position: Vector3
    var high_start: Vector3 = Vector3(
        _parkour_start.x,
        _parkour_clearance_height,
        _parkour_start.z
    )
    var high_end: Vector3 = Vector3(
        _parkour_target.x,
        _parkour_clearance_height,
        _parkour_target.z
    )

    if progress < 0.22:
        var lift_progress: float = progress / 0.22
        var eased_lift: float = lift_progress * lift_progress * (3.0 - 2.0 * lift_progress)
        desired_position = _parkour_start.lerp(high_start, eased_lift)
    elif progress < 0.78:
        var travel_progress: float = (progress - 0.22) / 0.56
        desired_position = high_start.lerp(high_end, travel_progress)
    else:
        var drop_progress: float = (progress - 0.78) / 0.22
        var eased_drop: float = drop_progress * drop_progress * (3.0 - 2.0 * drop_progress)
        desired_position = high_end.lerp(_parkour_target, eased_drop)

    var motion: Vector3 = desired_position - global_position
    var collision: KinematicCollision3D = move_and_collide(motion)
    if collision != null:
        _parkour_time = _parkour_duration
        velocity = Vector3.ZERO
        _set_movement_state(MovementState.IDLE)
        return
    if progress >= 1.0:
        global_position = _parkour_target
        velocity = Vector3.ZERO
        _coyote_remaining = coyote_time
        _set_movement_state(MovementState.LAND)
        _landing_state_time = 0.12

func _start_roll() -> void:
    var horizontal_velocity: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
    if horizontal_velocity.length_squared() > 0.16:
        _roll_direction = horizontal_velocity.normalized()
    else:
        _roll_direction = Vector3(-sin(_camera_yaw), 0.0, -cos(_camera_yaw))
    _roll_remaining = roll_duration
    _set_movement_state(MovementState.ROLL)
    velocity.y = 0.0

func _update_roll_motion(delta: float) -> void:
    _roll_remaining = maxf(0.0, _roll_remaining - delta)
    velocity.x = _roll_direction.x * roll_speed
    velocity.z = _roll_direction.z * roll_speed
    velocity.y = -_gravity * delta
    move_and_slide()
    if _roll_remaining <= 0.0 or is_on_wall():
        velocity.x *= 0.25
        velocity.z *= 0.25
        _set_movement_state(MovementState.LAND)
        _landing_state_time = 0.14

func _detect_landing(on_floor_before_move: bool) -> void:
    if not on_floor_before_move and is_on_floor():
        landing_impact = clampf(absf(_fall_speed) / 13.0, 0.0, 1.0)
        landed.emit(landing_impact)
        _fall_speed = 0.0
        _landing_state_time = 0.16
        _set_movement_state(MovementState.LAND)

func _update_landing_timer(delta: float) -> void:
    if _landing_state_time > 0.0:
        _landing_state_time = maxf(0.0, _landing_state_time - delta)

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
