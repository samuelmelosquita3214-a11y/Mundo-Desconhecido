extends CharacterBody3D
class_name ExplorationPlayer

signal movement_state_changed(previous_state: StringName, current_state: StringName)

const STATE_IDLE: StringName = &"idle"
const STATE_MOVE: StringName = &"move"
const STATE_SPRINT: StringName = &"sprint"
const STATE_JUMP_RISE: StringName = &"jump_rise"
const STATE_FALL: StringName = &"fall"
const STATE_LAND: StringName = &"land"
const STATE_STEP_UP: StringName = &"step_up"

@export_group("Movimentação")
@export var move_speed: float = 6.5
@export var sprint_multiplier: float = 1.45
@export var acceleration: float = 18.0
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.65
@export var rotation_speed: float = 12.0

@export_group("Salto")
@export var jump_velocity: float = 5.8
@export_range(3.0, 7.0, 0.1) var air_jump_velocity: float = 5.2
@export_range(0.0, 0.3, 0.01) var jump_buffer_seconds: float = 0.12
@export_range(0.0, 0.3, 0.01) var coyote_time_seconds: float = 0.10

@export_group("Câmera")
@export var mouse_sensitivity: float = 0.0025
@export var minimum_camera_pitch: float = -0.85
@export var maximum_camera_pitch: float = 0.45

@export_group("Animação")
@export_range(1.0, 30.0, 0.5) var animation_smoothing: float = 14.0
@export_range(0.0, 0.15, 0.005) var movement_bob_height: float = 0.055
@export_range(0.0, 0.2, 0.005) var landing_squash_amount: float = 0.14
@export_range(0.0, 0.5, 0.01) var landing_recovery_speed: float = 0.28

@export_group("Subida de obstáculos")
@export_range(0.2, 0.65, 0.05) var step_assist_height: float = 0.45
@export_range(1.0, 5.0, 0.1) var step_assist_velocity: float = 2.8
@export_range(0.1, 0.8, 0.05) var step_assist_cooldown: float = 0.35
@export_range(0.08, 0.3, 0.01) var step_probe_distance: float = 0.16

@onready var camera_pivot: Node3D = get_node_or_null("CameraPivot") as Node3D
@onready var visual: Node3D = get_node_or_null("Visual") as Node3D

var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
var _jump_buffer_remaining: float = 0.0
var _coyote_remaining: float = 0.0
var _air_jump_available: bool = false
var _ground_jump_performed: bool = false
var _movement_state: StringName = STATE_IDLE
var _animation_clock: float = 0.0
var _landing_strength: float = 0.0
var _visual_base_position: Vector3 = Vector3.ZERO
var _visual_base_scale: Vector3 = Vector3.ONE
var _visual_base_rotation: Vector3 = Vector3.ZERO
var _step_collision: KinematicCollision3D = KinematicCollision3D.new()
var _step_cooldown_remaining: float = 0.0
var _step_animation_remaining: float = 0.0
var _step_assist_count: int = 0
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

    if event is InputEventScreenDrag and camera_pivot != null:
        var touch_drag: InputEventScreenDrag = event as InputEventScreenDrag
        var viewport_width: float = get_viewport().get_visible_rect().size.x
        if touch_drag.position.x >= viewport_width * 0.42:
            _apply_camera_look(touch_drag.screen_relative)

    if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
    if visual != null:
        _visual_base_position = visual.position
        _visual_base_scale = visual.scale
        _visual_base_rotation = visual.rotation

func _physics_process(delta: float) -> void:
    var was_on_floor: bool = is_on_floor()
    var impact_velocity: float = velocity.y

    _step_cooldown_remaining = maxf(_step_cooldown_remaining - delta, 0.0)
    _update_jump_timers(delta)
    _apply_vertical_movement(delta)
    var movement_direction: Vector3 = _get_movement_direction()
    _apply_horizontal_movement(delta, movement_direction)
    _try_step_assist(movement_direction)
    move_and_slide()

    if not was_on_floor and is_on_floor() and impact_velocity < -1.5:
        _landing_strength = clampf(-impact_velocity / 12.0, 0.0, 1.0)

    _update_visual_animation(delta)

