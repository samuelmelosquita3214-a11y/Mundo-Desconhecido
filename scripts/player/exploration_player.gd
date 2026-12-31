extends CharacterBody3D
class_name ExplorationPlayer

signal movement_state_changed(previous_state: StringName, current_state: StringName)

enum MovementState {
    IDLE,
    WALK,
    RUN,
    SPRINT,
    JUMP,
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
@onready var camera: Camera3D = get_node_or_null("CameraPivot/Camera3D") as Camera3D
@onready var first_person_interactor: FirstPersonInteractor = get_node_or_null("CameraPivot/Camera3D/FirstPersonInteractor") as FirstPersonInteractor
@onready var visual: SkeletalParkourRig = get_node_or_null("Visual") as SkeletalParkourRig
@onready var collision_shape: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
@onready var traversal_detector: TraversalDetector = get_node_or_null("TraversalDetector") as TraversalDetector
@onready var mobile_controls: MobileParkourControls = get_node_or_null("../MobileControls/Overlay") as MobileParkourControls

var _state: MovementState = MovementState.IDLE
var _slide_remaining: float = 0.0
var _slide_direction: Vector3 = Vector3.ZERO
var _slide_acceleration_remaining: float = 0.0
var _auto_parkour_probe_remaining: float = 0.0
var _auto_parkour_cooldown: float = 0.0
var _wall_run_remaining: float = 0.0
var _landing_remaining: float = 0.0
var _blocked_remaining: float = 0.0
var _slide_shape: CapsuleShape3D
var _standing_shape: Shape3D
var _standing_collision_position: Vector3
var _visual_base_position: Vector3
var _visual_base_scale: Vector3
var _visual_base_rotation: Vector3
var _camera_base_fov: float = 75.0
var _camera_base_position: Vector3 = Vector3.ZERO
var _camera_bob_time: float = 0.0
var _camera_landing_kick: float = 0.0
var _camera_speed_ratio: float = 0.0
var _interaction_hint: String = ""
var _interaction_refresh_remaining: float = 0.0
var _last_floor_velocity: Vector3 = Vector3.ZERO
var _desired_visual_yaw: float = 0.0
var _pending_camera_look: Vector2 = Vector2.ZERO
var _traversal_start: Vector3 = Vector3.ZERO
var _traversal_control: Vector3 = Vector3.ZERO
var _traversal_target: Vector3 = Vector3.ZERO
var _traversal_elapsed: float = 0.0
var _traversal_duration: float = 0.0
var _mantle_hang_position: Vector3 = Vector3.ZERO
var _mantle_pull_position: Vector3 = Vector3.ZERO
var _mantle_contact_point: Vector3 = Vector3.ZERO
var _mantle_surface_normal: Vector3 = Vector3.ZERO
var _mantle_hand_support_active: bool = false
var _queued_parkour_scan: bool = false
var _rail_direction: Vector3 = Vector3.ZERO
var _wall_run_direction: Vector3 = Vector3.ZERO
var _wall_run_normal: Vector3 = Vector3.ZERO
var _active_rail: Node3D
var _rail_remaining: float = 0.0
var _rail_grace_remaining: float = 0.0
var _rail_transition_start_y: float = 0.0
var _rail_transition_target_y: float = 0.0
var _rail_transition_elapsed: float = 0.0
var _rail_transition_duration: float = 0.28
var _slide_button_was_down: bool = false
var _slide_just_pressed: bool = false
var _jump_buffer_remaining: float = 0.0
var _coyote_remaining: float = 0.0
var _spawn_position: Vector3 = Vector3.ZERO


func _ready() -> void:
    if movement_config == null:
        movement_config = PlayerMovementConfig.new()
    if traversal_detector != null:
        traversal_detector.configure(movement_config)
    if camera != null:
        _camera_base_fov = camera.fov
        _camera_base_position = camera.position
    if visual != null:
        visual.visible = false
        visual.process_mode = Node.PROCESS_MODE_DISABLED
    if visual != null:
        visual.walk_speed = movement_config.walk_speed
        visual.run_speed = movement_config.run_speed
        visual.sprint_speed = movement_config.sprint_speed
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
    _spawn_position = global_position
    _ensure_input_actions()
    _connect_mobile_controls()


func _connect_mobile_controls() -> void:
    if mobile_controls == null:
        push_warning("ExplorationPlayer: controles mobile não encontrados em ../MobileControls/Overlay.")
        return
    if not mobile_controls.action_button_changed.is_connected(_on_mobile_action_button_changed):
        mobile_controls.action_button_changed.connect(_on_mobile_action_button_changed)
    if not mobile_controls.movement_vector_changed.is_connected(_on_mobile_movement_vector_changed):
        mobile_controls.movement_vector_changed.connect(_on_mobile_movement_vector_changed)
    print("ExplorationPlayer: controles touchscreen conectados.")


func _on_mobile_action_button_changed(action: StringName, pressed: bool) -> void:
    if action == &"interact":
        if pressed and first_person_interactor != null:
            first_person_interactor.try_interact()
        return
    if action == &"reset_test":
        if pressed:
            reset_test_position()
        return
    if not InputMap.has_action(action):
        push_warning("ExplorationPlayer: ação mobile inexistente no InputMap: %s" % action)
        return
    if pressed:
        Input.action_press(action)
    else:
        Input.action_release(action)


func _on_mobile_movement_vector_changed(direction: Vector2) -> void:
    _set_mobile_axis(&"move_left", maxf(-direction.x, 0.0))
    _set_mobile_axis(&"move_right", maxf(direction.x, 0.0))
    _set_mobile_axis(&"move_forward", maxf(-direction.y, 0.0))
    _set_mobile_axis(&"move_back", maxf(direction.y, 0.0))


func _set_mobile_axis(action: StringName, strength: float) -> void:
    if not InputMap.has_action(action):
        push_warning("ExplorationPlayer: eixo mobile não registrado: %s" % action)
        return
    if strength > 0.08:
        Input.action_press(action, strength)
    else:
        Input.action_release(action)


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

    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_ESCAPE:
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        elif event.keycode == KEY_R:
            reset_test_position()


func _physics_process(delta: float) -> void:
    _apply_pending_camera_look()
    var was_on_floor: bool = is_on_floor()
    _update_input_timers(delta)

