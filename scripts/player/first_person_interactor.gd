extends Node
class_name FirstPersonInteractor

signal target_changed(target: WorldInteractable)
signal interaction_completed(target: WorldInteractable)

@export_range(1.0, 5.0, 0.1) var interaction_distance: float = 3.2
@export_flags_3d_physics var collision_mask: int = 1
@export_range(0.04, 0.3, 0.02) var scan_interval: float = 0.10

@onready var view_camera: Camera3D = get_parent() as Camera3D
@onready var actor: Node3D = get_node_or_null("../../..") as Node3D

var _current_target: WorldInteractable
var _held_target: WorldInteractable
var _scan_remaining: float = 0.0


func _physics_process(delta: float) -> void:
    _scan_remaining -= delta
    if _scan_remaining <= 0.0:
        _scan_remaining = scan_interval
        refresh_target()


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey:
        var key_event: InputEventKey = event as InputEventKey
        if key_event.pressed and not key_event.echo and key_event.keycode == KEY_E:
            try_interact()
            get_viewport().set_input_as_handled()


func refresh_target() -> void:
    if view_camera == null or not is_instance_valid(view_camera) or not view_camera.is_inside_tree():
        _set_target(null)
        return

    var ray_origin: Vector3 = view_camera.global_position
    var ray_end: Vector3 = ray_origin + (-view_camera.global_basis.z) * interaction_distance
    var excluded: Array[RID] = []
    if actor is CollisionObject3D:
        excluded.append((actor as CollisionObject3D).get_rid())

    var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
        ray_origin,
        ray_end,
        collision_mask,
        excluded
    )
    query.collide_with_areas = true
    query.collide_with_bodies = true
    var hit: Dictionary = view_camera.get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        _set_target(null)
        return

    _set_target(_find_interactable(hit.get("collider") as Object))


func try_interact() -> bool:
    if _held_target != null and not is_instance_valid(_held_target):
        _held_target = null
    var target: WorldInteractable = _held_target if _held_target != null else _current_target
    if target == null or not is_instance_valid(target):
        return false
    if not target.interaction_enabled:
        _set_target(null)
        return false
    if target.interact(actor):
        if target.interaction_mode == "pickup":
            _held_target = target if target.is_active else null
        interaction_completed.emit(target)
        refresh_target()
        return true
    return false


func get_prompt_text() -> String:
    if _held_target != null and is_instance_valid(_held_target):
        return _held_target.get_interaction_prompt()
    if _current_target == null or not is_instance_valid(_current_target):
        return ""
    return _current_target.get_interaction_prompt()


func get_current_target() -> WorldInteractable:
    if _held_target != null and is_instance_valid(_held_target):
        return _held_target
    return _current_target


func _find_interactable(collider: Object) -> WorldInteractable:
    if collider == null or not collider is Node:
        return null
    var current_node: Node = collider as Node
    for _depth: int in range(8):
        if current_node is WorldInteractable:
            return current_node as WorldInteractable
        if current_node.get_parent() == null:
            break
        current_node = current_node.get_parent()
    return null


func _set_target(next_target: WorldInteractable) -> void:
    if _current_target == next_target:
        return
    _current_target = next_target
    target_changed.emit(_current_target)
