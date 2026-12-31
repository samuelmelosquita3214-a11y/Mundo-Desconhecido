extends Node3D
class_name WorldRegion

signal point_of_interest_discovered(region_coordinate: Vector2i)

enum Biome {
    MEADOW,
    FOREST,
    DRYLAND,
    HIGHLAND
}

var _coordinate: Vector2i
var _region_size: float
var _resolution: int
var _biome: Biome = Biome.MEADOW
var _lake_centers: Array[Vector2] = []
var _lake_radii: Array[float] = []

func configure(
    coordinate: Vector2i,
    region_size: float,
    resolution: int,
    already_discovered: bool = false
) -> void:
    _coordinate = coordinate
    _region_size = region_size
    _resolution = maxi(8, resolution)
    _biome = _get_biome_at(
        float(coordinate.x) * region_size + region_size * 0.5,
        float(coordinate.y) * region_size + region_size * 0.5
    )
    _prepare_nearby_lakes()
    _build_terrain()
    _build_river()
    _build_lakes()
    _build_landmarks()
    _build_vegetation()
    _build_points_of_interest(already_discovered)

func _height_at(x: float, z: float) -> float:
    var world_x: float = float(_coordinate.x) * _region_size + x
    var world_z: float = float(_coordinate.y) * _region_size + z
    var broad: float = sin(world_x * 0.012) * 3.2
    var detail: float = cos(world_z * 0.019) * 1.1
    var rolling: float = sin((world_x + world_z) * 0.008) * 3.0
    var cross_slope: float = cos((world_x - world_z) * 0.006) * 2.0
    var mountain_zone: float = _smooth_range(
        sin(world_x * 0.0024 + cos(world_z * 0.0021)),
        0.18,
        0.82
    )
    var ridge_wave: float = sin(world_x * 0.018 + cos(world_z * 0.013) * 1.4)
    var ridge_profile: float = 1.0 - absf(ridge_wave)
    var mountain_lift: float = pow(ridge_profile, 2.0) * mountain_zone * 12.0
    var height: float = broad + detail + rolling + cross_slope + mountain_lift

    var river_distance: float = absf(world_z - _river_center_z(world_x))
    var river_cut: float = 1.7 * (1.0 - _smooth_range(river_distance, 2.0, 7.0))
    height -= river_cut

    var world_point := Vector2(world_x, world_z)
    for lake_index in range(_lake_centers.size()):
        var lake_distance: float = world_point.distance_to(_lake_centers[lake_index])
        var lake_influence: float = 1.0 - _smooth_range(
            lake_distance,
            _lake_radii[lake_index] * 0.72,
            _lake_radii[lake_index]
        )
        height -= lake_influence * 2.2

    return height

func _river_center_z(world_x: float) -> float:
    return sin(world_x * 0.004) * 18.0 + sin(world_x * 0.017) * 5.0


func _prepare_nearby_lakes() -> void:
    _lake_centers.clear()
    _lake_radii.clear()

    for region_x in range(_coordinate.x - 1, _coordinate.x + 2):
        for region_z in range(_coordinate.y - 1, _coordinate.y + 2):
            var lake_coordinate := Vector2i(region_x, region_z)
            var lake_seed: int = absi(hash(lake_coordinate))
            if lake_seed % 11 != 0:
                continue

            var rng := RandomNumberGenerator.new()
            rng.seed = lake_seed ^ 0x6A21
            var center_x: float = float(region_x) * _region_size + _region_size * 0.5 + rng.randf_range(-12.0, 12.0)
            var center_z: float = float(region_z) * _region_size + _region_size * 0.5 + rng.randf_range(-12.0, 12.0)
            _lake_centers.append(Vector2(center_x, center_z))
            _lake_radii.append(rng.randf_range(8.0, 12.0))