    if _state == MovementState.VAULT or _state == MovementState.MANTLE:
        _physics_traversal(delta)
        return
    if _state == MovementState.RAIL_RUN:
        _physics_rail_run(delta)
        return

    _update_state_logic(delta)
    if _state == MovementState.VAULT or _state == MovementState.MANTLE:
        _physics_traversal(delta)
        return
    _apply_vertical_physics(delta)
    _apply_horizontal_physics(delta)
    move_and_slide()

    if not was_on_floor and is_on_floor():
        _camera_landing_kick = 0.12
        _landing_remaining = movement_config.landing_recovery_duration
        # Sempre refaz a sondagem no primeiro quadro após aterrissar.
        # Isso cobre também o caso em que o próximo objeto só entrou no alcance
        # durante os últimos quadros do salto.
        _auto_parkour_probe_remaining = 0.0
        _queued_parkour_scan = false
        _set_state(MovementState.LANDING)
        _restore_standing_collision()
    elif was_on_floor and not is_on_floor() and velocity.y <= 0.0:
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
    var slide_down: bool = Input.is_action_pressed("slide")
    _slide_just_pressed = slide_down and not _slide_button_was_down
    _slide_button_was_down = slide_down
    _slide_acceleration_remaining = maxf(_slide_acceleration_remaining - delta, 0.0)
    _auto_parkour_probe_remaining = maxf(_auto_parkour_probe_remaining - delta, 0.0)
    _auto_parkour_cooldown = maxf(_auto_parkour_cooldown - delta, 0.0)

