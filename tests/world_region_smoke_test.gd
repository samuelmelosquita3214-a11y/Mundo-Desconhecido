extends SceneTree

var _failures: int = 0

func _initialize() -> void:
    call_deferred("_run_tests")

func _run_tests() -> void:
    var region_script: Script = load("res://scripts/world/world_region.gd") as Script
    _expect(region_script != null, "O script WorldRegion deve carregar.")
    if region_script == null:
        quit(1)
        return

    var first_region := Node3D.new()
    first_region.set_script(region_script)
    root.add_child(first_region)
    first_region.call("configure", Vector2i(0, 0), 64.0, 24)
    await process_frame

    var first_terrain_normals := PackedVector3Array()
    var terrain := first_region.get_node_or_null("Terrain") as MeshInstance3D
    _expect(terrain != null, "A região deve criar a malha do terreno.")
    if terrain != null:
        _expect(terrain.mesh != null, "A malha do terreno não pode ser nula.")
        if terrain.mesh != null:
            _expect(terrain.mesh.get_surface_count() > 0, "O terreno deve ter ao menos uma superfície.")
            if terrain.mesh.get_surface_count() > 0:
                var terrain_arrays: Array = terrain.mesh.surface_get_arrays(0)
                first_terrain_normals = terrain_arrays[Mesh.ARRAY_NORMAL]
                _expect(first_terrain_normals.size() == 625, "A malha deve ter normais para todos os vértices.")
                if not first_terrain_normals.is_empty():
                    _expect(first_terrain_normals[0].y > 0.0, "As normais do terreno devem apontar para cima.")

    var terrain_collision := first_region.get_node_or_null(
        "TerrainCollision/TerrainShape"
    ) as CollisionShape3D
    _expect(terrain_collision != null, "O terreno deve ter colisão.")
    if terrain_collision != null:
        _expect(terrain_collision.shape != null, "A forma de colisão do terreno não pode ser nula.")

    var river := first_region.get_node_or_null("River") as MeshInstance3D
    _expect(river != null, "A região inicial deve gerar o rio.")
    if river != null:
        _expect(river.mesh != null, "A malha do rio não pode ser nula.")
        if river.mesh != null:
            _expect(river.mesh.get_surface_count() > 0, "O rio deve ter geometria.")
            if river.mesh.get_surface_count() > 0:
                var river_arrays: Array = river.mesh.surface_get_arrays(0)
                var river_vertices: PackedVector3Array = river_arrays[Mesh.ARRAY_VERTEX]
                var river_indices: PackedInt32Array = river_arrays[Mesh.ARRAY_INDEX]
                if river_indices.size() >= 3 and river_vertices.size() >= 3:
                    var edge_a: Vector3 = river_vertices[river_indices[1]] - river_vertices[river_indices[0]]
                    var edge_b: Vector3 = river_vertices[river_indices[2]] - river_vertices[river_indices[0]]
                    _expect(edge_a.cross(edge_b).y > 0.0, "A superfície do rio deve estar orientada para cima.")

    var trunks := first_region.get_node_or_null("TreeTrunks") as MultiMeshInstance3D
    _expect(trunks != null, "A região inicial deve gerar vegetação agrupada.")
    if trunks != null:
        _expect(trunks.multimesh != null, "O MultiMesh dos troncos não pode ser nulo.")
        if trunks.multimesh != null:
            _expect(trunks.multimesh.instance_count > 0, "O MultiMesh deve conter árvores.")

    var second_region := Node3D.new()
    second_region.set_script(region_script)
    root.add_child(second_region)
    second_region.call("configure", Vector2i(1, 0), 64.0, 24)
    await process_frame

    var first_edge_height: float = float(first_region.call("_height_at", 64.0, 32.0))
    var second_edge_height: float = float(second_region.call("_height_at", 0.0, 32.0))
    _expect(
        is_equal_approx(first_edge_height, second_edge_height),
        "A altura do terreno deve ser contínua entre duas regiões vizinhas."
    )

    var second_terrain := second_region.get_node_or_null("Terrain") as MeshInstance3D
    if second_terrain != null and second_terrain.mesh != null and second_terrain.mesh.get_surface_count() > 0:
        var second_terrain_arrays: Array = second_terrain.mesh.surface_get_arrays(0)
        var second_terrain_normals: PackedVector3Array = second_terrain_arrays[Mesh.ARRAY_NORMAL]
        var first_boundary_index: int = 16 * 25 + 24
        var second_boundary_index: int = 16 * 25
        if first_terrain_normals.size() > first_boundary_index and second_terrain_normals.size() > second_boundary_index:
            _expect(
                first_terrain_normals[first_boundary_index].distance_to(
                    second_terrain_normals[second_boundary_index]
                ) < 0.0001,
                "As normais devem ser contínuas entre regiões vizinhas."
            )
        else:
            _expect(false, "As duas regiões devem conter normais suficientes para comparar as bordas.")
    else:
        _expect(false, "A região vizinha deve possuir terreno para testar as normais.")

    var landmark_coordinate := Vector2i.ZERO
    var found_landmark_region: bool = false
    for region_x in range(-8, 9):
        for region_z in range(-8, 9):
            var candidate := Vector2i(region_x, region_z)
            var outside_test_streaming_area: bool = candidate.x < 3 or candidate.x > 7 or candidate.y < -3 or candidate.y > 3
            if outside_test_streaming_area and absi(hash(candidate)) % 6 == 0:
                landmark_coordinate = candidate
                found_landmark_region = true
                break
        if found_landmark_region:
            break

    _expect(found_landmark_region, "Deve existir uma coordenada determinística para um ponto de interesse.")
    if found_landmark_region:
        var restored_region := Node3D.new()
        restored_region.set_script(region_script)
        root.add_child(restored_region)
        restored_region.call("configure", landmark_coordinate, 64.0, 24, true)
        await process_frame
        var restored_label := restored_region.get_node_or_null(
            "DiscoveryArea/DiscoveryLabel"
        ) as Label3D
        _expect(restored_label != null, "O ponto de interesse deve criar seu indicador.")
        if restored_label != null:
            _expect(restored_label.visible, "A descoberta deve continuar visível após recarregar a região.")

    var manager_script: Script = load("res://scripts/world/world_manager.gd") as Script
    _expect(manager_script != null, "O script WorldManager deve carregar.")
    if manager_script != null:
        var manager := Node3D.new()
        manager.set_script(manager_script)
        var test_player := CharacterBody3D.new()
        test_player.name = "Player"
        manager.add_child(test_player)
        root.add_child(manager)

        var world_bounds := manager.get_node_or_null("WorldBounds") as Node3D
        var move_forward_event_count: int = InputMap.action_get_events(&"move_forward").size()
        manager.call("_add_key_action", &"move_forward", KEY_W)
        manager.call("_add_key_action", &"move_forward", KEY_W)
        _expect(
            InputMap.action_get_events(&"move_forward").size() == move_forward_event_count,
            "Reinicializar o mapeamento não deve duplicar atalhos de teclado."
        )
        _expect(world_bounds != null, "O mundo deve criar limites físicos.")
        if world_bounds != null:
            _expect(world_bounds.get_child_count() == 4, "O mundo deve possuir quatro paredes de limite.")
            _expect(
                world_bounds.get_node_or_null("NorthBoundary/BoundaryShape") != null,
                "O limite norte deve possuir colisão."
            )
        _expect(
            bool(manager.call("_is_region_inside_world", Vector2i(-32, -32))),
            "A região do canto inicial deve estar dentro do mundo."
        )
        _expect(
            not bool(manager.call("_is_region_inside_world", Vector2i(32, 0))),
            "Regiões além da borda planejada não devem ser carregadas."
        )
        var clamped_coordinate: Vector2i = manager.call(
            "_clamp_region_to_world",
            Vector2i(99, -99)
        )
        _expect(
            clamped_coordinate == Vector2i(31, -32),
            "Coordenadas fora do mapa devem ser limitadas às regiões de borda."
        )

        _expect(_count_regions(manager) == 1, "O gerenciador deve criar a região central imediatamente.")
        manager.call("_load_pending_regions")
        _expect(_count_regions(manager) == 2, "O gerenciador deve carregar no máximo uma região por chamada.")
        manager.call("_load_pending_regions")
        _expect(_count_regions(manager) == 3, "O gerenciador deve continuar a fila incrementalmente.")
        _expect(
            is_equal_approx(float(manager.call("get_planned_world_size_meters")), 4096.0),
            "A dimensão planejada do mundo deve ser 4.096 metros por lado."
        )

        test_player.position = Vector3(320.0, 3.0, 0.0)
        manager.call("_refresh_regions")
        var active_regions: Dictionary = manager.get("_regions")
        var pending_regions: Array = manager.get("_pending_regions")
        _expect(active_regions.size() == 1, "Ao mudar de setor, regiões distantes devem sair do conjunto ativo.")
        _expect(pending_regions.size() == 8, "Ao mudar de setor, a fila deve ser refeita para o novo entorno.")
        manager.call("_load_pending_regions")
        active_regions = manager.get("_regions")
        _expect(active_regions.size() == 2, "O novo entorno deve continuar carregando incrementalmente.")

        if found_landmark_region:
            manager.call("_on_point_of_interest_discovered", landmark_coordinate)
            manager.call("_create_region", landmark_coordinate)
            var region_name: String = "Region_%d_%d" % [
                landmark_coordinate.x,
                landmark_coordinate.y
            ]
            var reloaded_poi: Node3D = manager.get_node_or_null(region_name) as Node3D
            _expect(reloaded_poi != null, "O gerenciador deve recriar a região descoberta.")
            if reloaded_poi != null:
                var persistent_label := reloaded_poi.get_node_or_null(
                    "DiscoveryArea/DiscoveryLabel"
                ) as Label3D
                _expect(persistent_label != null, "A região recriada deve conter o indicador.")
                if persistent_label != null:
                    _expect(persistent_label.visible, "O gerenciador deve restaurar o estado de descoberta.")

    var player_script: Script = load("res://scripts/player/exploration_player.gd") as Script
    var config_script: Script = load("res://scripts/player/player_movement_config.gd") as Script
    var detector_script: Script = load("res://scripts/player/traversal_detector.gd") as Script
    _expect(player_script != null, "O controlador de movimentação deve carregar.")
    _expect(config_script != null, "A configuração de movimentação deve carregar.")
    _expect(detector_script != null, "O detector de obstáculos deve carregar.")

    if player_script != null and config_script != null and detector_script != null:
        var parkour_player := CharacterBody3D.new()
        parkour_player.name = "ParkourPlayerSmokeTest"
        parkour_player.set_script(player_script)
        var player_collision := CollisionShape3D.new()
        var player_capsule := CapsuleShape3D.new()
        player_capsule.radius = 0.42
        player_capsule.height = 1.8
        player_collision.shape = player_capsule
        parkour_player.add_child(player_collision)
        var player_visual := Node3D.new()
        player_visual.name = "Visual"
        parkour_player.add_child(player_visual)
        var detector_node := Node3D.new()
        detector_node.name = "TraversalDetector"
        detector_node.set_script(detector_script)
        parkour_player.add_child(detector_node)
        root.add_child(parkour_player)
        await process_frame

        _expect(parkour_player.get("movement_config") != null, "O controlador deve criar a configuração padrão.")
        _expect(InputMap.has_action("sprint"), "A ação sprint deve ser registrada.")
        _expect(InputMap.has_action("slide"), "A ação slide deve ser registrada.")
        _expect(InputMap.has_action("parkour"), "A ação parkour deve ser registrada.")
        var movement_config: Resource = parkour_player.get("movement_config") as Resource
        if movement_config != null:
            _expect(
                float(movement_config.get("coyote_time")) > 0.0,
                "Coyote Time deve possuir uma janela positiva."
            )
        parkour_player.queue_free()

    if _failures == 0:
        print("WORLD AND PARKOUR TESTS: PASS")
        quit(0)
    else:
        push_error("WORLD REGION TESTS: %d falha(s)." % _failures)
        quit(1)

func _expect(condition: bool, message: String) -> void:
    if not condition:
        _failures += 1
        push_error(message)

func _count_regions(parent: Node) -> int:
    var region_count: int = 0
    for child in parent.get_children():
        if child.name.begins_with("Region_"):
            region_count += 1
    return region_count
