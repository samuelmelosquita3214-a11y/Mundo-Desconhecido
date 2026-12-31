extends SceneTree

var _failures: int = 0


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var interactable_script: Script = load("res://scripts/player/world_interactable.gd") as Script
    var interactor_script: Script = load("res://scripts/player/first_person_interactor.gd") as Script
    _expect(interactable_script != null, "O componente reutilizável de interação deve carregar.")
    _expect(interactor_script != null, "O detector de interação em primeira pessoa deve carregar.")
    if interactable_script == null or interactor_script == null:
        quit(1)
        return

    var actor: Node3D = Node3D.new()
    actor.name = "TestActor"
    var pivot: Node3D = Node3D.new()
    pivot.name = "CameraPivot"
    actor.add_child(pivot)
    var camera: Camera3D = Camera3D.new()
    camera.name = "Camera3D"
    pivot.add_child(camera)
    var interactor: Node = Node.new()
    interactor.name = "FirstPersonInteractor"
    interactor.set_script(interactor_script)
    camera.add_child(interactor)
    root.add_child(actor)

    var target: Node3D = Node3D.new()
    target.name = "TestSwitch"
    target.position = Vector3(0.0, 0.0, -2.0)
    target.set_script(interactable_script)
    target.set("interaction_label", "Interruptor de teste")
    target.set("interaction_mode", "toggle")
    var body: StaticBody3D = StaticBody3D.new()
    body.collision_layer = 1
    var collision: CollisionShape3D = CollisionShape3D.new()
    var shape: BoxShape3D = BoxShape3D.new()
    shape.size = Vector3(1.0, 1.0, 0.2)
    collision.shape = shape
    body.add_child(collision)
    target.add_child(body)
    root.add_child(target)
    await physics_frame

    interactor.call("refresh_target")
    _expect(
        interactor.call("get_current_target") == target,
        "A câmera deve identificar o objeto interativo dentro do alcance."
    )
    _expect(
        String(interactor.call("get_prompt_text")).contains("Interruptor de teste"),
        "O alvo deve fornecer um comando contextual legível."
    )
    _expect(bool(interactor.call("try_interact")), "O comando de interação deve ser aceito pelo objeto.")
    _expect(bool(target.get("is_active")), "O modo toggle deve alternar o estado do objeto.")

    var blocker: StaticBody3D = StaticBody3D.new()
    blocker.name = "Occluder"
    blocker.position = Vector3(0.0, 0.0, -1.0)
    blocker.collision_layer = 1
    var blocker_shape: CollisionShape3D = CollisionShape3D.new()
    var blocker_box: BoxShape3D = BoxShape3D.new()
    blocker_box.size = Vector3(1.2, 1.2, 0.2)
    blocker_shape.shape = blocker_box
    blocker.add_child(blocker_shape)
    root.add_child(blocker)
    await physics_frame
    interactor.call("refresh_target")
    _expect(
        interactor.call("get_current_target") == null,
        "Um objeto atrás de uma parede não pode ser selecionado."
    )

    var activation: Node3D = Node3D.new()
    activation.set_script(interactable_script)
    activation.set("interaction_label", "Terminal")
    activation.set("interaction_mode", "activate")
    root.add_child(activation)
    _expect(bool(activation.call("interact", actor)), "Um terminal deve aceitar sua primeira ativação.")
    _expect(not bool(activation.call("interact", actor)), "Um terminal de uso único não deve ativar duas vezes.")

    var door: Node3D = Node3D.new()
    door.set_script(interactable_script)
    door.set("interaction_label", "Porta")
    door.set("interaction_mode", "open")
    root.add_child(door)
    _expect(bool(door.call("interact", actor)), "Uma porta deve aceitar a abertura.")
    _expect(bool(door.get("is_active")), "A porta deve registrar o estado aberto.")
    _expect(bool(door.call("interact", actor)), "Uma porta aberta deve aceitar o fechamento.")
    _expect(not bool(door.get("is_active")), "A porta deve registrar o estado fechado.")

    var pickup: Node3D = Node3D.new()
    pickup.name = "CarryableObject"
    pickup.set_script(interactable_script)
    pickup.set("interaction_label", "Caixa")
    pickup.set("interaction_mode", "pickup")
    var pickup_body: StaticBody3D = StaticBody3D.new()
    pickup_body.collision_layer = 1
    pickup_body.collision_mask = 1
    var pickup_shape: CollisionShape3D = CollisionShape3D.new()
    var pickup_box: BoxShape3D = BoxShape3D.new()
    pickup_box.size = Vector3(0.5, 0.5, 0.5)
    pickup_shape.shape = pickup_box
    pickup_body.add_child(pickup_shape)
    pickup.add_child(pickup_body)
    root.add_child(pickup)
    interactor.call("_set_target", pickup)
    _expect(bool(interactor.call("try_interact")), "Um objeto transportável deve poder ser pego pelo comando contextual.")
    _expect(pickup.get_parent() == camera, "O objeto pego deve acompanhar a câmera em uma posição de transporte.")
    _expect(pickup_body.collision_layer == 0, "A colisão do objeto deve ser desativada enquanto estiver na mão.")
    _expect(
        String(interactor.call("get_prompt_text")).contains("Soltar"),
        "O prompt deve continuar disponível para soltar um objeto que está sendo carregado."
    )
    _expect(bool(interactor.call("try_interact")), "O objeto transportado deve poder ser solto sem precisar mirar nele.")
    _expect(pickup.get_parent() == root, "O objeto solto deve voltar ao seu nó de origem.")
    _expect(pickup_body.collision_layer == 1, "A colisão original deve ser restaurada ao soltar o objeto.")

    root.remove_child(actor)
    actor.free()
    root.remove_child(target)
    target.free()
    root.remove_child(blocker)
    blocker.free()
    root.remove_child(activation)
    activation.free()
    root.remove_child(door)
    door.free()
    root.remove_child(pickup)
    pickup.free()

    if _failures == 0:
        print("WORLD INTERACTION TESTS: PASS")
        quit(0)
    else:
        push_error("WORLD INTERACTION TESTS: %d falha(s)." % _failures)
        quit(1)


func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)
