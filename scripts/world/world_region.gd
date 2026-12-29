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

func configure(coordinate: Vector2i, region_size: float, resolution: int) -> void:
    _coordinate = coordinate
    _region_size = region_size
    _resolution = maxi(8, resolution)
    _biome = _get_biome_at(
        float(coordinate.x) * region_size + region_size * 0.5,
        float(coordinate.y) * region_size + region_size * 0.5
    )
    _build_terrain()
    _build_landmarks()
    _build_vegetation()
    _build_points_of_interest()

func _height_at(x: float, z: float) -> float:
    var world_x: float = float(_coordinate.x) * _region_size + x
    var world_z: float = float(_coordinate.y) * _region_size + z
    var broad: float = sin(world_x * 0.035) * 1.8
    var detail: float = cos(world_z * 0.052) * 0.8
    var rolling: float = sin((world_x + world_z) * 0.021) * 1.2
    var ridge_signal: float = sin((world_x * 0.013) + cos(world_z * 0.017))
    var highland_lift: float = maxf(0.0, ridge_signal - 0.25) * 3.2
    return broad + detail + rolling + highland_lift

func _build_terrain() -> void:
    var vertices := PackedVector3Array()
    var colors := PackedColorArray()
    var indices := PackedInt32Array()
    var step_size: float = _region_size / float(_resolution)

    for z in range(_resolution + 1):
        for x in range(_resolution + 1):
            var local_x: float = float(x) * step_size
            var local_z: float = float(z) * step_size
            var world_x: float = float(_coordinate.x) * _region_size + local_x
            var world_z: float = float(_coordinate.y) * _region_size + local_z
            vertices.append(Vector3(local_x, _height_at(local_x, local_z), local_z))
            colors.append(_terrain_vertex_color(world_x, world_z))

    for z in range(_resolution):
        for x in range(_resolution):
            var a: int = z * (_resolution + 1) + x
            var b: int = a + 1
            var c: int = a + _resolution + 1
            var d: int = c + 1
            indices.append_array(PackedInt32Array([a, c, b, b, c, d]))

    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_COLOR] = colors
    arrays[Mesh.ARRAY_INDEX] = indices

    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var surface_tool := SurfaceTool.new()
    surface_tool.create_from(mesh, 0)
    surface_tool.generate_normals()
    mesh = surface_tool.commit()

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
    var instance := MultiMeshInstance3D.new()
    instance.name = node_name
    instance.multimesh = multimesh
    instance.material_override = material
    add_child(instance)
    return instance

func _build_points_of_interest() -> void:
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

    _add_ruin_block("Ruin_Left", Vector3(center_x - 2.0, base_y + 1.1, center_z), Vector3(0.65, 2.2, 0.65), ruin_material)
    _add_ruin_block("Ruin_Right", Vector3(center_x + 2.0, base_y + 1.1, center_z), Vector3(0.65, 2.2, 0.65), ruin_material)
    _add_ruin_block("Ruin_Top", Vector3(center_x, base_y + 2.3, center_z), Vector3(4.6, 0.55, 0.8), ruin_material)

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
    discovery_label.visible = false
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
