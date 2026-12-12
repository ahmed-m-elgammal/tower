class_name WindowStrip
extends Control
## The lit-window grid that makes a floor read as a room from across the street.

var tint: Color = UITheme.CREAM
var lit: bool = true


func _ready() -> void:
    custom_minimum_size = Vector2(96, 88)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
    var columns := 2
    var rows := 3
    var gap := 7.0
    var cell := Vector2((size.x - gap * (columns - 1)) / columns, (size.y - gap * (rows - 1)) / rows)
    for column in range(columns):
        for row in range(rows):
            var colour := Color(UITheme.INK, 0.10)
            if lit and (column + row) % 2 == 0:
                colour = tint
            elif lit:
                colour = tint.darkened(0.12)
            draw_rect(Rect2(Vector2(column * (cell.x + gap), row * (cell.y + gap)), cell), colour, true)
