extends CharacterBody3D
class_name ExplorationPlayer

signal movement_state_changed(previous_state: StringName, current_state: StringName)

enum MovementState {
    IDLE,
    RUN,
    SPRINT,
    JUMP,
    COYOTE_JUMP,
    FALL,
    SLIDE,
    VAULT,
    WALL_RUN,
    MANTLE,
    LANDING,
    BLOCKED,
    RAIL_RUN
}

@export var movement_config: PlayerMovementConfig

@onready var camera_pivot: Node3D = get_node_or_null("CameraPivot") as Node3D
@onready var camera: Camera3D = get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
@onready var visual: Node3D = get_node_or_null("Visual") as Node3D
@onready var collision_shape: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
@onready var traversal_detector: TraversalDetector = get_node_or_null("TraversalDetector") as TraversalDetector

var _state: MovementState = MovementState.IDLE
var _coyote_remaining: float = 0.0
var _jump_buffer_remaining: float = 0.0
var _slide_remaining: float = 0.0
var _wall_run_remaining: float = 0.0
var _wall_run_normal: Vector3 = Vector3.ZERO
var _wall_run_direction: Vector3 = Vector3.ZERO
var _wall_run_side: float = 1.0
var _standing_restore_pending: bool = false
var _landing_remaining: float = 0.0
var _jump_cut_applied: bool = false
var _slide_shape: CapsuleShape3D
var _standing_shape: Shape3D
var _standing_collision_position: Vector3
var _visual_base_position: Vector3
var _visual_base_scale: Vector3
var _visual_base_rotation: Vector3
var _camera_base_fov: float = 75.0
var _visual_clock: float = 0.0
var _last_floor_velocity: Vector3 = Vector3.ZERO
var _desired_visual_yaw: float = 0.0
var _pending_camera_look: Vector2 = Vector2.ZERO
var _traversal_start: Vector3 = Vector3.ZERO
var _traversal_control: Vector3 = Vector3.ZERO
var _traversal_target: Vector3 = Vector3.ZERO
var _traversal_elapsed: float = 0.0
var _traversal_duration: float = 0.0
var _rail_direction: Vector3 = Vector3.ZERO
var _active_rail: Node3D
var _rail_remaining: float = 0.0
var _rail_grace_remaining: float = 0.0
var _jump_button_was_down: bool = false
var _slide_button_was_down: bool = false
var _parkour_button_was_down: bool = false
var _jump_just_pressed: bool = false
var _slide_just_pressed: bool = false
var _parkour_just_pressed: bool = false


func _ready() -> void:
    if movement_config == null:
        movement_config = PlayerMovementConfig.new()
    if camera != null:
        _camera_base_fov = camera.fov
    if visual != null:
        visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
        _visual_base_position = visual.position
        _visual_base_scale = visual.scale
        _visual_base_rotation = visual.rotation
    if collision_shape != null:
        _standing_shape = collision_shape.shape
        _standing_collision_position = collision_shape.position
        if _standing_shape is CapsuleShape3D:
            _slide_shape = (_standing_shape as CapsuleShape3D).duplicate() as CapsuleShape3D
            _slide_shape.height = maxf(
                (_standing_shape as CapsuleShape3D).radius * 2.0,
                (_standing_shape as CapsuleShape3D).height * 0.58
            )
    if traversal_detector != null:
        traversal_detector.movement_config = movement_config
    _ensure_input_actions()


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and not OS.has_feature("mobile"):
        var mouse_button: InputEventMouseButton = event as InputEventMouseButton
        if mouse_button.button_index == MOUSE_BUTTON_LEFT and mouse_button.pressed:
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

    if event is InputEventMouseMotion and camera_pivot != null:
        if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
            var motion: InputEventMouseMotion = event as InputEventMouseMotion
            _pending_camera_look += motion.screen_relative

    if event is InputEventScreenDrag and camera_pivot != null:
        var touch_drag: InputEventScreenDrag = event as InputEventScreenDrag
        var viewport_width: float = get_viewport().get_visible_rect().size.x
        if touch_drag.position.x >= viewport_width * 0.43:
            _pending_camera_look += touch_drag.screen_relative

    if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
    _apply_pending_camera_look()
    var was_on_floor: bool = is_on_floor()
    _update_input_timers(delta)
    if _standing_restore_pending:
        _restore_standing_collision()

    if _state == MovementState.VAULT or _state == MovementState.MANTLE:
        _physics_traversal(delta)
        return
    if _state == MovementState.RAIL_RUN:
        _physics_rail_run(delta)
        return

    _update_state_logic(delta)
    _apply_vertical_physics(delta)
    _apply_horizontal_physics(delta)
    move_and_slide()
    if _standing_restore_pending:
        _restore_standing_collision()

    if not was_on_floor and is_on_floor():
        _landing_remaining = 0.16
        _set_state(MovementState.LANDING)
        _restore_standing_collision()
    elif was_on_floor and not is_on_floor() and velocity.y <= 0.0:
        _coyote_remaining = movement_config.coyote_time
        var horizontal_velocity: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
        if _last_floor_velocity.length_squared() > 0.01:
            var inherited: Vector3 = _last_floor_velocity.slide(Vector3.UP)
            if horizontal_velocity.length() < inherited.length():
                horizontal_velocity = horizontal_velocity.lerp(inherited, 0.2)
                velocity.x = horizontal_velocity.x
                velocity.z = horizontal_velocity.z

    if was_on_floor and is_on_floor():
        _last_floor_velocity = Vector3(velocity.x, 0.0, velocity.z)