    _slide_remaining = maxf(_slide_remaining - delta, 0.0)
    _wall_run_remaining = maxf(_wall_run_remaining - delta, 0.0)
    if Input.is_action_just_pressed(&"jump"):
        _jump_buffer_remaining = movement_config.jump_buffer_time
    else:
        _jump_buffer_remaining = maxf(_jump_buffer_remaining - delta, 0.0)
    if is_on_floor():
        _coyote_remaining = movement_config.coyote_time
    else:
        _coyote_remaining = maxf(_coyote_remaining - delta, 0.0)
    _landing_remaining = maxf(_landing_remaining - delta, 0.0)
    _blocked_remaining = maxf(_blocked_remaining - delta, 0.0)
    _camera_landing_kick = maxf(_camera_landing_kick - delta * 0.8, 0.0)
    _interaction_refresh_remaining = maxf(_interaction_refresh_remaining - delta, 0.0)
    if _interaction_refresh_remaining <= 0.0:
        _interaction_refresh_remaining = 0.12
        if first_person_interactor != null:
            _interaction_hint = first_person_interactor.get_prompt_text()
        else:
            _interaction_hint = ""


func _update_state_logic(_delta: float) -> void:
    if _state == MovementState.WALL_RUN and _jump_buffer_remaining > 0.0:
        var wall_jump_velocity: Vector3 = (
            _wall_run_normal * movement_config.wall_jump_push
            + _wall_run_direction * movement_config.run_speed * 0.55
        )
        wall_jump_velocity.y = 0.0
        velocity.x = wall_jump_velocity.x
        velocity.z = wall_jump_velocity.z
        velocity.y = movement_config.jump_velocity
        _wall_run_remaining = 0.0
        _jump_buffer_remaining = 0.0
        _auto_parkour_cooldown = 0.18
        _set_state(MovementState.JUMP)
        return

    # A detecção vem antes da recuperação de aterrissagem: se o jogador pousar
    # correndo diante de outro obstáculo, o próximo parkour não fica bloqueado
    # pela animação de recuperação.
    if _try_automatic_parkour():
        return

    if is_on_floor() and _jump_buffer_remaining > 0.0:
        if _state == MovementState.SLIDE and collision_shape != null:
            _restore_standing_collision()
            if collision_shape.shape == _slide_shape:
                return
        velocity.y = movement_config.jump_velocity
        _jump_buffer_remaining = 0.0
        _coyote_remaining = 0.0
        _landing_remaining = 0.0
        _set_state(MovementState.JUMP)
        return

    if _landing_remaining > 0.0 and is_on_floor():
        _set_state(MovementState.LANDING)
        return

    if _blocked_remaining > 0.0 and is_on_floor():
        _set_state(MovementState.BLOCKED)
        return

    if _slide_just_pressed and is_on_floor():
        _begin_slide(_get_movement_direction())
        return

    if _state == MovementState.SLIDE:
        if _slide_remaining <= 0.0 or not is_on_floor():
            _restore_standing_collision()
            if collision_shape != null and collision_shape.shape == _slide_shape:
                return
        else:
            return

    if _state == MovementState.WALL_RUN and _wall_run_remaining > 0.0:
        if (
            traversal_detector == null
            or _get_movement_direction().length_squared() < 0.16
            or _get_movement_direction().dot(_wall_run_direction) < 0.35
            or not traversal_detector.is_wall_close(_wall_run_normal)
        ):
            _wall_run_remaining = 0.0
            _set_state(MovementState.FALL)
        else:
            return

    if not is_on_floor():
        if _jump_buffer_remaining > 0.0 and _coyote_remaining > 0.0:
            velocity.y = movement_config.jump_velocity
            _jump_buffer_remaining = 0.0
            _coyote_remaining = 0.0
            _set_state(MovementState.JUMP)
            return
        _set_state(MovementState.JUMP if velocity.y > 0.0 else MovementState.FALL)
        return

    var input_strength: float = _get_movement_input_strength()
    if input_strength < 0.01:
        _set_state(MovementState.IDLE)
    elif _is_sprinting():
        _set_state(MovementState.SPRINT)
    elif _is_walking() or input_strength < 0.55:
        _set_state(MovementState.WALK)
    else:
        _set_state(MovementState.RUN)


func _try_automatic_parkour() -> bool:
    if (
        traversal_detector == null
        or _state == MovementState.SLIDE
        or _auto_parkour_cooldown > 0.0
        or _auto_parkour_probe_remaining > 0.0
    ):
        return false

    var direction: Vector3 = _get_movement_direction()
    var horizontal_velocity: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
    var horizontal_speed: float = horizontal_velocity.length()
    # Após um salto ou uma curva, usa o embalo real se o analógico estiver neutro.
    if direction.length_squared() < 0.16 and horizontal_speed > 0.5:
        direction = horizontal_velocity.normalized()
    if direction.length_squared() < 0.16:
        return false

