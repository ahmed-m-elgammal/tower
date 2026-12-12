class_name RoofStrip
extends Control
## The roofline. Parapet, stair head, water tank, antenna: the top of a building
## rather than the top of a list.

func _ready() -> void:
    custom_minimum_size = Vector2(0, 88)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
    var width := size.x
    var base := size.y - 8.0
    draw_rect(Rect2(0, base, width, 8), Color(UITheme.INK, 0.20), true)
    draw_rect(Rect2(44, base - 46, 104, 46), Color(UITheme.INK, 0.13), true)
    draw_rect(Rect2(width - 214, base - 66, 62, 66), Color(UITheme.INK, 0.16), true)
    draw_rect(Rect2(width - 206, base - 80, 46, 14), Color(UITheme.INK, 0.16), true)
    draw_line(Vector2(width - 84, base), Vector2(width - 84, base - 84), Color(UITheme.INK, 0.22), 4.0)
    draw_line(Vector2(width - 96, base - 66), Vector2(width - 84, base - 78), Color(UITheme.INK, 0.22), 3.0)
    draw_line(Vector2(width - 72, base - 66), Vector2(width - 84, base - 78), Color(UITheme.INK, 0.22), 3.0)