func _process(delta: float) -> void:
    _update_visuals(delta)


func _update_input_timers(delta: float) -> void:
    var jump_down: bool = Input.is_action_pressed("jump")
    var slide_down: bool = Input.is_action_pressed("slide")
    var parkour_down: bool = Input.is_action_pressed("parkour")
    _jump_just_pressed = jump_down and not _jump_button_was_down
    _slide_just_pressed = slide_down and not _slide_button_was_down
    _parkour_just_pressed = parkour_down and not _parkour_button_was_down
    _jump_button_was_down = jump_down
    _slide_button_was_down = slide_down
    _parkour_button_was_down = parkour_down

    if _jump_just_pressed:
        _jump_buffer_remaining = movement_config.jump_buffer_time
    else:
        _jump_buffer_remaining = maxf(_jump_buffer_remaining - delta, 0.0)

    if is_on_floor():
        _coyote_remaining = movement_config.coyote_time
    else:
        _coyote_remaining = maxf(_coyote_remaining - delta, 0.0)

    _slide_remaining = maxf(_slide_remaining - delta, 0.0)
    _wall_run_remaining = maxf(_wall_run_remaining - delta, 0.0)
    _landing_remaining = maxf(_landing_remaining - delta, 0.0)


func _update_state_logic(_delta: float) -> void:
    if _state == MovementState.WALL_RUN:
        if _jump_just_pressed:
            velocity = (
                _wall_run_normal * 3.0
                + Vector3.UP * movement_config.jump_velocity * 0.85
                + _wall_run_direction * movement_config.run_speed * 0.35
            )
            _wall_run_remaining = 0.0
            _jump_buffer_remaining = 0.0
            _jump_cut_applied = false
            _set_state(MovementState.JUMP)
            return
        var wall_data: Dictionary = (
            traversal_detector.get_wall_on_side(_wall_run_side)
            if traversal_detector != null
            else {}
        )
        if _wall_run_remaining <= 0.0 or wall_data.is_empty():
            _wall_run_remaining = 0.0
            _set_state(MovementState.FALL)
            return
        _wall_run_normal = Vector3(wall_data.get("normal", _wall_run_normal)).normalized()
        var preferred_direction: Vector3 = _get_movement_direction()
        _wall_run_direction = _get_wall_run_tangent(_wall_run_normal, preferred_direction)
        return

    if _jump_buffer_remaining > 0.0 and (is_on_floor() or _coyote_remaining > 0.0):
        var used_coyote: bool = not is_on_floor()
        velocity.y = movement_config.jump_velocity
        _jump_buffer_remaining = 0.0
        _coyote_remaining = 0.0
        _jump_cut_applied = false
        _set_state(
            MovementState.COYOTE_JUMP if used_coyote else MovementState.JUMP
        )
        return

    if _landing_remaining > 0.0 and is_on_floor():
        _set_state(MovementState.LANDING)
        return

    if _slide_just_pressed and is_on_floor():
        var current_speed: float = Vector2(velocity.x, velocity.z).length()
        if current_speed >= movement_config.run_speed * 0.55:
            _begin_slide(_get_movement_direction())
            return

    if _parkour_just_pressed and traversal_detector != null:
        var direction: Vector3 = _get_movement_direction()
        if direction.length_squared() < 0.001:
            direction = _get_camera_forward()
        var rail_candidate: Dictionary = traversal_detector.find_rail(direction)
        if not rail_candidate.is_empty() and is_on_floor():
            _begin_rail_run(rail_candidate, direction)
            return
        var candidate: Dictionary = traversal_detector.get_traversal_candidate(direction)
        var obstacle_type: int = int(candidate.get("type", TraversalDetector.ObstacleType.NONE))
        if obstacle_type == TraversalDetector.ObstacleType.MANTLE:
            _begin_traversal(
                MovementState.MANTLE,
                Vector3(candidate.get("target", global_position)),
                float(candidate.get("duration", movement_config.traversal_duration)),
                float(candidate.get("height", 0.0))
            )
            return
        if obstacle_type == TraversalDetector.ObstacleType.VAULT:
            _begin_traversal(
                MovementState.VAULT,
                Vector3(candidate.get("target", global_position)),
                float(candidate.get("duration", movement_config.traversal_duration)),
                float(candidate.get("height", 0.0))
            )
            return
        if obstacle_type == TraversalDetector.ObstacleType.SLIDE and is_on_floor():
            _begin_slide(direction)
            return
        if obstacle_type == TraversalDetector.ObstacleType.BLOCKED:
            _set_state(MovementState.BLOCKED)
            return

    if (
        not is_on_floor()
        and Input.is_action_pressed("sprint")
        and traversal_detector != null
        and _wall_run_remaining <= 0.0
    ):
        var movement_direction: Vector3 = _get_movement_direction()
        if movement_direction.length_squared() < 0.001:
            movement_direction = Vector3(velocity.x, 0.0, velocity.z).normalized()
        if movement_direction.length_squared() < 0.001:
            movement_direction = _get_camera_forward()
        var right_wall: Dictionary = traversal_detector.get_wall_on_side(1.0)
        var left_wall: Dictionary = traversal_detector.get_wall_on_side(-1.0)
        var selected_wall: Dictionary = {}
        var selected_side: float = 1.0
        if not right_wall.is_empty():
            selected_wall = right_wall
        elif not left_wall.is_empty():
            selected_wall = left_wall
            selected_side = -1.0
        if not selected_wall.is_empty():
            _begin_wall_run(selected_wall, selected_side, movement_direction)
            return

    if _state == MovementState.SLIDE:
        if _slide_remaining <= 0.0 or not is_on_floor():
            if not _restore_standing_collision():
                return
        else:
            return

    if not is_on_floor():
        _set_state(MovementState.JUMP if velocity.y > 0.0 else MovementState.FALL)
        return

    var input_vector: Vector2 = Input.get_vector(
        "move_left", "move_right", "move_forward", "move_back"
    )
    if input_vector.length_squared() < 0.001:
        _set_state(MovementState.IDLE)
    elif Input.is_action_pressed("sprint"):
        _set_state(MovementState.SPRINT)
    else:
        _set_state(MovementState.RUN)


