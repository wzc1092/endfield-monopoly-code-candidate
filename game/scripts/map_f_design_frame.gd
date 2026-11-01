class_name MapFDesignFrame
extends Control

## Presentation-only design space. Background marks use native drawing.
const DESIGN_SIZE := Vector2(1920, 1080)

var _background_texture: Texture2D
var backdrop_enabled: bool = true

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_PASS
    set_anchors_preset(Control.PRESET_TOP_LEFT)
    size = DESIGN_SIZE
    var host := get_parent() as Control
    if host != null and not host.resized.is_connected(fit):
        host.resized.connect(fit)
    fit()
    queue_redraw()

func fit() -> void:
    var host := get_parent() as Control
    if host == null:
        return
    var available := host.size
    if available.x <= 0.0 or available.y <= 0.0:
        return
    var factor := minf(available.x / DESIGN_SIZE.x, available.y / DESIGN_SIZE.y)
    size = DESIGN_SIZE
    scale = Vector2.ONE * factor
    position = (available - DESIGN_SIZE * factor) * 0.5

func _draw() -> void:
    if not backdrop_enabled:
        return
    draw_rect(Rect2(Vector2.ZERO, DESIGN_SIZE), Color("171b1e"))
    draw_colored_polygon(PackedVector2Array([
        Vector2(0, 0), Vector2(672, 0), Vector2(448, 224), Vector2(0, 224),
    ]), Color("1b2024"))
    draw_colored_polygon(PackedVector2Array([
        Vector2(1456, 852), Vector2(1920, 852), Vector2(1920, 1080), Vector2(1232, 1080),
    ]), Color("1b2024"))
    var grid := Color(0.67, 0.73, 0.77, 0.055)
    var major := Color(0.67, 0.73, 0.77, 0.095)
    for index in range(27):
        var x: float = float(index) * 72.0
        draw_line(Vector2(x, 0), Vector2(x, 1080), major if index % 4 == 0 else grid, 1.0)
    for index in range(16):
        var y: float = float(index) * 72.0
        draw_line(Vector2(0, y), Vector2(1920, y), major if index % 4 == 0 else grid, 1.0)
    var hatch := Color(0.70, 0.75, 0.78, 0.07)
    for index in range(12):
        var offset: float = float(index) * 18.0
        draw_line(Vector2(16 + offset, 132), Vector2(112 + offset, 36), hatch, 1.0)
        draw_line(Vector2(1590 + offset, 1044), Vector2(1686 + offset, 948), hatch, 1.0)
    var edge := Color(0.62, 0.68, 0.72, 0.26)
    var yellow := Color("f5db28")
    var locator := Color(yellow.r, yellow.g, yellow.b, 0.70)
    draw_rect(Rect2(28, 28, 1864, 1024), edge, false, 1.0)
    for index in range(26):
        var x: float = 60.0 + float(index) * 72.0
        var length: float = 12.0 if index % 4 == 0 else 5.0
        draw_line(Vector2(x, 28), Vector2(x, 28 + length), edge, 1.0)
        draw_line(Vector2(x, 1052), Vector2(x, 1052 - length), edge, 1.0)
    for index in range(14):
        var y: float = 64.0 + float(index) * 72.0
        var length: float = 12.0 if index % 4 == 0 else 5.0
        draw_line(Vector2(28, y), Vector2(28 + length, y), edge, 1.0)
        draw_line(Vector2(1892, y), Vector2(1892 - length, y), edge, 1.0)
    for corner in [Vector2(28, 28), Vector2(1892, 28), Vector2(28, 1052), Vector2(1892, 1052)]:
        var point: Vector2 = corner
        var dx: float = 1.0 if point.x < DESIGN_SIZE.x * 0.5 else -1.0
        var dy: float = 1.0 if point.y < DESIGN_SIZE.y * 0.5 else -1.0
        draw_line(point, point + Vector2(dx * 44, 0), locator, 2.0)
        draw_line(point, point + Vector2(0, dy * 28), locator, 2.0)
        draw_rect(Rect2(point + Vector2(dx * 54, dy * 6) - Vector2(2, 2), Vector2(4, 4)), locator)
    # Alignment marks leave primary content to children.
    for point in [Vector2(960, 64), Vector2(960, 1016), Vector2(64, 540), Vector2(1856, 540)]:
        var center: Vector2 = point
        draw_line(center - Vector2(7, 0), center + Vector2(7, 0), edge, 1.0)
        draw_line(center - Vector2(0, 7), center + Vector2(0, 7), edge, 1.0)
        draw_rect(Rect2(center - Vector2(1.5, 1.5), Vector2(3, 3)), locator)

func _draw_mechanical_rosette(center: Vector2, radius: float, colour: Color) -> void:
    # Compatibility entry now draws a technical reticle.
    draw_arc(center, radius, 0.0, TAU, 48, colour, 1.0, true)
    for index in range(4):
        var angle: float = float(index) * PI * 0.5
        var direction := Vector2(cos(angle), sin(angle))
        draw_line(center + direction * (radius - 4.0), center + direction * (radius + 6.0), colour, 1.0)

func _make_backdrop_texture() -> Texture2D:
    # Retained callable; active background uses _draw(), without paper texture.
    var image := Image.create(1, 1, false, Image.FORMAT_RGB8)
    image.fill(Color("171b1e"))
    return ImageTexture.create_from_image(image)

