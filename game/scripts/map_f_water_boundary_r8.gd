extends RefCounted

## Material data only. The caller supplies the same polygon used by its mesh.
## No geometry, transforms, normals, collision, road or scene visibility writes.
const RESOLUTION: int = 160
static var _cache: Dictionary = {}

static func apply_polygon(material: ShaderMaterial, polygon: PackedVector2Array, width: float) -> void:
    if polygon.size() < 3 or width <= 0.0:
        return
    var key: String = str(polygon) + ":" + str(width)
    if not _cache.has(key):
        _cache[key] = _make_distance_map(polygon, width)
    var data: Dictionary = _cache[key]
    material.set_shader_parameter("shore_enabled", true)
    material.set_shader_parameter("shore_distance", data.texture)
    material.set_shader_parameter("shore_domain", data.domain)
    material.set_shader_parameter("shore_texture_size", Vector2(RESOLUTION, RESOLUTION))

static func _make_distance_map(polygon: PackedVector2Array, width: float) -> Dictionary:
    var low: Vector2 = polygon[0]
    var high: Vector2 = polygon[0]
    for point: Vector2 in polygon:
        low = low.min(point)
        high = high.max(point)
    var size: Vector2 = (high - low).max(Vector2(0.0001, 0.0001))
    # Bounds provide texture coordinates only; every texel measures actual edges.
    var edge_starts: PackedVector2Array = polygon
    var edge_vectors: PackedVector2Array = PackedVector2Array()
    var inverse_lengths: PackedFloat32Array = PackedFloat32Array()
    for edge: int in range(polygon.size()):
        var vector: Vector2 = polygon[(edge + 1) % polygon.size()] - polygon[edge]
        edge_vectors.append(vector)
        inverse_lengths.append(1.0 / maxf(vector.length_squared(), 0.00000001))
    var image: Image = Image.create(RESOLUTION, RESOLUTION, false, Image.FORMAT_RGB8)
    for y: int in range(RESOLUTION):
        for x: int in range(RESOLUTION):
            var point: Vector2 = low + size * Vector2(float(x), float(y)) / float(RESOLUTION - 1)
            var closest_squared: float = width * width
            for edge: int in range(polygon.size()):
                var relative: Vector2 = point - edge_starts[edge]
                var along: float = clampf(relative.dot(edge_vectors[edge]) * inverse_lengths[edge], 0.0, 1.0)
                var offset: Vector2 = relative - edge_vectors[edge] * along
                closest_squared = minf(closest_squared, offset.length_squared())
            var value: float = clampf(sqrt(closest_squared) / width, 0.0, 1.0)
            image.set_pixel(x, y, Color(value, value, value, 1.0))
    return {"texture": ImageTexture.create_from_image(image), "domain": Vector4(low.x, low.y, size.x, size.y)}