func _build_river() -> void:
    var vertices := PackedVector3Array()
    var normals := PackedVector3Array()
    var indices := PackedInt32Array()
    var segment_count: int = maxi(32, _resolution * 2)
    var step_size: float = _region_size / float(segment_count)
    var river_half_width: float = 2.4

    for segment in range(segment_count):
        var local_x0: float = float(segment) * step_size
        var local_x1: float = float(segment + 1) * step_size
        var world_x0: float = float(_coordinate.x) * _region_size + local_x0
        var world_x1: float = float(_coordinate.x) * _region_size + local_x1
        var center_z0: float = _river_center_z(world_x0) - float(_coordinate.y) * _region_size
        var center_z1: float = _river_center_z(world_x1) - float(_coordinate.y) * _region_size

        var left_z0: float = clampf(center_z0 - river_half_width, 0.0, _region_size)
        var right_z0: float = clampf(center_z0 + river_half_width, 0.0, _region_size)
        var left_z1: float = clampf(center_z1 - river_half_width, 0.0, _region_size)
        var right_z1: float = clampf(center_z1 + river_half_width, 0.0, _region_size)

        if right_z0 - left_z0 < 0.1 or right_z1 - left_z1 < 0.1:
            continue

        var base_index: int = vertices.size()
        var water_y0: float = _height_at(local_x0, center_z0) + 0.12
        var water_y1: float = _height_at(local_x1, center_z1) + 0.12
        vertices.append(Vector3(local_x0, water_y0, left_z0))
        vertices.append(Vector3(local_x0, water_y0, right_z0))
        vertices.append(Vector3(local_x1, water_y1, left_z1))
        vertices.append(Vector3(local_x1, water_y1, right_z1))
        for normal_index in range(4):
            normals.append(Vector3.UP)
        indices.append_array(PackedInt32Array([
            base_index,
            base_index + 1,
            base_index + 2,
            base_index + 1,
            base_index + 3,
            base_index + 2
        ]))

    if vertices.is_empty():
        return

    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_INDEX] = indices
    var river_mesh := ArrayMesh.new()
    river_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

    var river := MeshInstance3D.new()
    river.name = "River"
    river.mesh = river_mesh
    var water_material := StandardMaterial3D.new()
    water_material.albedo_color = Color(0.12, 0.34, 0.48)
    water_material.roughness = 0.24
    water_material.metallic = 0.04
    river.material_override = water_material
    add_child(river)

func _build_lakes() -> void:
    for lake_index in range(_lake_centers.size()):
        var lake_center: Vector2 = _lake_centers[lake_index]
        var region_origin := Vector2(
            float(_coordinate.x) * _region_size,
            float(_coordinate.y) * _region_size
        )
        var local_center: Vector2 = lake_center - region_origin
        if local_center.x < 0.0 or local_center.x >= _region_size:
            continue
        if local_center.y < 0.0 or local_center.y >= _region_size:
            continue

        var lake_radius: float = _lake_radii[lake_index] * 0.68
        var lake := MeshInstance3D.new()
        lake.name = "Lake_%d" % lake_index
        var lake_mesh := CylinderMesh.new()
        lake_mesh.top_radius = lake_radius
        lake_mesh.bottom_radius = lake_radius
        lake_mesh.height = 0.06
        lake_mesh.radial_segments = 24
        lake.mesh = lake_mesh
        lake.position = Vector3(
            local_center.x,
            _height_at(local_center.x, local_center.y) + 0.12,
            local_center.y
        )
        var water_material := StandardMaterial3D.new()
        water_material.albedo_color = Color(0.10, 0.31, 0.43)
        water_material.roughness = 0.2
        water_material.metallic = 0.03
        lake.material_override = water_material
        add_child(lake)

