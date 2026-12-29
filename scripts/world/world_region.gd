extends Node3D
class_name WorldRegion

var _coordinate: Vector2i
var _region_size: float
var _resolution: int

func configure(coordinate: Vector2i, region_size: float, resolution: int) -> void:
    _coordinate = coordinate
    _region_size = region_size
    _resolution = maxi(4, resolution)
    _build_terrain()
    _build_landmarks()

func _height_at(x: float, z: float) -> float:
    var world_x: float = float(_coordinate.x) * _region_size + x
    var world_z: float = float(_coordinate.y) * _region_size + z
    var broad: float = sin(world_x * 0.035) * 1.8
    var detail: float = cos(world_z * 0.052) * 0.8
    var rolling: float = sin((world_x + world_z) * 0.021) * 1.2
    return broad + detail + rolling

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

func _terrain_vertex_color(world_x: float, world_z: float) -> Color:
    var variation: float = (sin(world_x * 0.11) + cos(world_z * 0.09)) * 0.5
    var detail: float = sin((world_x - world_z) * 0.045) * 0.12
    var blend: float = clampf(0.5 + variation * 0.22 + detail, 0.0, 1.0)
    var dark_green := Color(0.19, 0.34, 0.20)
    var light_green := Color(0.34, 0.46, 0.25)
    return dark_green.lerp(light_green, blend)

func _build_collision_faces(vertices: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
    var faces := PackedVector3Array()
    for index: int in indices:
        faces.append(vertices[index])
    return faces

func _build_landmarks() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(_coordinate)

    for index in range(5):
        var landmark := MeshInstance3D.new()
        landmark.name = "Rock_%d" % index
        var rock_radius: float = rng.randf_range(0.7, 1.8)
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
        var rock_height: float = _height_at(px, pz)
        landmark.position = Vector3(px, rock_height + 0.4, pz)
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