    if horizontal_speed < movement_config.auto_parkour_min_speed:
        return false

    var probe_interval: float = movement_config.auto_parkour_probe_interval
    if horizontal_speed >= movement_config.sprint_speed * 0.75:
        probe_interval *= 0.65
    _auto_parkour_probe_remaining = probe_interval

    if not is_on_floor():
        # Durante o salto, registra que há uma travessia alcançável à frente.
        # A decisão final é refeita no chão para não usar coordenadas antigas.
        var airborne_candidate: Dictionary = traversal_detector.get_traversal_candidate(direction)
        var airborne_type: int = int(airborne_candidate.get("type", TraversalDetector.ObstacleType.NONE))
        if (
            airborne_type == TraversalDetector.ObstacleType.VAULT
            or airborne_type == TraversalDetector.ObstacleType.MANTLE
        ):
            _queued_parkour_scan = true
        return false

    if is_on_floor():
        var candidate: Dictionary = traversal_detector.get_traversal_candidate(direction)
        var obstacle_type: int = int(candidate.get("type", TraversalDetector.ObstacleType.NONE))
        if obstacle_type == TraversalDetector.ObstacleType.VAULT:
            _begin_traversal(
                MovementState.VAULT,
                Vector3(candidate.get("target", global_position)),
                float(candidate.get("duration", 0.42)),
                float(candidate.get("height", 0.0))
            )
            _auto_parkour_cooldown = 0.28
            return true
        if obstacle_type == TraversalDetector.ObstacleType.MANTLE:
            _begin_traversal(
                MovementState.MANTLE,
                Vector3(candidate.get("target", global_position)),
                float(candidate.get("duration", 0.95)),
                float(candidate.get("height", 0.0)),
                Vector3(candidate.get("contact_point", Vector3.ZERO)),
                Vector3(candidate.get("surface_normal", -direction))
            )
            _auto_parkour_cooldown = 0.35
            return true

        if traversal_detector.has_gap_ahead(direction) and horizontal_speed >= movement_config.auto_gap_jump_min_speed:
            velocity.y = movement_config.jump_velocity
            _auto_parkour_cooldown = 0.48
            _set_state(MovementState.JUMP)
            return true

        if _is_sprinting():
            var rail_candidate: Dictionary = traversal_detector.find_rail(direction)
            if not rail_candidate.is_empty():
                _begin_rail_run(rail_candidate, direction)
                _auto_parkour_cooldown = 0.4
                return true

    if (
        _is_sprinting()
        and _wall_run_remaining <= 0.0
    ):
        var wall_candidate: Dictionary = traversal_detector.find_wall_run_candidate(direction)
        if not wall_candidate.is_empty():
            _wall_run_direction = Vector3(wall_candidate.get("tangent", Vector3.ZERO))
            _wall_run_normal = Vector3(wall_candidate.get("normal", Vector3.ZERO))
            if is_on_floor():
                velocity.y = movement_config.wall_run_launch_velocity
            _wall_run_remaining = movement_config.wall_run_duration
            _auto_parkour_cooldown = 0.18
            _set_state(MovementState.WALL_RUN)
            return true

    return false


func _apply_vertical_physics(delta: float) -> void:
    if not is_on_floor():
        var gravity_scale: float = 0.28 if _state == MovementState.WALL_RUN else 1.0
        velocity.y -= movement_config.gravity * gravity_scale * delta

