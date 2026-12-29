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
    var indices := PackedInt32Array()
    var step_size: float = _region_size / float(_resolution)
    for z in range(_resolution + 1):
        for x in range(_resolution + 1):
            var local_x: float = float(x) * step_size
            var local_z: float = float(z) * step_size
            vertices.append(Vector3(local_x, _height_at(local_x, local_z), local_z))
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
    material.albedo_color = _terrain_color()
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

func _build_collision_faces(vertices: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
    var faces := PackedVector3Array()
    for index: int in indices:
        faces.append(vertices[index])
    return faces

func _terrain_color() -> Color:
    var selector: int = absi(_coordinate.x * 17 + _coordinate.y * 31) % 3
    if selector == 0:
        return Color(0.22, 0.39, 0.24)
    if selector == 1:
        return Color(0.27, 0.43, 0.26)
    return Color(0.31, 0.44, 0.27)

func _build_landmarks() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(_coordinate)
    for index in range(5):
        var landmark := MeshInstance3D.new()
        landmark.name = "Rock_%d" % index
        var rock_mesh := SphereMesh.new()
        rock_mesh.radius = rng.randf_range(0.7, 1.8)
        rock_mesh.height = rock_mesh.radius * 1.4
        landmark.mesh = rock_mesh
        var rock_material := StandardMaterial3D.new()
        rock_material.albedo_color = Color(0.34, 0.36, 0.34)
        rock_material.roughness = 1.0
        landmark.material_override = rock_material
        var px: float = rng.randf_range(6.0, _region_size - 6.0)
        var pz: float = rng.randf_range(6.0, _region_size - 6.0)
        landmark.position = Vector3(px, _height_at(px, pz) + 0.4, pz)
        add_child(landmark)