func _build_terrain() -> void:
    var vertices := PackedVector3Array()
    var normals := PackedVector3Array()
    var colors := PackedColorArray()
    var indices := PackedInt32Array()
    var step_size: float = _region_size / float(_resolution)
    # Vértices e normais compartilham a mesma amostra de altura.
    # A borda extra permite calcular normais sem repetir a função trigonométrica.
    var sample_side: int = _resolution + 3
    var height_samples: PackedFloat32Array = PackedFloat32Array()
    height_samples.resize(sample_side * sample_side)
    for sample_z: int in range(sample_side):
        var sample_local_z: float = float(sample_z - 1) * step_size
        for sample_x: int in range(sample_side):
            var sample_local_x: float = float(sample_x - 1) * step_size
            var height_sample_index: int = sample_z * sample_side + sample_x
            height_samples[height_sample_index] = _height_at(sample_local_x, sample_local_z)

    for z in range(_resolution + 1):
        for x in range(_resolution + 1):
            var local_x: float = float(x) * step_size
            var local_z: float = float(z) * step_size
            var world_x: float = float(_coordinate.x) * _region_size + local_x
            var world_z: float = float(_coordinate.y) * _region_size + local_z
            var vertex_sample_index: int = (z + 1) * sample_side + x + 1
            var center_height: float = height_samples[vertex_sample_index]
            vertices.append(Vector3(local_x, center_height, local_z))
            var left_height: float = height_samples[vertex_sample_index - 1]
            var right_height: float = height_samples[vertex_sample_index + 1]
            var near_height: float = height_samples[vertex_sample_index - sample_side]
            var far_height: float = height_samples[vertex_sample_index + sample_side]
            var terrain_normal := Vector3(
                left_height - right_height,
                step_size * 2.0,
                near_height - far_height
            ).normalized()
            normals.append(terrain_normal)
            colors.append(_terrain_vertex_color(world_x, world_z))

    for z in range(_resolution):
        for x in range(_resolution):
            var a: int = z * (_resolution + 1) + x
            var b: int = a + 1
            var c: int = a + _resolution + 1
            var d: int = c + 1
            indices.append(a)
            indices.append(c)
            indices.append(b)
            indices.append(b)
            indices.append(c)
            indices.append(d)

    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_COLOR] = colors
    arrays[Mesh.ARRAY_INDEX] = indices

    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

    var terrain := MeshInstance3D.new()
    terrain.name = "Terrain"
    terrain.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = Color.WHITE
    material.vertex_color_use_as_albedo = true
    material.roughness = 1.0
    terrain.material_override = material
    add_child(terrain)

    var body := StaticBody3D.new()
    body.name = "TerrainCollision"
    var collision := CollisionShape3D.new()
    collision.name = "TerrainShape"
    var shape := ConcavePolygonShape3D.new()
    shape.set_faces(_build_collision_faces(vertices, indices))
    collision.shape = shape
    body.add_child(collision)
    add_child(body)

func _biome_signal(world_x: float, world_z: float) -> float:
    var continental: float = sin(world_x * 0.006 + cos(world_z * 0.004))
    var regional: float = cos((world_x - world_z) * 0.009) * 0.45
    return continental + regional

func _get_biome_at(world_x: float, world_z: float) -> Biome:
    var signal_value: float = _biome_signal(world_x, world_z)
    var elevation_signal: float = sin(world_x * 0.013 + cos(world_z * 0.017))
    if elevation_signal > 0.58:
        return Biome.HIGHLAND
    if signal_value > 0.48:
        return Biome.FOREST
    if signal_value < -0.52:
        return Biome.DRYLAND
    return Biome.MEADOW

func _terrain_vertex_color(world_x: float, world_z: float) -> Color:
    var signal_value: float = _biome_signal(world_x, world_z)
    var detail: float = (sin(world_x * 0.11) + cos(world_z * 0.09)) * 0.5
    var meadow := Color(0.34, 0.46, 0.25)
    var forest := Color(0.16, 0.31, 0.18)
    var dryland := Color(0.52, 0.43, 0.25)
    var highland := Color(0.39, 0.41, 0.36)
    var color := meadow

    var forest_blend: float = _smooth_range(signal_value, 0.20, 0.78)
    var dry_blend: float = _smooth_range(-signal_value, 0.20, 0.82)
    var elevation_signal: float = sin(world_x * 0.013 + cos(world_z * 0.017))
    var high_blend: float = _smooth_range(elevation_signal, 0.40, 0.78)

    color = color.lerp(forest, forest_blend)
    color = color.lerp(dryland, dry_blend * (1.0 - forest_blend))
    color = color.lerp(highland, high_blend)
    var brightness: float = 1.0 + detail * 0.055
    return Color(
        clampf(color.r * brightness, 0.0, 1.0),
        clampf(color.g * brightness, 0.0, 1.0),
        clampf(color.b * brightness, 0.0, 1.0),
        1.0
    )

func _smooth_range(value: float, lower: float, upper: float) -> float:
    var t: float = clampf((value - lower) / (upper - lower), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)

