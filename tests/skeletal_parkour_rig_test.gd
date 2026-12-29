extends SceneTree

var _failures: int = 0


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var rig_script: Script = load("res://scripts/player/skeletal_parkour_rig.gd") as Script
    _expect(rig_script != null, "O script do rig esquelético deve carregar.")
    if rig_script == null:
        quit(1)
        return

    var rig: Node3D = Node3D.new()
    rig.set_script(rig_script)
    root.add_child(rig)
    await process_frame
    await process_frame

    var skeleton: Skeleton3D = rig.get_node_or_null("Skeleton3D") as Skeleton3D
    var player: AnimationPlayer = rig.get_node_or_null("AnimationPlayer") as AnimationPlayer
    var tree: AnimationTree = rig.get_node_or_null("AnimationTree") as AnimationTree
    _expect(skeleton != null, "O rig deve construir um Skeleton3D.")
    _expect(skeleton != null and skeleton.get_bone_count() >= 17, "A hierarquia deve conter os ossos do tronco, braços e pernas.")
    _expect(player != null, "O rig deve construir um AnimationPlayer.")
    var required_animations: Array[StringName] = [
        &"parkour/idle",
        &"parkour/walk",
        &"parkour/run",
        &"parkour/sprint",
        &"parkour/slide",
        &"parkour/jump",
        &"parkour/fall",
        &"parkour/vault",
        &"parkour/mantle",
        &"parkour/wall_run",
        &"parkour/landing"
    ]
    for animation_name: StringName in required_animations:
        _expect(
            player != null and player.has_animation(animation_name),
            "A animação %s deve estar registrada." % String(animation_name)
        )
    _expect(tree != null and tree.active, "O AnimationTree deve estar ativo.")
    _expect(rig.get_node_or_null("Skeleton3D/LeftLegIK") is SkeletonIK3D, "A perna esquerda deve ter solver IK.")
    _expect(rig.get_node_or_null("Skeleton3D/RightLegIK") is SkeletonIK3D, "A perna direita deve ter solver IK.")
    var left_solver: SkeletonIK3D = rig.get_node_or_null("Skeleton3D/LeftLegIK") as SkeletonIK3D
    var right_solver: SkeletonIK3D = rig.get_node_or_null("Skeleton3D/RightLegIK") as SkeletonIK3D
    _expect(left_solver != null and left_solver.is_running(), "O solver IK esquerdo deve estar ativo.")
    _expect(right_solver != null and right_solver.is_running(), "O solver IK direito deve estar ativo.")

    if rig.has_method("update_animation"):
        rig.call("update_animation", 1.0 / 60.0, &"run", Vector3(0.0, 0.0, -5.0), true, 0.0)
        rig.call("update_animation", 1.0 / 60.0, &"vault", Vector3(0.0, 1.0, -5.0), false, 0.0)
        rig.call("update_animation", 1.0 / 60.0, &"fall", Vector3(0.0, -4.0, 0.0), false, 0.0)

    rig.queue_free()
    await process_frame
    if _failures == 0:
        print("SKELETAL PARKOUR RIG TESTS: PASS")
        quit(0)
    else:
        push_error("SKELETAL PARKOUR RIG TESTS: %d falha(s)." % _failures)
        quit(1)


func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)
