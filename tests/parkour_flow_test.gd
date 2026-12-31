extends SceneTree

var _failures: int = 0


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var tracker_script: Script = load("res://scripts/player/parkour_flow_tracker.gd") as Script
    _expect(tracker_script != null, "O sistema de fluxo deve carregar.")
    if tracker_script == null:
        quit(1)
        return

    var root_node: Node3D = Node3D.new()
    root.add_child(root_node)
    var player: CharacterBody3D = CharacterBody3D.new()
    player.name = "Player"
    player.set_script(load("res://scripts/player/exploration_player.gd"))
    var collision: CollisionShape3D = CollisionShape3D.new()
    collision.name = "CollisionShape3D"
    var capsule: CapsuleShape3D = CapsuleShape3D.new()
    capsule.height = 1.8
    capsule.radius = 0.42
    collision.shape = capsule
    player.add_child(collision)
    var camera_pivot: Node3D = Node3D.new()
    camera_pivot.name = "CameraPivot"
    player.add_child(camera_pivot)
    root_node.add_child(player)

    var tracker: Node = Node.new()
    tracker.set_script(tracker_script)
    root_node.add_child(tracker)
    await process_frame
    _expect(not bool(tracker.call("is_run_started")), "A tentativa deve aguardar o portal inicial.")
    tracker.call("start_run")
    _expect(bool(tracker.call("is_run_started")), "O portal inicial deve iniciar a tentativa.")

    player.movement_state_changed.emit(&"run", &"vault")
    _expect(int(tracker.call("get_score")) == 100, "Vault deve conceder 100 pontos.")
    _expect(int(tracker.call("get_combo")) == 1, "O primeiro movimento deve iniciar o combo.")

    player.movement_state_changed.emit(&"vault", &"wall_run")
    _expect(int(tracker.call("get_score")) == 420, "Encadear Wall Run deve aplicar multiplicador x2.")
    _expect(int(tracker.call("get_combo")) == 2, "O combo deve subir ao encadear movimentos.")

    player.movement_state_changed.emit(&"wall_run", &"landing")
    _expect(int(tracker.call("get_score")) == 510, "A aterrissagem limpa deve conceder bônus de combo.")
    _expect(int(tracker.call("get_best_combo")) == 2, "O melhor combo deve ser registrado.")

    tracker.call("finish_run")
    _expect(bool(tracker.call("is_run_finished")), "O portal final deve concluir a tentativa.")
    _expect(not bool(tracker.call("is_run_started")), "A tentativa não deve continuar contando após o final.")

    tracker.call("reset_run")
    _expect(not bool(tracker.call("is_run_finished")), "Reset deve liberar uma nova tentativa.")
    _expect(int(tracker.call("get_score")) == 0, "Reset deve zerar a pontuação.")
    _expect(int(tracker.call("get_combo")) == 0, "Reset deve zerar o combo.")

    root_node.queue_free()
    await process_frame
    if _failures == 0:
        print("PARKOUR FLOW TESTS: PASS")
        quit(0)
    else:
        push_error("PARKOUR FLOW TESTS: %d falha(s)." % _failures)
        quit(1)


func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)