    if is_on_floor() and velocity.y < 0.0:
        velocity.y = -0.5


func _apply_horizontal_physics(delta: float) -> void:
    if _blocked_remaining > 0.0 and is_on_floor():
        var blocked_velocity: Vector2 = Vector2(velocity.x, velocity.z).move_toward(
            Vector2.ZERO,
            movement_config.ground_friction * delta
        )
        velocity.x = blocked_velocity.x
        velocity.z = blocked_velocity.y
        return
    var direction: Vector3 = _get_movement_direction()
    var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)

    if _state == MovementState.WALL_RUN:
        var wall_speed: float = maxf(horizontal.length(), movement_config.sprint_speed * 0.82)
        horizontal = _wall_run_direction * wall_speed
    elif _state == MovementState.SLIDE:
        if _slide_acceleration_remaining > 0.0:
            var slide_target: Vector3 = _slide_direction * movement_config.slide_entry_speed
            horizontal = horizontal.move_toward(
                slide_target,
                movement_config.slide_acceleration * delta
            )
        else:
            var slide_friction: float = movement_config.slide_friction
            if _slide_remaining <= 0.0:
                slide_friction *= 0.25
            horizontal = horizontal.move_toward(
                Vector3.ZERO,
                slide_friction * delta
            )
    elif _state == MovementState.VAULT or _state == MovementState.MANTLE:
        var traversal_speed: float = movement_config.sprint_speed
        if direction.length_squared() > 0.001:
            horizontal = direction * traversal_speed
    elif direction.length_squared() > 0.001:
        var input_strength: float = _get_movement_input_strength()
        var walk_run_blend: float = clampf((input_strength - 0.25) / 0.55, 0.0, 1.0)
        var target_speed: float = movement_config.run_speed
        if _is_sprinting():
            target_speed = movement_config.sprint_speed
        elif _is_walking():
            target_speed = movement_config.walk_speed
        else:
            target_speed = lerpf(movement_config.walk_speed, movement_config.run_speed, walk_run_blend)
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


func _get_movement_input_strength() -> float:
    var input_vector: Vector2 = Input.get_vector(
        "move_left", "move_right", "move_forward", "move_back"
    )
    var strength: float = input_vector.length()
    return strength


func _is_sprinting() -> bool:
    return Input.is_action_pressed(&"sprint")


func _is_walking() -> bool:
    return Input.is_action_pressed(&"walk")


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
    _slide_acceleration_remaining = movement_config.slide_acceleration_duration
    var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
    _slide_direction = horizontal.normalized()
    if _slide_direction.length_squared() < 0.001:
        _slide_direction = Vector3(input_direction.x, 0.0, input_direction.z).normalized()
    if _slide_direction.length_squared() < 0.001:
        _slide_direction = -global_basis.z
        _slide_direction.y = 0.0
        _slide_direction = _slide_direction.normalized()
    _apply_slide_collision()
    _set_state(MovementState.SLIDE)