func _get_camera_forward() -> Vector3:
    var basis: Basis = camera_pivot.global_basis if camera_pivot != null else global_basis
    var forward: Vector3 = -basis.z
    forward.y = 0.0
    return forward.normalized()


func _get_wall_run_tangent(wall_normal: Vector3, preferred_direction: Vector3) -> Vector3:
    var tangent: Vector3 = wall_normal.cross(Vector3.UP).normalized()
    if tangent.length_squared() < 0.001:
        return Vector3.ZERO
    if tangent.dot(preferred_direction) < 0.0:
        tangent = -tangent
    return tangent


func _begin_wall_run(wall_data: Dictionary, side: float, preferred_direction: Vector3) -> void:
    _wall_run_normal = Vector3(wall_data.get("normal", Vector3.ZERO)).normalized()
    _wall_run_direction = _get_wall_run_tangent(_wall_run_normal, preferred_direction)
    if _wall_run_normal.length_squared() < 0.5 or _wall_run_direction.length_squared() < 0.5:
        return
    _wall_run_side = side
    _wall_run_remaining = movement_config.wall_run_duration
    velocity.y = maxf(velocity.y, -0.5)
    _set_state(MovementState.WALL_RUN)


func _apply_vertical_physics(delta: float) -> void:
    if not is_on_floor():
        var gravity_scale: float = 0.28 if _state == MovementState.WALL_RUN else 1.0
        velocity.y -= movement_config.gravity * gravity_scale * delta

    if (
        velocity.y > 0.0
        and not Input.is_action_pressed("jump")
        and not _jump_cut_applied
    ):
        velocity.y *= movement_config.jump_release_multiplier
        _jump_cut_applied = true

    if is_on_floor() and velocity.y < 0.0:
        velocity.y = -0.5