func _update_visual_animation(delta: float) -> void:
    _animation_clock += delta
    _step_animation_remaining = maxf(_step_animation_remaining - delta, 0.0)
    _landing_strength = move_toward(
        _landing_strength,
        0.0,
        delta / maxf(landing_recovery_speed, 0.01)
    )

    var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
    var grounded: bool = is_on_floor()
    var moving: bool = horizontal_speed > 0.2
    var sprinting: bool = moving and Input.is_action_pressed("sprint")

    if _landing_strength > 0.05:
        _set_movement_state(STATE_LAND)
    elif _step_animation_remaining > 0.0:
        _set_movement_state(STATE_STEP_UP)
    elif not grounded:
        _set_movement_state(STATE_JUMP_RISE if velocity.y > 0.0 else STATE_FALL)
    elif sprinting:
        _set_movement_state(STATE_SPRINT)
    elif moving:
        _set_movement_state(STATE_MOVE)
    else:
        _set_movement_state(STATE_IDLE)

    if visual == null:
        return

    var speed_ratio: float = clampf(
        horizontal_speed / maxf(move_speed * sprint_multiplier, 0.01),
        0.0,
        1.0
    )
    var bob: float = 0.0
    if grounded and moving:
        var bob_frequency: float = 11.0 if not sprinting else 15.0
        bob = sin(_animation_clock * bob_frequency) * movement_bob_height * speed_ratio
    elif grounded:
        bob = sin(_animation_clock * 2.0) * 0.008

    var target_position: Vector3 = _visual_base_position
    target_position.y += bob - _landing_strength * 0.10

    var squash: float = _landing_strength * landing_squash_amount
    var target_scale: Vector3 = _visual_base_scale * Vector3(
        1.0 + squash * 0.45,
        1.0 - squash,
        1.0 + squash * 0.45
    )

    var target_pitch: float = _visual_base_rotation.x
    if _step_animation_remaining > 0.0:
        target_pitch -= 0.16
    elif not grounded:
        target_pitch += -0.10 if velocity.y > 0.0 else 0.12
    elif _landing_strength > 0.05:
        target_pitch += 0.08

    var smoothing: float = 1.0 - exp(-animation_smoothing * delta)
    visual.position = visual.position.lerp(target_position, smoothing)
    visual.scale = visual.scale.lerp(target_scale, smoothing)
    visual.rotation.x = lerp_angle(visual.rotation.x, target_pitch, smoothing)
    visual.rotation.z = lerp_angle(
        visual.rotation.z,
        _visual_base_rotation.z,
        smoothing
    )

func _set_movement_state(next_state: StringName) -> void:
    if next_state == _movement_state:
        return
    var previous_state: StringName = _movement_state
    _movement_state = next_state
    movement_state_changed.emit(previous_state, next_state)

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
        _air_jump_available = true
        _ground_jump_performed = false
        if velocity.y < 0.0:
            velocity.y = -0.5
    else:
        _coyote_remaining = maxf(_coyote_remaining - delta, 0.0)

    if _jump_buffer_remaining > 0.0 and _coyote_remaining > 0.0:
        var jumped_from_floor: bool = is_on_floor()
        velocity.y = jump_velocity
        _jump_buffer_remaining = 0.0
        _coyote_remaining = 0.0
        _ground_jump_performed = jumped_from_floor
    elif (
        _jump_buffer_remaining > 0.0
        and _ground_jump_performed
        and _air_jump_available
        and not is_on_floor()
    ):
        velocity.y = air_jump_velocity
        _jump_buffer_remaining = 0.0
        _air_jump_available = false

func _apply_vertical_movement(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= _gravity * delta

func _get_movement_direction() -> Vector3:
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

    return (
        camera_right * input_vector.x
        + camera_forward * -input_vector.y
    ).normalized()

func _apply_horizontal_movement(delta: float, direction: Vector3) -> void:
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


func _try_step_assist(direction: Vector3) -> void:
    if (
        not is_on_floor()
        or _step_cooldown_remaining > 0.0
        or velocity.y > 0.05
        or direction.length_squared() < 0.25
        or Vector2(velocity.x, velocity.z).length() < 0.6
    ):
        return

    var horizontal_motion: Vector3 = direction * step_probe_distance
    var wall_collision: bool = test_move(
        global_transform,
        horizontal_motion,
        _step_collision
    )
    if not wall_collision:
        return
    if _step_collision.get_normal().dot(Vector3.UP) > 0.25:
        return

    var raised_transform: Transform3D = global_transform
    raised_transform.origin += Vector3.UP * step_assist_height
    if test_move(raised_transform, horizontal_motion):
        return

    var advanced_transform: Transform3D = raised_transform
    advanced_transform.origin += horizontal_motion
    var has_landing: bool = test_move(
        advanced_transform,
        Vector3.DOWN * (step_assist_height + 0.15),
        _step_collision
    )
    if not has_landing:
        return
    if _step_collision.get_normal().dot(Vector3.UP) < cos(floor_max_angle):
        return

    velocity.y = step_assist_velocity
    _step_cooldown_remaining = step_assist_cooldown
    _step_animation_remaining = 0.24
    _step_assist_count += 1

@export_range(0.0, 0.3, 0.01) var coyote_time_seconds: float = 0.10
@export_range(3.0, 7.0, 0.1) var air_jump_velocity: float = 5.2