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
	BLOCKED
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
var _traversal_remaining: float = 0.0
var _wall_run_remaining: float = 0.0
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


func _ready() -> void:
	if movement_config == null:
		movement_config = PlayerMovementConfig.new()
	if camera != null:
		_camera_base_fov = camera.fov
	if visual != null:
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
	_ensure_input_actions()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not OS.has_feature("mobile"):
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT and mouse_button.pressed:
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


func _physics_process(delta: float) -> void:
	var was_on_floor: bool = is_on_floor()
	var impact_speed: float = velocity.y

	_update_input_timers(delta)
	_update_state_logic(delta)
	_apply_vertical_physics(delta)
	_apply_horizontal_physics(delta)
	move_and_slide()

	if not was_on_floor and is_on_floor():
		_landing_remaining = 0.16
		_set_state(MovementState.LANDING)
		_restore_standing_collision()
	elif was_on_floor and not is_on_floor() and velocity.y <= 0.0:
		_coyote_remaining = movement_config.coyote_time

	if was_on_floor and is_on_floor():
		_last_floor_velocity = Vector3(velocity.x, 0.0, velocity.z)

	_update_visuals(delta, impact_speed)


func _update_input_timers(delta: float) -> void:
	if Input.is_action_just_pressed("jump"):
		_jump_buffer_remaining = movement_config.jump_buffer_time
	else:
		_jump_buffer_remaining = maxf(_jump_buffer_remaining - delta, 0.0)

	if is_on_floor():
		_coyote_remaining = movement_config.coyote_time
	else:
		_coyote_remaining = maxf(_coyote_remaining - delta, 0.0)

	_slide_remaining = maxf(_slide_remaining - delta, 0.0)
	_traversal_remaining = maxf(_traversal_remaining - delta, 0.0)
	_wall_run_remaining = maxf(_wall_run_remaining - delta, 0.0)
	_landing_remaining = maxf(_landing_remaining - delta, 0.0)


func _update_state_logic(_delta: float) -> void:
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

	if Input.is_action_just_pressed("slide") and is_on_floor():
		var current_speed: float = Vector2(velocity.x, velocity.z).length()
		if current_speed >= movement_config.run_speed * 0.55:
			_begin_slide()
			return

	if Input.is_action_just_pressed("parkour") and traversal_detector != null:
		var direction: Vector3 = _get_movement_direction()
		var obstacle_type: TraversalDetector.ObstacleType = (
			traversal_detector.classify_forward(direction)
		)
		if obstacle_type == TraversalDetector.ObstacleType.MANTLE:
			_begin_traversal(MovementState.MANTLE, 0.65, 4.2)
			return
		if obstacle_type == TraversalDetector.ObstacleType.VAULT:
			_begin_traversal(MovementState.VAULT, 0.45, 3.0)
			return
		if obstacle_type == TraversalDetector.ObstacleType.SLIDE and is_on_floor():
			_begin_slide()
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
		var wall_side: float = 1.0 if traversal_detector.has_wall_on_side(1.0) else -1.0
		if traversal_detector.has_wall_on_side(wall_side):
			_wall_run_remaining = movement_config.wall_run_duration
			_set_state(MovementState.WALL_RUN)
			return

	if _state == MovementState.SLIDE:
		if _slide_remaining <= 0.0 or not is_on_floor():
			_restore_standing_collision()
		else:
			return

	if _state == MovementState.VAULT or _state == MovementState.MANTLE:
		if _traversal_remaining > 0.0:
			return

	if _state == MovementState.WALL_RUN and _wall_run_remaining > 0.0:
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

	if _state == MovementState.SLIDE:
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

	if is_on_floor() and get_floor_normal().dot(Vector3.UP) > 0.5:
		var floor_normal: Vector3 = get_floor_normal()
		if direction.length_squared() > 0.001:
			var slope_direction: Vector3 = direction.slide(floor_normal).normalized()
			if slope_direction.length_squared() > 0.001:
				var along_slope_speed: float = horizontal.dot(slope_direction)
				horizontal += slope_direction * maxf(along_slope_speed, 0.0) * 0.12

	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if visual != null and direction.length_squared() > 0.001:
		var target_angle: float = atan2(-direction.x, -direction.z)
		var smoothing: float = 1.0 - exp(-movement_config.visual_smoothing * delta)
		visual.rotation.y = lerp_angle(visual.rotation.y, target_angle, smoothing)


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


func _begin_slide() -> void:
	_slide_remaining = movement_config.slide_duration
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	if horizontal.length() < movement_config.slide_entry_speed:
		horizontal = horizontal.normalized() * movement_config.slide_entry_speed
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	_apply_slide_collision()
	_set_state(MovementState.SLIDE)


func _begin_traversal(next_state: MovementState, duration: float, upward_speed: float) -> void:
	_traversal_remaining = duration
	velocity.y = maxf(velocity.y, upward_speed)
	var direction: Vector3 = _get_movement_direction()
	if direction.length_squared() > 0.001:
		velocity.x = direction.x * movement_config.sprint_speed
		velocity.z = direction.z * movement_config.sprint_speed
	_set_state(next_state)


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
	if collision_shape != null and _standing_shape != null:
		collision_shape.shape = _standing_shape
		collision_shape.position = _standing_collision_position
	if _state == MovementState.SLIDE:
		_set_state(MovementState.RUN if Vector2(velocity.x, velocity.z).length() > 0.2 else MovementState.IDLE)


func _apply_camera_look(relative_motion: Vector2) -> void:
	if camera_pivot == null:
		return
	camera_pivot.rotate_y(-relative_motion.x * movement_config.mouse_sensitivity)
	camera_pivot.rotation.x = clampf(
		camera_pivot.rotation.x - relative_motion.y * movement_config.mouse_sensitivity,
		-0.85,
		0.45
	)


func _update_visuals(delta: float, _impact_speed: float) -> void:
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
	visual.position = visual.position.lerp(target_position, smoothing)
	visual.scale = visual.scale.lerp(_visual_base_scale, smoothing)
	visual.rotation.x = lerp_angle(
		visual.rotation.x,
		_visual_base_rotation.x,
		smoothing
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
		_:
			return &"unknown"


func _ensure_input_actions() -> void:
	_add_key_action(&"sprint", KEY_SHIFT)
	_add_key_action(&"slide", KEY_CTRL)
	_add_key_action(&"parkour", KEY_E)


func _add_key_action(action_name: StringName, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = keycode
	InputMap.action_add_event(action_name, event)