func _apply_horizontal_physics(delta: float) -> void:
    var direction: Vector3 = _get_movement_direction()
    var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)

    if _state == MovementState.WALL_RUN:
        var wall_speed: float = maxf(horizontal.length(), movement_config.run_speed)
        horizontal = _wall_run_direction * wall_speed - _wall_run_normal * 0.8
    elif _state == MovementState.SLIDE:
        horizontal = horizontal.move_toward(
            Vector3.ZERO,
            movement_config.slide_friction * delta
        )
    elif _state == MovementState.VAULT or _state == MovementState.MANTLE:
        var traversal_speed: float = movement_config.sprint_speed
        if direction.length_squared() > 0.001:
            horizontal = direction * traversal_speed
    elif direction.length_squared() > 0.001:
        var target_speed: float = (
            movement_config.sprint_speed
            if Input.is_action_pressed("sprint")
            else movement_config.run_speed
        )
        var target_velocity: Vector3 = direction * target_speed
        var acceleration_value: float = (
            movement_config.ground_acceleration
            if is_on_floor()
            else movement_config.air_acceleration * movement_config.air_control
        )
        horizontal = horizontal.move_toward(
            target_velocity,
            acceleration_value * delta
        )
    elif is_on_floor():
        horizontal = horizontal.move_toward(
            Vector3.ZERO,
            movement_config.ground_friction * delta
        )

    velocity.x = horizontal.x
    velocity.z = horizontal.z

    if direction.length_squared() > 0.001:
        _desired_visual_yaw = atan2(-direction.x, -direction.z)


func _get_movement_direction() -> Vector3:
    var input_vector: Vector2 = Input.get_vector(
        "move_left", "move_right", "move_forward", "move_back"
    )
    var movement_basis: Basis = camera_pivot.global_basis if camera_pivot != null else global_basis
    var camera_right: Vector3 = movement_basis.x
    var camera_forward: Vector3 = -movement_basis.z
    camera_right.y = 0.0
    camera_forward.y = 0.0
    camera_right = camera_right.normalized()
    camera_forward = camera_forward.normalized()
    return (camera_right * input_vector.x - camera_forward * input_vector.y).normalized()


func _begin_slide(input_direction: Vector3 = Vector3.ZERO) -> void:
    _slide_remaining = movement_config.slide_duration
    var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
    if horizontal.length() < movement_config.slide_entry_speed:
        var slide_direction: Vector3 = horizontal.normalized()
        if slide_direction.length_squared() < 0.001:
            slide_direction = Vector3(input_direction.x, 0.0, input_direction.z).normalized()
        if slide_direction.length_squared() < 0.001:
            slide_direction = -global_basis.z
            slide_direction.y = 0.0
            slide_direction = slide_direction.normalized()
        horizontal = slide_direction * movement_config.slide_entry_speed
    velocity.x = horizontal.x
    velocity.z = horizontal.z
    _apply_slide_collision()
    _set_state(MovementState.SLIDE)


func _begin_traversal(
    next_state: MovementState,
    target_position: Vector3,
    duration: float,
    obstacle_height: float
) -> void:
    _traversal_start = global_position
    _traversal_target = target_position
    _traversal_duration = maxf(duration, 0.1)
    _traversal_elapsed = 0.0
    var base_arc_height: float = 0.8 if next_state == MovementState.VAULT else 1.25
    var player_half_height: float = 0.9
    if collision_shape != null and collision_shape.shape is CapsuleShape3D:
        player_half_height = (collision_shape.shape as CapsuleShape3D).height * 0.5
    var foot_height: float = (
        collision_shape.global_position.y - player_half_height
        if collision_shape != null
        else global_position.y - player_half_height
    )
    var required_clearance_y: float = (
        foot_height + obstacle_height + player_half_height + 0.12
    )
    var quarter_base_y: float = minf(
        lerpf(_traversal_start.y, _traversal_target.y, 0.25),
        lerpf(_traversal_start.y, _traversal_target.y, 0.75)
    )
    var arc_height: float = maxf(
        base_arc_height,
        (required_clearance_y - quarter_base_y) / 0.375
    )
    _traversal_control = (
        (_traversal_start + _traversal_target) * 0.5
        + Vector3.UP * arc_height
    )
    if (
        traversal_detector == null
        or not traversal_detector.is_traversal_path_clear(
            _traversal_start,
            _traversal_control,
            _traversal_target
        )
    ):
        _set_state(MovementState.BLOCKED)
        return
    velocity = Vector3.ZERO
    _set_state(next_state)