func _begin_traversal(
    next_state: MovementState,
    target_position: Vector3,
    duration: float,
    obstacle_height: float = 0.0,
    contact_point: Vector3 = Vector3.ZERO,
    surface_normal: Vector3 = Vector3.ZERO
) -> void:
    _traversal_start = global_position
    _traversal_target = target_position
    _traversal_duration = maxf(duration, 0.1)
    _traversal_elapsed = 0.0
    var arc_height: float = clampf(0.9 + obstacle_height * 0.35, 0.9, 1.7)
    var horizontal_direction: Vector3 = _traversal_target - _traversal_start
    horizontal_direction.y = 0.0
    horizontal_direction = horizontal_direction.normalized()
    # A orientação acompanha a face abordada, não o eixo frontal inicial do personagem.
    # Como o detector recebe a direção real do movimento, a mesma mecânica funciona
    # nas quatro laterais e também em aproximações diagonais.
    if horizontal_direction.length_squared() > 0.001:
        _desired_visual_yaw = atan2(-horizontal_direction.x, -horizontal_direction.z)

    if next_state == MovementState.MANTLE:
        _mantle_contact_point = contact_point
        _mantle_surface_normal = Vector3(surface_normal.x, 0.0, surface_normal.z).normalized()
        if _mantle_surface_normal.length_squared() < 0.001:
            _mantle_surface_normal = -horizontal_direction
        var capsule_radius: float = 0.42
        var capsule_height: float = 1.8
        if collision_shape != null and collision_shape.shape is CapsuleShape3D:
            var mantle_capsule: CapsuleShape3D = collision_shape.shape as CapsuleShape3D
            capsule_radius = mantle_capsule.radius
            capsule_height = mantle_capsule.height
        var outside_distance: float = capsule_radius + 0.12
        _mantle_hang_position = contact_point + _mantle_surface_normal * outside_distance
        _mantle_hang_position.y = _traversal_start.y
        _mantle_pull_position = contact_point + _mantle_surface_normal * outside_distance
        _mantle_pull_position.y = contact_point.y + capsule_height * 0.5 + 0.04
        _traversal_duration = maxf(_traversal_duration, 0.95)
        _mantle_hand_support_active = true
        _update_mantle_hand_support(true)
    else:
        _mantle_hand_support_active = false
        _update_mantle_hand_support(false)

    # A curva sobe antes de cruzar a face do obstáculo, evitando que a cápsula
    # colida com a lateral durante Vault ou Mantle.
    _traversal_control = (
        (_traversal_start + _traversal_target) * 0.5
        + Vector3.UP * arc_height
        - horizontal_direction * 0.22
    )
    var path_clear: bool = false
    if traversal_detector != null and next_state == MovementState.MANTLE:
        var first_control: Vector3 = (_traversal_start + _mantle_hang_position) * 0.5
        var second_control: Vector3 = (_mantle_hang_position + _mantle_pull_position) * 0.5
        var third_control: Vector3 = (_mantle_pull_position + _traversal_target) * 0.5
        path_clear = (
            traversal_detector.is_traversal_path_clear(_traversal_start, first_control, _mantle_hang_position)
            and traversal_detector.is_traversal_path_clear(_mantle_hang_position, second_control, _mantle_pull_position)
            and traversal_detector.is_traversal_path_clear(_mantle_pull_position, third_control, _traversal_target)
        )
    else:
        # Vault mantém o arco parabólico, com validação de espaço livre para a cápsula.
        for attempt: int in range(9):
            if (
                traversal_detector != null
                and traversal_detector.is_traversal_path_clear(
                    _traversal_start,
                    _traversal_control,
                    _traversal_target
                )
            ):
                path_clear = true
                break
            if attempt < 8:
                _traversal_control.y += 0.25
    if not path_clear:
        _mantle_hand_support_active = false
        _update_mantle_hand_support(false)
        _blocked_remaining = movement_config.blocked_reaction_duration
        velocity.x = 0.0
        velocity.z = 0.0
        _set_state(MovementState.BLOCKED)
        return
    velocity = Vector3.ZERO
    _set_state(next_state)


func _physics_traversal(delta: float) -> void:
    _traversal_elapsed = minf(_traversal_elapsed + delta, _traversal_duration)
    var weight: float = _traversal_elapsed / _traversal_duration
    var desired_position: Vector3 = Vector3.ZERO

    if _state == MovementState.MANTLE:
        # Três fases: alcançar a borda, puxar o corpo com as mãos apoiadas
        # e transferir o peso para a plataforma.
        var phase_weight: float = 0.0
        if weight < 0.22:
            phase_weight = _ease_in_out(weight / 0.22)
            desired_position = _traversal_start.lerp(_mantle_hang_position, phase_weight)
        elif weight < 0.76:
            phase_weight = _ease_in_out((weight - 0.22) / 0.54)
            desired_position = _mantle_hang_position.lerp(_mantle_pull_position, phase_weight)
        else:
            phase_weight = _ease_in_out((weight - 0.76) / 0.24)
            desired_position = _mantle_pull_position.lerp(_traversal_target, phase_weight)
            if weight >= 0.82 and _mantle_hand_support_active:
                _mantle_hand_support_active = false
                _update_mantle_hand_support(false)
    else:
        var inverse_weight: float = 1.0 - weight
        desired_position = (
            _traversal_start * inverse_weight * inverse_weight
            + _traversal_control * 2.0 * inverse_weight * weight
            + _traversal_target * weight * weight
        )

    var motion: Vector3 = desired_position - global_position
    var collision: KinematicCollision3D = move_and_collide(motion)
    if collision != null:
        velocity = Vector3.ZERO
        _mantle_hand_support_active = false
        _update_mantle_hand_support(false)
        _set_state(MovementState.FALL)
        return

    if weight >= 1.0:
        velocity = (_traversal_target - _traversal_start) / _traversal_duration
        velocity.y = 0.0
        _mantle_hand_support_active = false
        _update_mantle_hand_support(false)
        _set_state(MovementState.LANDING)


