class_name PortraitBadge
extends Control
## A tenant at a glance: a warm disc with a head and shoulders, its colours
## chosen from the name so the same person always looks the same. A stand-in
## for painted portraits, and the slot they drop into later.

var display_name: String = ""
var accent: Color = UITheme.CLAY


func _ready() -> void:
    custom_minimum_size = Vector2(84, 84)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(p_name: String, p_accent: Color = UITheme.CLAY) -> void:
    display_name = p_name
    accent = p_accent
    queue_redraw()


func _draw() -> void:
    var radius := minf(size.x, size.y) * 0.5
    var centre := Vector2(size.x * 0.5, size.y * 0.5)
    var hue := float(abs(display_name.hash()) % 1000) / 1000.0
    var paper := accent.lerp(UITheme.PAPER, 0.35).lerp(Color.from_hsv(hue, 0.18, 1.0), 0.35)
    var skin := Color("#c58a63").lerp(Color("#e6c39d"), hue)
    draw_circle(centre, radius, paper)
    draw_circle(centre, radius - 3.0, Color(UITheme.PAPER, 0.55))
    draw_circle(centre + Vector2(0, -radius * 0.18), radius * 0.30, skin)
    draw_arc(centre + Vector2(0, -radius * 0.26), radius * 0.31, PI, TAU, 16, Color(UITheme.INK, 0.55), 5.0)
    draw_circle(centre + Vector2(0, radius * 0.46), radius * 0.52, Color(UITheme.INK, 0.62))
    draw_rect(Rect2(centre.x - radius * 0.62, centre.y + radius * 0.42, radius * 1.24, radius * 0.62),
        Color(UITheme.INK, 0.62), true)
    draw_arc(centre, radius - 1.5, 0.0, TAU, 40, Color(UITheme.INK, 0.16), 2.0)
