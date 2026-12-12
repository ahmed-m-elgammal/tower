class_name RoofStrip
extends Control
## The roofline: parapet, stair head, water tank, aerial. One extra silhouette
## per decade, so 1972 and 1991 do not have the same roof.

var light: UILight = UILight.new()
var calendar_year: int = 1972
var texture: Texture2D


func _ready() -> void:
    custom_minimum_size = Vector2(0, 92)
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    resized.connect(queue_redraw)


## Painted roof when it has landed; the coded silhouette when it has not.
func set_texture(tex: Texture2D) -> void:
    if texture == tex:
        return
    texture = tex
    custom_minimum_size = Vector2(0, 140) if tex != null else Vector2(0, 92)
    queue_redraw()


func setup(p_light: UILight, year: int) -> void:
    light = p_light
    calendar_year = year
    queue_redraw()


func _draw() -> void:
    var w := size.x
    var h := size.y
    if texture != null:
        draw_texture_rect(texture, Rect2(0, 0, w, h), false)
        return
    var base := h - 10.0
    var ink := Color(light.silhouette, 0.55)
    var dark := Color(light.silhouette, 0.78)
    draw_rect(Rect2(0, base, w, 10), Color(light.wall_shade, 0.5), true)
    draw_rect(Rect2(0, base - 22, w, 22), Color(light.wall, 0.92), true)
    draw_rect(Rect2(0, base - 26, w, 6), Color(UITheme.CREAM, 0.30), true)
    draw_rect(Rect2(w * 0.30, base - 62, w * 0.16, 34), ink, true)
    draw_rect(Rect2(w * 0.34, base - 70, w * 0.08, 9), dark, true)
    draw_rect(Rect2(w * 0.66, base - 56, w * 0.09, 28), ink, true)
    draw_line(Vector2(w * 0.70, base - 56), Vector2(w * 0.70, base - 92), dark, 4.0)
    draw_line(Vector2(w * 0.68, base - 78), Vector2(w * 0.72, base - 78), dark, 3.0)
    if calendar_year >= 1991:
        draw_circle(Vector2(w * 0.22, base - 40), 13.0, dark)
        draw_line(Vector2(w * 0.22, base - 27), Vector2(w * 0.22, base - 12), dark, 4.0)
    if calendar_year >= 2002:
        for index in range(3):
            draw_rect(Rect2(w * (0.46 + 0.05 * float(index)), base - 44, 26.0, 16.0), Color(UITheme.TEAL, 0.6), true)