func _ease_in_out(value: float) -> float:
    var clamped_value: float = clampf(value, 0.0, 1.0)
    return clamped_value * clamped_value * (3.0 - 2.0 * clamped_value)


func _update_mantle_hand_support(active: bool) -> void:
    if visual == null:
        return
    if not active:
        visual.set_mantle_hand_targets(Vector3.ZERO, Vector3.ZERO, false)
        return
    var right: Vector3 = Vector3.UP.cross(_mantle_surface_normal).normalized()
    if right.length_squared() < 0.001:
        right = Vector3.RIGHT
    var left_hand: Vector3 = _mantle_contact_point - right * 0.22 + Vector3.UP * 0.025
    var right_hand: Vector3 = _mantle_contact_point + right * 0.22 + Vector3.UP * 0.025
    visual.set_mantle_hand_targets(left_hand, right_hand, true)


func _begin_rail_run(candidate: Dictionary, input_direction: Vector3) -> void:
    _active_rail = candidate.get("rail") as Node3D
    if _active_rail == null:
        _blocked_remaining = movement_config.blocked_reaction_duration
        velocity.x = 0.0
        velocity.z = 0.0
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
    _rail_grace_remaining = 0.42
    _rail_transition_start_y = global_position.y
    _rail_transition_target_y = traversal_detector.get_rail_run_height(_active_rail)
    _rail_transition_elapsed = 0.0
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
    if _rail_remaining <= 0.0 or lost_rail:
        velocity.y = -1.0
        _active_rail = null
        _set_state(MovementState.FALL)
        return
    var rail_speed: float = maxf(Vector2(velocity.x, velocity.z).length(), movement_config.run_speed)
    velocity.x = _rail_direction.x * rail_speed
    velocity.z = _rail_direction.z * rail_speed
    if _rail_transition_elapsed < _rail_transition_duration:
        _rail_transition_elapsed = minf(
            _rail_transition_elapsed + delta,
            _rail_transition_duration
        )
        var transition_weight: float = _rail_transition_elapsed / _rail_transition_duration
        var eased_weight: float = transition_weight * transition_weight * (3.0 - 2.0 * transition_weight)
        var target_y: float = lerpf(
            _rail_transition_start_y,
            _rail_transition_target_y,
            eased_weight
        )
        velocity.y = (target_y - global_position.y) / maxf(delta, 0.001)
    else:
        velocity.y = 0.0
    move_and_slide()
    if is_on_wall():
        velocity.y = -1.0
        _active_rail = null
        _set_state(MovementState.FALL)


func _apply_slide_collision() -> void:
    if collision_shape == null or _slide_shape == null:
        return
    collision_shape.shape = _slide_shape
    if _standing_shape is CapsuleShape3D:
        var standing_capsule: CapsuleShape3D = _standing_shape as CapsuleShape3D
        collision_shape.position.y = (
            _standing_collision_position.y
            - (standing_capsule.height - _slide_shape.height) * 0.5
        )


