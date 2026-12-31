extends SceneTree

var _failures: int = 0


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var rig_script: Script = load("res://scripts/player/stylized_parkour_rig.gd") as Script
    _expect(rig_script != null, "O script do rig estilizado deve carregar.")
    if rig_script == null:
        quit(1)
        return

    var rig: Node3D = Node3D.new()
    rig.set_script(rig_script)
    root.add_child(rig)
    await process_frame

    _expect(rig.has_node("Hips/Torso"), "O rig deve criar pelve e tronco articulados.")
    _expect(rig.has_node("Hips/LeftThigh/LeftKnee"), "A perna esquerda deve ter articulação de joelho.")
    _expect(rig.has_node("Hips/RightThigh/RightKnee"), "A perna direita deve ter articulação de joelho.")
    _expect(rig.has_node("Hips/LeftThigh/LeftKnee/LeftFoot"), "O pé esquerdo deve possuir pivô próprio.")
    _expect(rig.has_node("Hips/RightThigh/RightKnee/RightFoot"), "O pé direito deve possuir pivô próprio.")
    _expect(rig.has_node("Hips/Torso/LeftShoulder/LeftElbow"), "O braço esquerdo deve ter cotovelo articulado.")
    _expect(rig.has_node("Hips/Torso/RightShoulder/RightElbow"), "O braço direito deve ter cotovelo articulado.")

    rig.call("update_animation", 1.0 / 60.0, &"run", Vector3(0.0, 0.0, -6.0), true, 0.8)
    await process_frame
    var hips: Node3D = rig.get_node("Hips") as Node3D
    var torso: Node3D = rig.get_node("Hips/Torso") as Node3D
    _expect(hips.rotation.y > 0.0, "A pelve deve contrabalançar a curva.")
    _expect(torso.rotation.y < 0.0, "O tronco deve contrabalançar a pelve em direção oposta.")
    _expect(hips.position.y > -0.12, "O quadril deve apresentar bobbing vertical durante a corrida.")

    var left_arm: Node3D = rig.get_node("Hips/Torso/LeftShoulder") as Node3D
    var right_arm: Node3D = rig.get_node("Hips/Torso/RightShoulder") as Node3D
    var left_leg: Node3D = rig.get_node("Hips/LeftThigh") as Node3D
    var right_leg: Node3D = rig.get_node("Hips/RightThigh") as Node3D
    _expect(left_arm.rotation.x * right_arm.rotation.x < 0.0, "Os braços devem alternar em oposição.")
    _expect(left_leg.rotation.x * right_leg.rotation.x < 0.0, "As pernas devem alternar em oposição.")

    var left_knee: Node3D = rig.get_node("Hips/LeftThigh/LeftKnee") as Node3D
    var right_knee: Node3D = rig.get_node("Hips/RightThigh/RightKnee") as Node3D
    _expect(left_knee.rotation.x >= 0.0, "O joelho esquerdo deve flexionar para a frente no eixo -Z.")
    _expect(right_knee.rotation.x >= 0.0, "O joelho direito deve flexionar para a frente no eixo -Z.")
    _expect(left_knee.rotation.x <= deg_to_rad(135.0), "A flexão esquerda não pode exceder 135 graus.")
    _expect(right_knee.rotation.x <= deg_to_rad(135.0), "A flexão direita não pode exceder 135 graus.")
    _expect(left_knee.rotation.x >= deg_to_rad(5.0), "O joelho esquerdo deve manter microflexão, sem hiperextensão.")
    _expect(right_knee.rotation.x >= deg_to_rad(5.0), "O joelho direito deve manter microflexão, sem hiperextensão.")
    var left_shin_direction: Vector3 = Vector3.DOWN.rotated(Vector3.RIGHT, left_knee.rotation.x)
    var right_shin_direction: Vector3 = Vector3.DOWN.rotated(Vector3.RIGHT, right_knee.rotation.x)
    _expect(left_shin_direction.z < 0.0, "A canela esquerda deve apontar para a frente (-Z) ao flexionar.")
    _expect(right_shin_direction.z < 0.0, "A canela direita deve apontar para a frente (-Z) ao flexionar.")

    rig.call("update_animation", 1.0 / 60.0, &"slide", Vector3(0.0, 0.0, -8.0), true, -0.5)
    var slide_knee_angle: float = left_knee.rotation.x
    var slide_right_knee_angle: float = right_knee.rotation.x
    _expect(slide_knee_angle > 0.0, "O Slide deve manter a flexão do joelho no sentido anatômico.")
    _expect(slide_right_knee_angle > slide_knee_angle, "O Slide deve apresentar uma perna recolhida e outra mais estendida.")
    rig.call("update_animation", 1.0 / 60.0, &"jump", Vector3(0.0, 5.0, -4.0), false, 0.0)
    _expect(
        absf(left_knee.rotation.x - slide_knee_angle) < 0.2,
        "A troca Slide -> Jump deve interpolar a pose sem snap brusco."
    )
    rig.call("update_animation", 1.0 / 60.0, &"fall", Vector3(0.0, -5.0, -3.0), false, 0.0)
    rig.call("update_animation", 1.0 / 60.0, &"landing", Vector3(0.0, 0.0, -2.0), true, 0.0)
    _expect(left_knee.rotation.x >= deg_to_rad(5.0), "A aterrissagem não pode inverter o joelho esquerdo.")
    _expect(right_knee.rotation.x >= deg_to_rad(5.0), "A aterrissagem não pode inverter o joelho direito.")
    rig.call("update_animation", 1.0 / 60.0, &"wall_run", Vector3(5.0, 0.0, -3.0), false, 0.4)

    if _failures == 0:
        print("STYLIZED RIG TESTS: PASS")
        quit(0)
    else:
        push_error("STYLIZED RIG TESTS: %d falha(s)." % _failures)
        quit(1)


func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)