func _physics_traversal(delta: float) -> void:
    _traversal_elapsed = minf(_traversal_elapsed + delta, _traversal_duration)
    var weight: float = _traversal_elapsed / _traversal_duration
    var inverse_weight: float = 1.0 - weight
    var desired_position: Vector3 = (
        _traversal_start * inverse_weight * inverse_weight
        + _traversal_control * 2.0 * inverse_weight * weight
        + _traversal_target * weight * weight
    )
    var motion: Vector3 = desired_position - global_position
    var collision: KinematicCollision3D = move_and_collide(motion)
    if collision != null:
        velocity = motion / maxf(delta, 0.001)
        _set_state(MovementState.FALL)
        return
    if weight >= 1.0:
        velocity = (_traversal_target - _traversal_start) / _traversal_duration
        velocity.y = 0.0
        _landing_remaining = 0.16
        _set_state(MovementState.LANDING)


func _begin_rail_run(candidate: Dictionary, input_direction: Vector3) -> void:
    _active_rail = candidate.get("rail") as Node3D
    if _active_rail == null:
        _set_state(MovementState.BLOCKED)
        return
    _rail_direction = Vector3(candidate.get("tangent", input_direction))
    if _rail_direction.length_squared() < 0.001:
        _rail_direction = input_direction
    if _rail_direction.dot(input_direction) < 0.0:
        _rail_direction = -_rail_direction
    _rail_direction.y = 0.0
    _rail_direction = _rail_direction.normalized()
    _rail_remaining = 2.5
    _rail_grace_remaining = 0.3
    var current_speed: float = Vector2(velocity.x, velocity.z).length()
    var rail_speed: float = maxf(current_speed, movement_config.sprint_speed * 0.8)
    velocity = _rail_direction * rail_speed
    velocity.y = 0.0
    _set_state(MovementState.RAIL_RUN)


func _physics_rail_run(delta: float) -> void:
    _rail_remaining = maxf(_rail_remaining - delta, 0.0)
    _rail_grace_remaining = maxf(_rail_grace_remaining - delta, 0.0)
    var lost_rail: bool = (
        traversal_detector == null
        or not is_instance_valid(_active_rail)
        or (
            _rail_grace_remaining <= 0.0
            and not traversal_detector.is_over_rail(_active_rail)
        )
    )
    if _rail_remaining <= 0.0 or lost_rail or _jump_just_pressed:
        velocity.y = movement_config.jump_velocity * 0.55 if _jump_just_pressed else -1.0
        if _jump_just_pressed:
            _jump_buffer_remaining = 0.0
            _jump_cut_applied = false
        _active_rail = null
        _set_state(MovementState.FALL)
        return
    var rail_speed: float = maxf(Vector2(velocity.x, velocity.z).length(), movement_config.run_speed)
    velocity = _rail_direction * rail_speed
    velocity.y = 0.0
    move_and_slide()
    if is_on_wall():
        velocity.y = -1.0
        _active_rail = null
        _set_state(MovementState.FALL)


func _apply_slide_collision() -> void:
    if collision_shape == null or _slide_shape == null:
        return
    _standing_restore_pending = false
    collision_shape.shape = _slide_shape
    if _standing_shape is CapsuleShape3D:
        var standing_capsule: CapsuleShape3D = _standing_shape as CapsuleShape3D
        collision_shape.position.y = (
            _standing_collision_position.y
            - (standing_capsule.height - _slide_shape.height) * 0.5
        )


func _restore_standing_collision() -> bool:
    if collision_shape == null or _standing_shape == null:
        return false
    if collision_shape.shape == _standing_shape:
        _standing_restore_pending = false
        if _state == MovementState.SLIDE:
            _set_state(
                MovementState.RUN
                if Vector2(velocity.x, velocity.z).length() > 0.2
                else MovementState.IDLE
            )
        return true
    if not _can_restore_standing_collision():
        _standing_restore_pending = true
        return false
    collision_shape.shape = _standing_shape
    collision_shape.position = _standing_collision_position
    _standing_restore_pending = false
    if _state == MovementState.SLIDE:
        _set_state(
            MovementState.RUN
            if Vector2(velocity.x, velocity.z).length() > 0.2
            else MovementState.IDLE
        )
    return true

