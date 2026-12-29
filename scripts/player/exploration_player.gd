extends CharacterBody3D
class_name ExplorationPlayer

## Basic third-person exploration controller. Parkour abilities will be layered on next.

@export var move_speed: float = 6.5
@export var acceleration: float = 18.0
@export var jump_velocity: float = 5.8
@export var mouse_sensitivity: float = 0.0025

@onready var camera_pivot: Node3D = get_node_or_null("CameraPivot") as Node3D

var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))

func _ready() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and camera_pivot != null:
        var motion := event as InputEventMouseMotion
        rotate_y(-motion.relative.x * mouse_sensitivity)
        camera_pivot.rotate_x(-motion.relative.y * mouse_sensitivity)
        camera_pivot.rotation.x = clampf(camera_pivot.rotation.x, -0.85, 0.45)
    if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= _gravity * delta
    elif Input.is_action_just_pressed("jump"):
        velocity.y = jump_velocity

    var input_vector: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var direction: Vector3 = (transform.basis * Vector3(input_vector.x, 0.0, input_vector.y)).normalized()
    var target_velocity: Vector3 = direction * move_speed
    velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
    velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)

    if direction.length_squared() > 0.001:
        var target_angle: float = atan2(direction.x, direction.z)
        rotation.y = lerp_angle(rotation.y, target_angle, 8.0 * delta)
    move_and_slide()
