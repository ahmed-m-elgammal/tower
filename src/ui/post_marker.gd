class_name PostMarker
extends Control
## A letter waiting in this floor's box. Small, in the corner of the row the
## rent is on, because the tower is the one thing always on screen and a letter
## is about a household, not a box downstairs.
##
## It is its own control rather than a badge, because it is the only marker in
## the game that is also a way in: tapping it opens the letter.

signal pressed()

var _lit: bool = true


func _ready() -> void:
    custom_minimum_size = Vector2(54, 40)
    mouse_filter = Control.MOUSE_FILTER_STOP
    tooltip_text = ""


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        pressed.emit()
        accept_event()


func _draw() -> void:
    var w := size.x
    var h := size.y
    var paper := Color(0.99, 0.96, 0.89, 0.97)
    var ink := Color(0.30, 0.24, 0.18, 0.85)
    var box := Rect2(Vector2(2, 4), Vector2(w - 4, h - 8))
    draw_rect(box, paper, true)
    draw_rect(box, ink, false, 2.0)
    # The flap, so it reads as an envelope at 34 pixels wide and not a chip.
    draw_line(box.position, box.position + Vector2(box.size.x * 0.5, box.size.y * 0.55), ink, 2.0)
    draw_line(box.position + Vector2(box.size.x, 0), box.position + Vector2(box.size.x * 0.5, box.size.y * 0.55), ink, 2.0)
    if _lit:
        draw_circle(Vector2(w - 7, 9), 5.5, Color(0.72, 0.24, 0.16, 0.95))