func _restore_standing_collision() -> void:
    if collision_shape == null or _standing_shape == null:
        return
    if not _can_restore_standing_collision():
        return
    collision_shape.shape = _standing_shape
    collision_shape.position = _standing_collision_position
    if _state == MovementState.SLIDE:
        _slide_direction = Vector3.ZERO
        _slide_acceleration_remaining = 0.0
        _set_state(MovementState.RUN if Vector2(velocity.x, velocity.z).length() > 0.2 else MovementState.IDLE)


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
    if camera == null:
        return

    var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
    var speed_reference: float = maxf(movement_config.sprint_speed, 0.1)
    _camera_speed_ratio = clampf(horizontal_speed / speed_reference, 0.0, 1.35)
    var target_fov: float = _camera_base_fov + movement_config.sprint_fov_add * clampf(_camera_speed_ratio, 0.0, 1.0)
    match _state:
        MovementState.SLIDE:
            target_fov += 3.0
        MovementState.WALL_RUN:
            target_fov += 4.0
        MovementState.RAIL_RUN:
            target_fov += 2.5
        MovementState.VAULT, MovementState.MANTLE:
            target_fov += 1.5
    var camera_alpha: float = 1.0 - exp(-5.5 * delta)
    camera.fov = lerpf(camera.fov, target_fov, camera_alpha)

    var moving: bool = is_on_floor() and horizontal_speed > 0.8 and _state != MovementState.SLIDE
    if moving:
        _camera_bob_time += delta * lerpf(8.0, 13.0, _camera_speed_ratio)
    else:
        _camera_bob_time = lerpf(_camera_bob_time, 0.0, 1.0 - exp(-5.0 * delta))

    var bob_amount: float = 0.018 + _camera_speed_ratio * 0.022 if moving else 0.0
    var target_camera_position: Vector3 = _camera_base_position
    target_camera_position.y += sin(_camera_bob_time * 2.0) * bob_amount
    target_camera_position.x += cos(_camera_bob_time) * bob_amount * 0.35
    if _state == MovementState.SLIDE:
        target_camera_position.y -= 0.38
    elif _state == MovementState.JUMP or _state == MovementState.FALL:
        target_camera_position.y += clampf(velocity.y * 0.018, -0.12, 0.08)
    target_camera_position.y -= _camera_landing_kick
    var camera_blend: float = 1.0 - exp(-10.0 * delta)
    camera.position = camera.position.lerp(target_camera_position, camera_blend)

    var target_camera_roll: float = 0.0
    if _state == MovementState.WALL_RUN:
        var wall_side: float = signf(camera_pivot.global_basis.x.dot(_wall_run_normal))
        target_camera_roll = -wall_side * 0.12
    elif _state == MovementState.SLIDE:
        target_camera_roll = clampf(velocity.x / maxf(movement_config.sprint_speed, 0.1), -1.0, 1.0) * 0.045
    camera.rotation.z = lerp_angle(camera.rotation.z, target_camera_roll, camera_blend)


func get_camera_speed_ratio() -> float:
    return _camera_speed_ratio


func get_interaction_hint() -> String:
    return _interaction_hint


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
        MovementState.WALK:
            return &"walk"
        MovementState.RUN:
            return &"run"
        MovementState.SPRINT:
            return &"sprint"
        MovementState.JUMP:
            return &"jump"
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
    _add_key_action(&"slide", KEY_CTRL)
    _add_key_action(&"sprint", KEY_SHIFT)
    _add_key_action(&"walk", KEY_ALT)
    _add_key_action(&"interact", KEY_E)


func _add_key_action(action_name: StringName, keycode: Key) -> void:
    if not InputMap.has_action(action_name):
        InputMap.add_action(action_name)
    for existing_event: InputEvent in InputMap.action_get_events(action_name):
        if existing_event is InputEventKey:
            var existing_key: InputEventKey = existing_event as InputEventKey
            if existing_key.physical_keycode == keycode:
                return
    var event: InputEventKey = InputEventKey.new()
    event.physical_keycode = keycode
    InputMap.action_add_event(action_name, event)


func set_test_spawn(spawn_position: Vector3) -> void:
    _spawn_position = spawn_position
    global_position = spawn_position
    velocity = Vector3.ZERO


func reset_test_position() -> void:
    global_position = _spawn_position
    velocity = Vector3.ZERO
    _pending_camera_look = Vector2.ZERO
    _slide_remaining = 0.0
    _slide_direction = Vector3.ZERO
    _slide_acceleration_remaining = 0.0
    _auto_parkour_probe_remaining = 0.0
    _auto_parkour_cooldown = 0.0
    _queued_parkour_scan = false
    _wall_run_remaining = 0.0
    _landing_remaining = 0.0
    _blocked_remaining = 0.0
    _jump_buffer_remaining = 0.0
    _coyote_remaining = 0.0
    _active_rail = null
    _wall_run_direction = Vector3.ZERO
    _wall_run_normal = Vector3.ZERO
    _mantle_hand_support_active = false
    _update_mantle_hand_support(false)
    _restore_standing_collision()
    if camera_pivot != null:
        camera_pivot.rotation = Vector3.ZERO
    _desired_visual_yaw = global_rotation.y
    if visual != null:
        visual.rotation = _visual_base_rotation
    for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"jump", &"slide", &"sprint", &"walk"]:
        if InputMap.has_action(action):
            Input.action_release(action)
    _set_state(MovementState.IDLE)


func get_debug_state_name() -> String:
    return String(_state_name(_state))
