extends Node3D
class_name WorldInteractable

signal interaction_changed(actor: Node, is_active: bool)
signal interaction_rejected(actor: Node)

@export var interaction_label: String = "Interagir"
@export_enum("toggle", "open", "activate", "pickup") var interaction_mode: String = "toggle"
@export_range(15.0, 180.0, 5.0) var open_rotation_degrees: float = 90.0
@export var interaction_enabled: bool = true
@export var active_color: Color = Color(0.18, 0.82, 0.54, 1.0)
@export_range(0.5, 2.0, 0.1) var hold_distance: float = 1.15

var is_active: bool = false
var _initial_rotation: Vector3 = Vector3.ZERO
var _active_tween: Tween
var _visual_material: StandardMaterial3D
var _initial_visual_color: Color = Color.WHITE
var _original_parent: Node
var _holder: Node3D
var _original_global_rotation: Vector3 = Vector3.ZERO
var _original_scale: Vector3 = Vector3.ONE
var _collision_states: Array[Dictionary] = []


func _ready() -> void:
    _initial_rotation = rotation
    var visual: MeshInstance3D = get_node_or_null("Visual") as MeshInstance3D
    if visual != null and visual.material_override is StandardMaterial3D:
        _visual_material = (visual.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
        visual.material_override = _visual_material
        _initial_visual_color = _visual_material.albedo_color


func get_interaction_prompt() -> String:
    if not interaction_enabled:
        return ""
    match interaction_mode:
        "open":
            return "E / USAR — %s: %s" % [interaction_label, "Fechar" if is_active else "Abrir"]
        "activate":
            return "E / USAR — %s" % interaction_label
        "pickup":
            return "E / USAR — %s: %s" % ["Soltar" if is_active else "Pegar", interaction_label]
        _:
            return "E / USAR — %s" % interaction_label


func interact(actor: Node) -> bool:
    if not interaction_enabled or not is_inside_tree() or not is_instance_valid(actor):
        interaction_rejected.emit(actor)
        return false

    match interaction_mode:
        "toggle":
            is_active = not is_active
        "open":
            is_active = not is_active
            _animate_open_state()
        "activate":
            if is_active:
                interaction_rejected.emit(actor)
                return false
            is_active = true
            interaction_enabled = false
        "pickup":
            if is_active:
                if not _drop_from_holder():
                    interaction_rejected.emit(actor)
                    return false
                is_active = false
            else:
                if not _pick_up_for_actor(actor):
                    interaction_rejected.emit(actor)
                    return false
                is_active = true
        _:
            interaction_rejected.emit(actor)
            return false

    _update_visual_feedback()
    interaction_changed.emit(actor, is_active)
    return true


func reset_interaction() -> void:
    if interaction_mode == "pickup" and is_active:
        _drop_from_holder()
    is_active = false
    interaction_enabled = true
    if interaction_mode == "open":
        _animate_open_state()
    _update_visual_feedback()


func _pick_up_for_actor(actor: Node) -> bool:
    var camera: Node3D = actor.get_node_or_null("CameraPivot/Camera3D") as Node3D
    if camera == null:
        return false
    _original_parent = get_parent()
    if _original_parent == null:
        return false
    _holder = camera
    _original_global_rotation = global_rotation
    _original_scale = scale
    _collision_states.clear()
    _set_collision_enabled_recursive(self, false)
    reparent(_holder, false)
    position = Vector3(0.0, -0.28, -hold_distance)
    rotation = Vector3.ZERO
    scale = _original_scale
    return true


func _drop_from_holder() -> bool:
    if _holder == null or not is_instance_valid(_holder):
        return false
    if _original_parent == null or not is_instance_valid(_original_parent):
        return false

    var drop_position: Vector3 = _holder.global_position + (-_holder.global_basis.z) * hold_distance
    if _holder.get_parent() != null and _holder.get_parent().get_parent() is Node3D:
        var actor: Node3D = _holder.get_parent().get_parent() as Node3D
        drop_position.y = actor.global_position.y - 0.60

    reparent(_original_parent, false)
    global_position = drop_position
    global_rotation = _original_global_rotation
    scale = _original_scale
    _restore_collision_state()
    _holder = null
    _original_parent = null
    return true


func _set_collision_enabled_recursive(node: Node, enabled: bool) -> void:
    if node is CollisionObject3D:
        var collision_object: CollisionObject3D = node as CollisionObject3D
        if enabled:
            _restore_collision_state()
        else:
            _collision_states.append({
                "node": collision_object,
                "layer": collision_object.collision_layer,
                "mask": collision_object.collision_mask
            })
            collision_object.collision_layer = 0
            collision_object.collision_mask = 0
    for child: Node in node.get_children():
        _set_collision_enabled_recursive(child, enabled)


func _restore_collision_state() -> void:
    for state: Dictionary in _collision_states:
        var collision_object: CollisionObject3D = state.get("node") as CollisionObject3D
        if collision_object != null and is_instance_valid(collision_object):
            collision_object.collision_layer = int(state.get("layer", 1))
            collision_object.collision_mask = int(state.get("mask", 1))
    _collision_states.clear()


func _animate_open_state() -> void:
    if _active_tween != null and _active_tween.is_running():
        _active_tween.kill()
    var target_rotation: Vector3 = _initial_rotation
    if is_active:
        target_rotation.y += deg_to_rad(open_rotation_degrees)
    _active_tween = create_tween()
    _active_tween.set_trans(Tween.TRANS_SINE)
    _active_tween.set_ease(Tween.EASE_IN_OUT)
    _active_tween.tween_property(self, "rotation", target_rotation, 0.28)


func _update_visual_feedback() -> void:
    if _visual_material == null:
        return
    _visual_material.albedo_color = active_color if is_active else _initial_visual_color
    _visual_material.emission_enabled = is_active
    _visual_material.emission = active_color * 0.22 if is_active else Color.BLACK
