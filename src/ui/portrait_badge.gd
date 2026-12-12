class_name PortraitBadge
extends Control
## A tenant at a glance: a warm disc with a head and shoulders, its colours
## chosen from the name so the same person always looks the same. A stand-in
## for painted portraits, and the slot they drop into later.

var display_name: String = ""
var accent: Color = UITheme.CLAY
var portrait: Texture2D


func _ready() -> void:
    custom_minimum_size = Vector2(84, 84)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(p_name: String, p_accent: Color = UITheme.CLAY, p_portrait: Texture2D = null) -> void:
    display_name = p_name
    accent = p_accent
    portrait = p_portrait
    # The painted portraits are drawn at 160 design px; the coded badge stays small.
    custom_minimum_size = Vector2(160, 160) if p_portrait != null else Vector2(84, 84)
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    queue_redraw()


func _draw() -> void:
    if portrait != null:
        _draw_portrait()
        return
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


## The painted face sits in a paper mount, square and flush, so the frame reads
## as a photograph on a wall rather than a floating cut-out.
func _draw_portrait() -> void:
    var side := minf(size.x, size.y)
    var inset := side * 0.06
    var box := Rect2(Vector2((size.x - side) * 0.5, (size.y - side) * 0.5), Vector2(side, side))
    draw_rect(box.grow(inset * 0.6), Color(UITheme.PAPER, 0.96), true)
    draw_texture_rect(portrait, box.grow(-inset * 0.6), false)
    draw_rect(box.grow(inset * 0.6), Color(UITheme.INK, 0.18), false, 2.0)