func _can_restore_standing_collision() -> bool:
    if collision_shape == null or _standing_shape == null:
        return false
    var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
    var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
    query.shape = _standing_shape
    query.transform = global_transform * Transform3D(Basis.IDENTITY, _standing_collision_position)
    query.collision_mask = collision_mask
    query.exclude = [get_rid()]
    return space_state.intersect_shape(query, 8).is_empty()


func _apply_pending_camera_look() -> void:
    if camera_pivot == null or _pending_camera_look.length_squared() < 0.001:
        return
    camera_pivot.rotate_y(-_pending_camera_look.x * movement_config.mouse_sensitivity)
    camera_pivot.rotation.x = clampf(
        camera_pivot.rotation.x - _pending_camera_look.y * movement_config.mouse_sensitivity,
        -0.85,
        0.45
    )
    _pending_camera_look = Vector2.ZERO


func _update_visuals(delta: float) -> void:
    _visual_clock += delta
    if camera != null:
        var target_fov: float = _camera_base_fov
        if _state == MovementState.SPRINT:
            target_fov += movement_config.sprint_fov_add
        var camera_alpha: float = 1.0 - exp(-8.0 * delta)
        camera.fov = lerpf(camera.fov, target_fov, camera_alpha)

    if visual == null:
        return
    var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
    var bob: float = 0.0
    if is_on_floor() and horizontal_speed > 0.25:
        bob = sin(_visual_clock * 12.0) * 0.035
    var target_position: Vector3 = _visual_base_position
    target_position.y += bob
    var smoothing: float = 1.0 - exp(-movement_config.visual_smoothing * delta)
    var rotation_smoothing: float = 1.0 - exp(-movement_config.rotation_speed * delta)
    visual.position = visual.position.lerp(target_position, smoothing)
    visual.scale = visual.scale.lerp(_visual_base_scale, smoothing)
    visual.rotation.x = lerp_angle(
        visual.rotation.x,
        _visual_base_rotation.x,
        smoothing
    )
    visual.rotation.y = lerp_angle(
        visual.rotation.y,
        _desired_visual_yaw,
        rotation_smoothing
    )


func _set_state(next_state: MovementState) -> void:
    if _state == next_state:
        return
    var previous_name: StringName = _state_name(_state)
    _state = next_state
    movement_state_changed.emit(previous_name, _state_name(_state))


func _state_name(state: MovementState) -> StringName:
    match state:
        MovementState.IDLE:
            return &"idle"
        MovementState.RUN:
            return &"run"
        MovementState.SPRINT:
            return &"sprint"
        MovementState.JUMP:
            return &"jump"
        MovementState.COYOTE_JUMP:
            return &"coyote_jump"
        MovementState.FALL:
            return &"fall"
        MovementState.SLIDE:
            return &"slide"
        MovementState.VAULT:
            return &"vault"
        MovementState.WALL_RUN:
            return &"wall_run"
        MovementState.MANTLE:
            return &"mantle"
        MovementState.LANDING:
            return &"landing"
        MovementState.BLOCKED:
            return &"blocked"
        MovementState.RAIL_RUN:
            return &"rail_run"
        _:
            return &"unknown"


func _ensure_input_actions() -> void:
    _add_key_action(&"move_forward", KEY_W)
    _add_key_action(&"move_back", KEY_S)
    _add_key_action(&"move_left", KEY_A)
    _add_key_action(&"move_right", KEY_D)
    _add_key_action(&"jump", KEY_SPACE)
    _add_key_action(&"sprint", KEY_SHIFT)
    _add_key_action(&"slide", KEY_CTRL)
    _add_key_action(&"parkour", KEY_E)


func _add_key_action(action_name: StringName, keycode: Key) -> void:
    if not InputMap.has_action(action_name):
        InputMap.add_action(action_name)
    InputMap.action_set_deadzone(action_name, 0.08)
    for existing_event: InputEvent in InputMap.action_get_events(action_name):
        if existing_event is InputEventKey:
            var existing_key: InputEventKey = existing_event as InputEventKey
            if existing_key.physical_keycode == keycode:
                return
    var event: InputEventKey = InputEventKey.new()
    event.physical_keycode = keycode
    InputMap.action_add_event(action_name, event)
