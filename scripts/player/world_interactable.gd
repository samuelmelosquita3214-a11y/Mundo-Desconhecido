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


func _ready() -> void:
    _initial_rotation = rotation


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
        _:
            interaction_rejected.emit(actor)
            return false

    interaction_changed.emit(actor, is_active)
    return true


func reset_interaction() -> void:
    is_active = false
    if interaction_mode == "open":
        _animate_open_state()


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