func _build_collision_faces(vertices: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
    var faces := PackedVector3Array()
    for index: int in indices:
        faces.append(vertices[index])
    return faces

func _build_landmarks() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(_coordinate)

    var rock_count: int = 7 if _biome == Biome.HIGHLAND else 4
    if _biome == Biome.FOREST:
        rock_count = 2

    for index in range(rock_count):
        var rock_radius: float = rng.randf_range(0.7, 1.8)
        var landmark := MeshInstance3D.new()
        landmark.name = "Rock_%d" % index
        var rock_mesh := SphereMesh.new()
        rock_mesh.radius = rock_radius
        rock_mesh.height = rock_radius * 1.4
        landmark.mesh = rock_mesh

        var rock_material := StandardMaterial3D.new()
        rock_material.albedo_color = Color(0.34, 0.36, 0.34)
        rock_material.roughness = 1.0
        landmark.material_override = rock_material

        var px: float = rng.randf_range(6.0, _region_size - 6.0)
        var pz: float = rng.randf_range(6.0, _region_size - 6.0)
        landmark.position = Vector3(px, _height_at(px, pz) + 0.4, pz)
        add_child(landmark)

        var rock_body := StaticBody3D.new()
        rock_body.name = "RockCollision_%d" % index
        rock_body.position = landmark.position
        var rock_collision := CollisionShape3D.new()
        var rock_shape := SphereShape3D.new()
        rock_shape.radius = rock_radius * 0.7
        rock_collision.shape = rock_shape
        rock_body.add_child(rock_collision)
        add_child(rock_body)

func _build_vegetation() -> void:
    var tree_count: int = 0
    match _biome:
        Biome.FOREST:
            tree_count = 14
        Biome.MEADOW:
            tree_count = 5
        Biome.DRYLAND:
            tree_count = 1
        Biome.HIGHLAND:
            tree_count = 2

    if tree_count <= 0:
        return

    var rng := RandomNumberGenerator.new()
    rng.seed = hash(_coordinate) ^ 0x45A17

    var trunk_mesh := CylinderMesh.new()
    trunk_mesh.top_radius = 0.12
    trunk_mesh.bottom_radius = 0.20
    trunk_mesh.height = 2.4
    var canopy_mesh := SphereMesh.new()
    canopy_mesh.radius = 0.85
    canopy_mesh.height = 1.8

    var trunk_material := StandardMaterial3D.new()
    trunk_material.albedo_color = Color(0.25, 0.16, 0.09)
    trunk_material.roughness = 1.0
    var canopy_material := StandardMaterial3D.new()
    canopy_material.albedo_color = Color(0.12, 0.29, 0.15) if _biome == Biome.FOREST else Color(0.29, 0.37, 0.20)
    canopy_material.roughness = 1.0

    var trunks := _create_multimesh("TreeTrunks", trunk_mesh, trunk_material, tree_count)
    var canopies := _create_multimesh("TreeCanopies", canopy_mesh, canopy_material, tree_count)

    for index in range(tree_count):
        var px: float = rng.randf_range(5.0, _region_size - 5.0)
        var pz: float = rng.randf_range(5.0, _region_size - 5.0)
        var ground_y: float = _height_at(px, pz)
        var tree_scale: float = rng.randf_range(0.75, 1.25)
        var trunk_transform := Transform3D(
            Basis().scaled(Vector3(tree_scale, tree_scale, tree_scale)),
            Vector3(px, ground_y + 1.2 * tree_scale, pz)
        )
        var canopy_transform := Transform3D(
            Basis().scaled(Vector3(tree_scale, tree_scale, tree_scale)),
            Vector3(px, ground_y + 2.65 * tree_scale, pz)
        )
        trunks.multimesh.set_instance_transform(index, trunk_transform)
        canopies.multimesh.set_instance_transform(index, canopy_transform)

func _create_multimesh(
    node_name: String,
    mesh: Mesh,
    material: Material,
    instance_count: int
) -> MultiMeshInstance3D:
    var multimesh := MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = mesh
    multimesh.instance_count = instance_count
    multimesh.custom_aabb = AABB(
        Vector3(0.0, -12.0, 0.0),
        Vector3(_region_size, 40.0, _region_size)
    )
    var instance := MultiMeshInstance3D.new()
    instance.name = node_name
    instance.multimesh = multimesh
    instance.material_override = material
    add_child(instance)
    return instance

func _build_points_of_interest(already_discovered: bool) -> void:
    var region_hash: int = absi(hash(_coordinate))
    if region_hash % 6 != 0:
        return

    var rng := RandomNumberGenerator.new()
    rng.seed = region_hash ^ 0x1937
    var center_x: float = _region_size * 0.5 + rng.randf_range(-8.0, 8.0)
    var center_z: float = _region_size * 0.5 + rng.randf_range(-8.0, 8.0)
    var base_y: float = _height_at(center_x, center_z)
    var ruin_material := StandardMaterial3D.new()
    ruin_material.albedo_color = Color(0.43, 0.42, 0.36)
    ruin_material.roughness = 1.0

    var structure_variant: int = rng.randi_range(0, 2)
    match structure_variant:
        0:
            _add_ruin_block("Ruin_Left", Vector3(center_x - 2.0, base_y + 1.1, center_z), Vector3(0.65, 2.2, 0.65), ruin_material)
            _add_ruin_block("Ruin_Right", Vector3(center_x + 2.0, base_y + 1.1, center_z), Vector3(0.65, 2.2, 0.65), ruin_material)
            _add_ruin_block("Ruin_Top", Vector3(center_x, base_y + 2.3, center_z), Vector3(4.6, 0.55, 0.8), ruin_material)
        1:
            for pillar_index in range(5):
                var angle: float = TAU * float(pillar_index) / 5.0
                var pillar_x: float = center_x + cos(angle) * 3.0
                var pillar_z: float = center_z + sin(angle) * 3.0
                _add_ruin_block(
                    "StoneCircle_%d" % pillar_index,
                    Vector3(pillar_x, base_y + 0.9, pillar_z),
                    Vector3(0.65, 1.8, 0.65),
                    ruin_material
                )
        2:
            for level in range(3):
                var horizontal_offset: float = 0.25 if level % 2 == 1 else 0.0
                _add_ruin_block(
                    "RuinTower_%d" % level,
                    Vector3(center_x + horizontal_offset, base_y + 0.7 + float(level) * 1.25, center_z),
                    Vector3(1.35, 1.35, 1.35),
                    ruin_material
                )
            _add_ruin_block(
                "RuinTower_Fallen",
                Vector3(center_x + 2.0, base_y + 0.45, center_z + 1.0),
                Vector3(2.2, 0.45, 0.65),
                ruin_material
            )

    var discovery_area := Area3D.new()
    discovery_area.name = "DiscoveryArea"
    discovery_area.position = Vector3(center_x, base_y, center_z)
    discovery_area.collision_layer = 0
    discovery_area.collision_mask = 1

    var area_shape := CollisionShape3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = 4.5
    area_shape.shape = sphere
    discovery_area.add_child(area_shape)

    var discovery_label := Label3D.new()
    discovery_label.name = "DiscoveryLabel"
    discovery_label.text = "LOCAL DESCOBERTO"
    discovery_label.position = Vector3(0.0, 4.0, 0.0)
    discovery_label.font_size = 48
    discovery_label.outline_size = 8
    discovery_label.visible = already_discovered
    discovery_area.add_child(discovery_label)

    discovery_area.body_entered.connect(
        _on_point_of_interest_body_entered.bind(discovery_label)
    )
    add_child(discovery_area)

func _on_point_of_interest_body_entered(body: Node3D, discovery_label: Label3D) -> void:
    if not body is CharacterBody3D or discovery_label.visible:
        return
    discovery_label.visible = true
    point_of_interest_discovered.emit(_coordinate)

func _add_ruin_block(
    node_name: String,
    block_position: Vector3,
    block_size: Vector3,
    material: Material
) -> void:
    var block := MeshInstance3D.new()
    block.name = node_name
    var box := BoxMesh.new()
    box.size = block_size
    block.mesh = box
    block.material_override = material
    block.position = block_position
    add_child(block)

    var body := StaticBody3D.new()
    body.name = node_name + "_Collision"
    body.position = block_position
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = block_size
    collision.shape = shape
    body.add_child(collision)
    add_child(body)
