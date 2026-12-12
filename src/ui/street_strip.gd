class_name StreetStrip
extends Control
## The street the building stands on: kerb, lit shopfronts, a tree, a parked
## car. This is what stops the tower from reading as a list floating in space.

var light: UILight = UILight.new()
var calendar_year: int = 1972
var texture: Texture2D
## File is 2160x420, drawn 1080x210; the strip keeps that ratio at its own width.
const STREET_RATIO := 420.0 / 2160.0


func _ready() -> void:
    custom_minimum_size = Vector2(0, 128)
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    resized.connect(queue_redraw)


func set_texture(tex: Texture2D) -> void:
    if texture == tex:
        return
    texture = tex
    queue_redraw()


func setup(p_light: UILight, year: int) -> void:
    light = p_light
    calendar_year = year
    queue_redraw()


func _draw() -> void:
    var w := size.x
    var h := size.y
    if texture != null:
        var painted := w * STREET_RATIO
        draw_texture_rect(texture, Rect2(0, h - painted, w, painted), false)
        return
    var kerb := h * 0.42
    draw_rect(Rect2(0, kerb, w, h - kerb), Color("#4d4239"), true)
    draw_rect(Rect2(0, kerb, w, 8), Color("#c0ab92"), true)
    draw_rect(Rect2(0, kerb + 8, w, h * 0.10), Color("#8c7a68"), true)
    draw_rect(Rect2(0, h - 16, w, 16), Color(light.wall_shade, 0.5), true)

    draw_rect(Rect2(0, 0, w * 0.22, kerb), Color(light.wall, 0.90), true)
    draw_rect(Rect2(w * 0.24, h * 0.10, w * 0.14, kerb - h * 0.10), Color(light.wall_shade, 0.75), true)
    var glass := Rect2(w * 0.03, h * 0.16, w * 0.15, kerb - h * 0.24)
    draw_rect(glass, light.pane(false), true)
    draw_rect(glass, Color(UITheme.INK, 0.25), false, 3.0)
    draw_rect(Rect2(w * 0.03, h * 0.10, w * 0.15, h * 0.05), Color(UITheme.BRICK, 0.8), true)

    var trunk := Vector2(w * 0.62, kerb)
    draw_rect(Rect2(trunk.x - 5.0, trunk.y - h * 0.24, 10.0, h * 0.24), Color("#5c4630"), true)
    var leaf := Color(UITheme.OLIVE, 0.85).lerp(light.window_glow, 0.18)
    draw_circle(Vector2(trunk.x, trunk.y - h * 0.30), h * 0.17, leaf)
    draw_circle(Vector2(trunk.x - h * 0.10, trunk.y - h * 0.22), h * 0.11, leaf)
    draw_circle(Vector2(trunk.x + h * 0.11, trunk.y - h * 0.23), h * 0.10, leaf)

    var car := Rect2(w * 0.76, kerb - h * 0.17, w * 0.19, h * 0.17)
    draw_rect(car, Color(UITheme.TEAL, 0.75), true)
    draw_rect(Rect2(car.position.x + car.size.x * 0.16, car.position.y - h * 0.08, car.size.x * 0.62, h * 0.09),
        Color(UITheme.TEAL.darkened(0.15), 0.8), true)
    draw_circle(Vector2(car.position.x + car.size.x * 0.22, car.position.y + car.size.y), h * 0.05, Color(UITheme.INK, 0.6))
    draw_circle(Vector2(car.position.x + car.size.x * 0.78, car.position.y + car.size.y), h * 0.05, Color(UITheme.INK, 0.6))
