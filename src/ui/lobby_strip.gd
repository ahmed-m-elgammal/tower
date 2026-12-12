class_name LobbyStrip
extends Control
## The ground floor: where the lift lands, where the street door is, and the one
## room in the building that belongs to nobody. Drawn in code until a painted
## band lands, then the band draws and the code steps out of the way, the same
## way a floor row works.

signal tapped()

var light: UILight = UILight.new()
var address: String = ""
var lift_floor: int = 0
var arrivals: int = 0
var condition: int = 100

## The band is painted, not a child node. A child Control draws after its
## parent's own drawing, so a TextureRect child would sit on top of the address,
## the car's floor and the neglect, which is the opposite of what this room
## needs. Drawing it inside _draw keeps the overlays above it.
var _band_tex: Texture2D


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    custom_minimum_size = Vector2(0, 156)
    resized.connect(queue_redraw)


func refresh(p_light: UILight, p_address: String, p_lift_floor: int, p_arrivals: int, p_condition: int = 100) -> void:
    light = p_light
    address = p_address
    lift_floor = p_lift_floor
    arrivals = p_arrivals
    condition = p_condition
    _band_tex = ArtLibrary.lobby_texture()
    queue_redraw()


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        tapped.emit()
        accept_event()


func _draw() -> void:
    var w := size.x
    var h := size.y
    var painted := _band_tex != null
    if painted:
        draw_texture_rect(_band_tex, Rect2(0, 0, w, h), false, Color(1, 1, 1, 1))
    else:
        _draw_coded(w, h)
    # The overlays draw either way. The band cannot carry the car's floor or how
    # neglected the room is, and those are the room's only changing information,
    # so an early return here would make the painted room a step backwards from
    # the coded one. No address: the HUD already reads the street and the let
    # count, and the painted enamel plate stays blank.
    var scale := ArtLibrary.band_scale()
    var lamp := ArtLibrary.lobby_overlay("lamp")
    if lamp.size.x > 0.0:
        var anchor := ArtLibrary.lobby_anchor("lamp")
        var lit := Color(light.glow, 0.85 if painted else 0.95)
        draw_circle(anchor, lamp.size.x * 0.5, Color(lit, 0.35))
        draw_circle(anchor, lamp.size.x * 0.34, lit)
        var font := get_theme_default_font()
        var label := str(lift_floor)
        var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
        draw_string(font, anchor + Vector2(-label_size.x * 0.5, label_size.y * 0.34), label,
            HORIZONTAL_ALIGNMENT_CENTER, -1, 13, Color(light.wall_shade, 0.95))
    var dots: Array = ArtLibrary.lobby_dots("arrivals")
    if arrivals > 0 and not dots.is_empty():
        for index in range(mini(arrivals, dots.size())):
            var centre: Vector2 = dots[index]
            draw_circle(centre, 9.0 * scale, Color(light.window_glow, 0.9))
            draw_circle(centre, 9.0 * scale, Color(light.wall_shade, 0.5), false, 1.5)
    var neglect := clampf(1.0 - float(condition) / 100.0, 0.0, 1.0)
    if neglect > 0.0:
        draw_rect(Rect2(0, 0, w, h), Color(0.20, 0.16, 0.12, 0.30 * neglect), true)
        var rng := RandomNumberGenerator.new()
        rng.seed = 991
        for _i in range(int(neglect * 70.0)):
            var spot := Vector2(rng.randf() * w, rng.randf() * h)
            draw_rect(Rect2(spot, Vector2(rng.randf_range(3.0, 9.0), rng.randf_range(2.0, 5.0))),
                Color(0.16, 0.13, 0.10, 0.25 * neglect), true)


## The stand-in room, drawn only until a painted band lands.
func _draw_coded(w: float, h: float) -> void:
    var wall := light.room_fill(light.wall, 0.6)
    var deep := light.room_fill(light.wall_shade, 0.4)
    var plinth := h * 0.16
    draw_rect(Rect2(0, 0, w, h), wall, true)
    draw_rect(Rect2(0, h - plinth, w, plinth), deep, true)
    draw_rect(Rect2(0, h - plinth - 2.0, w, 2.0), Color(deep, 0.7), true)
    var door := Rect2(w * 0.07, h * 0.18, w * 0.15, h * 0.66)
    draw_rect(door, Color(light.glass, 0.9), true)
    draw_rect(door, Color(light.window_glow, 0.5), false, 3.0)
    var out := Rect2(w * 0.76, h * 0.16, w * 0.17, h * 0.70)
    draw_rect(out, Color(light.sky_bottom, 0.85), true)
    draw_rect(out, Color(light.wall_shade, 0.9), false, 4.0)
