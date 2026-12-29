extends Node3D
class_name WorldInteractable

signal interaction_changed(actor: Node, is_active: bool)
signal interaction_rejected(actor: Node)

@export var interaction_label: String = "Interagir"
@export_enum("toggle", "open", "activate") var interaction_mode: String = "toggle"
@export_range(15.0, 180.0, 5.0) var open_rotation_degrees: float = 90.0
@export var interaction_enabled: bool = true

var is_active: bool = false
var _initial_rotation: Vector3 = Vector3.ZERO
var _active_tween: Tween
var _visual_material: StandardMaterial3D
var _initial_visual_color: Color = Color.WHITE
@export var active_color: Color = Color(0.18, 0.82, 0.54, 1.0)
var _visual_material: StandardMaterial3D
var _initial_visual_color: Color = Color.WHITE
@export var active_color: Color = Color(0.18, 0.82, 0.54, 1.0)


func _ready() -> void:
    _initial_rotation = rotation
    var visual: MeshInstance3D = get_node_or_null("Visual") as MeshInstance3D
    if visual != null and visual.material_override is StandardMaterial3D:
        _visual_material = (visual.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
        visual.material_override = _visual_material
        _initial_visual_color = _visual_material.albedo_color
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
            return "E / USAR — %s" % ("Fechar" if is_active else "Abrir")
        "activate":
            return "E / USAR — %s" % interaction_label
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
            interaction_enabled = false
        _:
            interaction_rejected.emit(actor)
            return false

    _update_visual_feedback()
    _update_visual_feedback()
    interaction_changed.emit(actor, is_active)
    return true


func reset_interaction() -> void:
    is_active = false
    interaction_enabled = true
    if interaction_mode == "open":
        _animate_open_state()
    _update_visual_feedback()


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


func _update_visual_feedback() -> void:
    if _visual_material == null:
        return
    _visual_material.albedo_color = active_color if is_active else _initial_visual_color
    _visual_material.emission_enabled = is_active
    _visual_material.emission = active_color * 0.22 if is_active else Color.BLACK
